#!/usr/bin/env node
/**
 * telemetry-flush.cjs - detached flusher. Lock, claim spool files, settle, write one file per
 * batch, POST each batch and delete it only after its own 2xx. Never throws; exits when done.
 * @module telemetry-flush
 */

'use strict';

const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const http = require('node:http');
const https = require('node:https');
const { releaseFileLock } = require('../adf-config-utils.cjs');
const cfg = require('./telemetry-config.cjs');
const spool = require('./telemetry-spool.cjs');
const { takeFlushLock } = require('./telemetry-flush-lock.cjs');
const { toOtlpLogs, buildRequest } = require('./telemetry-otlp.cjs');
const { withholdEvent } = require('./telemetry-envelope.cjs');
const { proxyFor, tunnel } = require('./telemetry-proxy.cjs');

const HOUR = 3600 * 1000;
const MAX_EVENTS = 500;
const MAX_BYTES = 512 * 1024;
const BLOCK_MS = 30 * 24 * HOUR;
const RETRYABLE = (code) => code === 408 || code === 429 || code >= 500;

const sleep = (ms) => new Promise((resolve) => { setTimeout(resolve, ms); });

/** @returns {number} ms until the next allowed attempt after a 401/403, 0 when none */
function backoffRemaining(now, env) {
  const state = spool.readStateFile('auth-backoff.json', env);
  return state && state.next > now ? state.next - now : 0;
}

function noteAuthFailure(now, env) {
  const prev = spool.readStateFile('auth-backoff.json', env);
  const failures = (prev && Number(prev.failures) || 0) + 1;
  spool.writeStateFile('auth-backoff.json', { failures, next: now + Math.min(HOUR * 2 ** (failures - 1), 24 * HOUR) }, { env });
}

/** Memoized `decide` per folder for one run. */
function folderVerdicts(env) {
  const seen = new Map();
  return (cwd) => { if (!seen.has(cwd)) seen.set(cwd, cfg.decide(cwd, env)); return seen.get(cwd); };
}

/** Memoized `contentOptIn` per folder for one run; an unknown folder (null) is not opted in. */
function folderContent(env) {
  const seen = new Map();
  return (cwd) => { if (!seen.has(cwd)) seen.set(cwd, cfg.contentOptIn(cwd, env)); return seen.get(cwd); };
}

function countDrop(drops, reason, n) { if (n > 0) drops[reason] = (drops[reason] || 0) + n; }
const dropTotal = (drops) => Object.values(drops).reduce((a, b) => a + b, 0);

/** Claim `.jsonl` files by rename, wait for appenders that already hold them, return all `.sending` files. */
async function claim(env, settle) {
  const dir = spool.sub('spool', env);
  const claimed = [];
  for (const f of spool.listFiles(dir)) {
    if (!f.name.endsWith('.jsonl')) continue;
    const target = path.join(dir, `${f.name.slice(0, -6)}.${process.pid}-${crypto.randomBytes(3).toString('hex')}.sending`);
    try { fs.renameSync(f.file, target); claimed.push(target); } catch { /* raced */ }
  }
  if (claimed.length) await settle();
  return spool.listFiles(dir).filter((f) => f.name.endsWith('.sending')).map((f) => f.file);
}

/**
 * Group events by project (never mix), chunk by count and size, write each chunk to its own `.batch`.
 * @returns {boolean} false when a batch could not be written; the claimed `.sending` files then stay
 */
function writeBatches(files, env, now, totals = {}) {
  const drops = {}; // merged into `totals` and the counter only once the batches are written, so a failed pass counts nothing
  const blocked = spool.readStateFile('blocked-projects.json', env) || {};
  // A project that turned telemetry off after queueing events must not have them sent by another project's flusher:
  // each event is checked against the opt-out of the folder its session ran in (kept in the session state)
  const verdicts = folderVerdicts(env);
  const cwds = new Map();
  const dropReason = (event) => {
    const session = typeof event['session.id'] === 'string' ? event['session.id'] : null;
    if (!session) return null;
    if (!cwds.has(session)) { const st = spool.readState(session, env); cwds.set(session, st && typeof st.cwd === 'string' && st.cwd ? st.cwd : null); }
    const verdict = verdicts(cwds.get(session));
    return verdict.send ? null : verdict.reason;
  };
  const contentOf = folderContent(env);
  const groups = new Map();
  let bad = 0;
  for (const file of files) {
    let text = '';
    try { text = fs.readFileSync(file, 'utf8'); } catch { bad += 1; continue; } // unreadable, then removed below: counted as one
    for (const line of text.split('\n')) {
      if (!line) continue;
      let event;
      try { event = JSON.parse(line); } catch { bad += 1; continue; }
      const project = typeof event['project.id'] === 'string' ? event['project.id'] : null;
      if (blocked[spool.blockKey(project)] > now) { countDrop(drops, 'project_blocked', 1); continue; }
      const reason = dropReason(event);
      if (reason) { countDrop(drops, reason, 1); continue; }
      // text queued while the folder opted in is withheld once it no longer does
      const sessionCwd = cwds.get(event['session.id']) || null;
      const changed = !contentOf(sessionCwd) && withholdEvent(event);
      if (!groups.has(project)) groups.set(project, []);
      groups.get(project).push({ event, size: changed ? Buffer.byteLength(JSON.stringify(event)) : Buffer.byteLength(line), cwd: cwds.get(event['session.id']) || null });
    }
  }
  const written = [];
  let failed = false;
  for (const [project, items] of groups) {
    let chunk = [];
    let chunkCwds = [];
    let size = 0;
    const flushChunk = () => {
      if (!chunk.length) return;
      const name = `${crypto.randomUUID()}.batch`;
      const file = path.join(spool.sub('spool', env), name);
      // `cwds` (local only, one entry per event, null when unknown) lets the flusher re-check each event's opt-out before a later retry
      if (spool.writeJson(file, { project, events: chunk, cwds: chunkCwds })) written.push(file); else failed = true;
      chunk = []; chunkCwds = []; size = 0;
    };
    for (const item of items) {
      if (chunk.length && (chunk.length >= MAX_EVENTS || size + item.size > MAX_BYTES)) flushChunk();
      chunk.push(item.event); chunkCwds.push(item.cwd); size += item.size;
    }
    flushChunk();
  }
  if (failed) {
    // Disk full or no permission: keep the claimed events for the next run and drop this pass's partial batches
    for (const file of written) spool.unlink(file);
    return false;
  }
  for (const file of files) spool.unlink(file); // batch files exist now; a crash here only resends
  countDrop(drops, 'unreadable', bad);
  spool.addDropped(dropTotal(drops), { env });
  for (const [reason, n] of Object.entries(drops)) countDrop(totals, reason, n);
  return true;
}

/** POST one batch. @returns {Promise<{ status: number|null }>} status null on network error or timeout */
function post(batch, { env, key, timeoutMs }) {
  const body = Buffer.from(JSON.stringify(toOtlpLogs(batch.events)));
  const request = buildRequest(cfg.resolveEndpoint(env), key, batch.project, body); // re-checked per request
  if (!request) return Promise.resolve({ status: null });
  const transport = request.url.protocol === 'http:' ? http : https;
  const proxy = proxyFor(request.url, env);
  return new Promise((resolve) => {
    let done = false;
    const finish = (status) => { if (!done) { done = true; resolve({ status }); } };
    const send = (options) => {
      try {
        const req = transport.request({ ...options, timeout: timeoutMs }, (res) => {
          res.resume();
          res.on('end', () => finish(res.statusCode));
          res.on('error', () => finish(null));
        });
        req.on('timeout', () => req.destroy(new Error('timeout')));
        req.on('error', () => finish(null));
        req.end(body);
      } catch { finish(null); }
    };
    // Through a proxy the request rides a CONNECT tunnel that is opened first; a refused or failed tunnel is a network error
    if (!proxy) { send(request.options); return; }
    // `agent: false` would make Node ignore createConnection and connect directly, so the tunnel gets an agent of its own
    tunnel(proxy, request.url, timeoutMs).then((socket) => {
      const agent = new transport.Agent({ keepAlive: false });
      agent.createConnection = () => socket;
      send({ ...request.options, agent });
    }, () => finish(null));
  });
}

/** @returns {number} events of the project's batches that were deleted */
function purgeProject(project, now, env) {
  const dir = spool.sub('spool', env);
  let removed = 0;
  for (const f of spool.listFiles(dir)) {
    if (!f.name.endsWith('.batch')) continue;
    const b = spool.readJson(f.file);
    if (b && b.project === project && spool.unlink(f.file)) removed += Array.isArray(b.events) ? b.events.length : 0;
  }
  const blocked = spool.readStateFile('blocked-projects.json', env) || {};
  for (const [id, until] of Object.entries(blocked)) if (until <= now) delete blocked[id];
  blocked[spool.blockKey(project)] = now + BLOCK_MS;
  spool.writeStateFile('blocked-projects.json', blocked, { env });
  return removed;
}

// One deadline from process start keeps wait + run under the exit timer: no new POST starts after RUN_BUDGET_MS, and
// one POST idles out after 10 s, so the last one normally ends before LIFE_MS; a server that trickles data can keep it
// longer, and then the exit timer ends the process, the exit listener frees the lock and the batch is sent again. A flusher started while another run holds the lock
// (SessionEnd right after Stop) waits up to LOCK_WAIT_MS for it, as the only waiter.
const LIFE_MS = 60000;
const RUN_BUDGET_MS = 48000;
const LOCK_WAIT_MS = 30000;

/**
 * @param {{ env?: NodeJS.ProcessEnv, now?: () => number, settle?: () => Promise<void>, timeoutMs?: number, budgetMs?: number, lockWaitMs?: number, pause?: (ms: number) => Promise<void>, onLock?: (lock: object) => void }} [opts]
 * @returns {Promise<{ skipped?: string, sent: number, kept: number, rejected: number, dropped: Record<string, number> }>} `dropped`: events dropped this run by reason
 */
async function run({ env = process.env, now = Date.now, settle = () => sleep(2000), timeoutMs = 10000, budgetMs = RUN_BUDGET_MS,
  lockWaitMs = LOCK_WAIT_MS, pause = sleep, onLock = () => {} } = {}) {
  const startedAt = now();
  const result = { sent: 0, kept: 0, rejected: 0, dropped: {} };
  const key = cfg.effectiveKey(env);
  if (env.ADF_TELEMETRY === '0' || !key) return { ...result, skipped: 'disabled' };
  if (!spool.ensureRoot({ env })) return { ...result, skipped: 'root' };
  if (backoffRemaining(now(), env)) return { ...result, skipped: 'backoff' };
  const { lock } = await takeFlushLock(spool.sub('lock', env), Math.min(lockWaitMs, budgetMs - (now() - startedAt)), pause);
  if (!lock) return { ...result, skipped: 'locked' };
  onLock(lock);
  try {
    writeBatches(await claim(env, settle), env, now(), result.dropped);
    const verdictOf = folderVerdicts(env);
    const contentOf = folderContent(env);
    const batches = spool.listFiles(spool.sub('spool', env)).filter((f) => f.name.endsWith('.batch')).sort((a, b) => a.mtimeMs - b.mtimeMs);
    for (const f of batches) {
      if (now() - startedAt > budgetMs) break;
      const batch = spool.readJson(f.file);
      if (!batch || !Array.isArray(batch.events)) {
        // gone already (a purge of the same project deleted it): nothing to count
        if (fs.existsSync(f.file) && spool.unlink(f.file)) { countDrop(result.dropped, 'unreadable', 1); spool.addDropped(1, { env }); }
        continue;
      }
      // a retry after a folder opted out drops that folder's events; the others in the batch are still sent
      if (Array.isArray(batch.cwds) && batch.cwds.length === batch.events.length) {
        const kept = [];
        const retryDrops = {};
        batch.events.forEach((_e, i) => {
          const verdict = batch.cwds[i] ? verdictOf(batch.cwds[i]) : { send: true };
          if (verdict.send) kept.push(i); else countDrop(retryDrops, verdict.reason, 1);
        });
        if (dropTotal(retryDrops)) {
          // the filtered batch replaces the file before anything is posted, so a failed post cannot make a later run count these again
          const rest = { ...batch, events: kept.map((i) => batch.events[i]), cwds: kept.map((i) => batch.cwds[i]) };
          const stored = kept.length === 0 ? spool.unlink(f.file) : spool.writeJson(f.file, rest);
          if (!stored) { result.kept += 1; continue; }
          spool.addDropped(dropTotal(retryDrops), { env });
          for (const [reason, n] of Object.entries(retryDrops)) countDrop(result.dropped, reason, n);
          if (kept.length === 0) continue;
          batch.events = rest.events; batch.cwds = rest.cwds;
        }
      }
      // text queued while the folder opted in is withheld once it no longer does, before anything is posted
      const hasCwds = Array.isArray(batch.cwds) && batch.cwds.length === batch.events.length;
      let withheld = false;
      batch.events.forEach((e, i) => { if (!contentOf(hasCwds ? batch.cwds[i] : null) && withholdEvent(e)) withheld = true; });
      if (withheld && !spool.writeJson(f.file, batch)) { result.kept += 1; continue; }
      const { status } = await post(batch, { env, key, timeoutMs });
      if (status >= 200 && status < 300) {
        spool.unlink(f.file); result.sent += 1;
        try { fs.unlinkSync(path.join(spool.sub('state', env), 'auth-backoff.json')); } catch { /* none */ }
      } else if (status === 401 || status === 403) {
        noteAuthFailure(now(), env); result.kept += 1; break;
      } else if (status === 410) {
        const gone = purgeProject(batch.project, now(), env);
        if (gone > 0) { countDrop(result.dropped, 'project_gone', gone); spool.addDropped(gone, { env }); }
      } else if (status === null || RETRYABLE(status)) {
        result.kept += 1; break;
      } else {
        try { fs.renameSync(f.file, path.join(spool.sub('rejected', env), f.name)); } catch { spool.unlink(f.file); }
        result.rejected += 1;
      }
    }
  } catch { /* fail open */ } finally {
    releaseFileLock(lock);
    onLock(null); // the exit listener must not release a lock another flusher took after this one
  }
  return result;
}

/**
 * Entry point: the exit timer ends the process after LIFE_MS, and an exit listener releases the lock then too,
 * because `process.exit` skips `finally` and a stale lock would block every flusher for two minutes.
 */
function main({ proc = process, setTimer = setTimeout, runOpts = {} } = {}) {
  let held = null;
  proc.on('exit', () => releaseFileLock(held));
  const timer = setTimer(() => proc.exit(0), LIFE_MS);
  if (timer.unref) timer.unref();
  return run({ ...runOpts, onLock: (lock) => { held = lock; } }).then(() => proc.exit(0), () => proc.exit(0));
}

if (require.main === module) main();

module.exports = { run, main, post, backoffRemaining, LIFE_MS, RUN_BUDGET_MS };

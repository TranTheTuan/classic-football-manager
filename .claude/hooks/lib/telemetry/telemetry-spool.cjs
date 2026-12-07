/**
 * telemetry-spool.cjs - the local spool under ~/.claude/adf-telemetry (override ADF_TELEMETRY_DIR).
 * Layout: spool/ (events, batches), state/, lock/, rejected/. Dirs 0700, files 0600 (chmod, not umask).
 * Every function fails open.
 * @module telemetry-spool
 */

'use strict';

const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { findGitRoot } = require('./telemetry-identity.cjs');

const DAY = 24 * 3600 * 1000;
const SUBDIRS = ['spool', 'state', 'lock', 'rejected'];
const OWN_EXPIRY = new Set(['last-sweep', 'auth-backoff.json', 'blocked-projects.json', 'project-purge.json']);
const isOwnExpiry = (name) => OWN_EXPIRY.has(name) || /^dropped(?:\.[\w-]+)?\.json$/.test(name);
const SWEEP_EVERY_MS = 3600 * 1000;
const MAX_AGE_MS = 7 * DAY;
const MAX_BYTES = 50 * 1024 * 1024;

function root(env = process.env) {
  return env.ADF_TELEMETRY_DIR ? path.resolve(env.ADF_TELEMETRY_DIR) : path.join(os.homedir(), '.claude', 'adf-telemetry');
}

const sub = (name, env) => path.join(root(env), name);
const safeName = (id) => String(id).replace(/[^A-Za-z0-9._-]/g, '_').replace(/^\.+/, '_').slice(0, 120) || '_';

/** True when the root is not a symlink and (POSIX) is owned by us. `lstat` is injectable for tests. */
function rootIsSafe(dir, lstat = fs.lstatSync) {
  try {
    const st = lstat(dir);
    if (st.isSymbolicLink() || !st.isDirectory()) return false;
    return typeof process.getuid !== 'function' || st.uid === process.getuid();
  } catch (e) {
    return e && e.code === 'ENOENT';
  }
}

// Roots already prepared by this process: a hook calls ensureRoot for every append and state write, and the mkdir/chmod
// of five folders plus the git-root walk are only needed once. The safety check still runs every time, and a folder
// that disappeared is prepared again.
const prepared = new Set();

/** Create root and subdirs with 0700, gitignore the root when inside a work tree. @returns {string|null} root or null (refused) */
function ensureRoot({ env = process.env, lstat = fs.lstatSync } = {}) {
  try {
    const dir = root(env);
    if (!rootIsSafe(dir, lstat)) return null;
    if (lstat === fs.lstatSync && prepared.has(dir) && SUBDIRS.every((name) => fs.existsSync(path.join(dir, name)))) return dir;
    fs.mkdirSync(dir, { recursive: true, mode: 0o700 });
    fs.chmodSync(dir, 0o700);
    for (const name of SUBDIRS) {
      fs.mkdirSync(path.join(dir, name), { recursive: true, mode: 0o700 });
      fs.chmodSync(path.join(dir, name), 0o700);
    }
    const ignore = path.join(dir, '.gitignore');
    if (!fs.existsSync(ignore) && findGitRoot(dir)) fs.writeFileSync(ignore, '*\n', { mode: 0o600 });
    if (lstat === fs.lstatSync) prepared.add(dir);
    return dir;
  } catch {
    return null;
  }
}

const sessionFile = (sessionId, env) => path.join(sub('spool', env), `${safeName(sessionId)}.jsonl`);

/** Append one event as one line (single O_APPEND write). @returns {boolean} */
function append(sessionId, event, opts = {}) {
  try {
    if (!ensureRoot(opts)) return false;
    const file = sessionFile(sessionId, opts.env);
    const fresh = !fs.existsSync(file);
    fs.appendFileSync(file, `${JSON.stringify(event)}\n`, { mode: 0o600 });
    if (fresh) fs.chmodSync(file, 0o600);
    return true;
  } catch {
    return false;
  }
}

function readJson(file) {
  try { return JSON.parse(fs.readFileSync(file, 'utf8')); } catch { return null; }
}

/** Atomic write (tmp + rename), mode 0600. @returns {boolean} */
function writeJson(file, value) {
  const tmp = `${file}.${process.pid}.${Math.random().toString(36).slice(2)}`;
  try {
    fs.writeFileSync(tmp, JSON.stringify(value), { mode: 0o600 });
    fs.chmodSync(tmp, 0o600);
    fs.renameSync(tmp, file);
    return true;
  } catch {
    try { fs.unlinkSync(tmp); } catch { /* gone */ }
    return false;
  }
}

const readStateFile = (name, env) => readJson(path.join(sub('state', env), name));
function writeStateFile(name, value, opts = {}) {
  return Boolean(ensureRoot(opts)) && writeJson(path.join(sub('state', opts.env), name), value);
}
const readState = (sessionId, env) => readStateFile(`${safeName(sessionId)}.json`, env);
const writeState = (sessionId, state, opts) => writeStateFile(`${safeName(sessionId)}.json`, state, opts);

function listFiles(dir) {
  try {
    return fs.readdirSync(dir).map((name) => {
      try {
        const file = path.join(dir, name);
        const st = fs.statSync(file);
        return st.isFile() ? { file, name, mtimeMs: st.mtimeMs, size: st.size } : null;
      } catch { return null; }
    }).filter(Boolean);
  } catch { return []; }
}

function countLines(file) {
  try { return fs.readFileSync(file, 'utf8').split('\n').filter(Boolean).length; } catch { return 0; }
}

/** Events held by a spool file: lines of a `.jsonl` or `.sending` file, events of a `.batch`. */
function eventsIn(file) {
  if (!file.endsWith('.batch')) return countLines(file);
  const batch = readJson(file);
  return batch && Array.isArray(batch.events) ? batch.events.length : 0;
}

// The drop counter is a set of increment files, one per writer call (`dropped.<pid>-<random>.json`, plus the older single
// `dropped.json`). A writer never reads or rewrites another's file, so concurrent flusher, sweep and retry cannot overwrite
// each other; a reader claims a file by rename, so each increment is taken by exactly one reader.
const DROPPED_FILE = /^dropped(?:\.[\w-]+)?\.json$/;

function addDropped(n, opts = {}) {
  if (!(n > 0)) return;
  writeStateFile(`dropped.${process.pid}-${Math.random().toString(36).slice(2, 10)}.json`, { count: n }, opts);
}

/** @returns {number} dropped events since the last report; the counted increments are removed */
function takeDropped(env) {
  const dir = sub('state', env);
  let total = 0;
  for (const f of listFiles(dir)) {
    if (!DROPPED_FILE.test(f.name)) continue;
    const claim = path.join(dir, `${f.name}.claim-${process.pid}-${Math.random().toString(36).slice(2, 8)}`);
    try { fs.renameSync(f.file, claim); } catch { continue; } // another reader took it
    total += Number((readJson(claim) || {}).count) || 0;
    try { fs.unlinkSync(claim); } catch { /* gone */ }
  }
  return total;
}

const unlink = (file) => { try { fs.unlinkSync(file); return true; } catch { return false; } };

/** Delete everything queued for sending (spool/ and rejected/). Used when telemetry is off. */
function purge(env = process.env) {
  for (const dir of ['spool', 'rejected']) for (const f of listFiles(sub(dir, env))) unlink(f.file);
}

/**
 * Enforce caps, or purge when disabled. Throttled to once an hour by one stat of state/last-sweep.
 * Runs on every hook entry, also when telemetry is disabled; never creates the root.
 * @param {{ enabled?: boolean, now?: number, maxAgeMs?: number, maxBytes?: number, env?: NodeJS.ProcessEnv, lstat?: Function }} [opts]
 * @returns {{ skipped?: boolean, purged?: boolean, dropped?: number }}
 */
function sweep({ enabled = true, now = Date.now(), maxAgeMs = MAX_AGE_MS, maxBytes = MAX_BYTES, env = process.env, lstat } = {}) {
  try {
    const marker = path.join(sub('state', env), 'last-sweep');
    try { if (now - fs.statSync(marker).mtimeMs < SWEEP_EVERY_MS) return { skipped: true }; } catch { /* never swept */ }
    if (!rootIsSafe(root(env), lstat) || !fs.existsSync(root(env))) return { skipped: true };
    let dropped = 0;
    if (!enabled) purge(env);
    else {
      for (const dir of ['spool', 'state', 'rejected']) {
        for (const f of listFiles(sub(dir, env))) {
          if (dir === 'state' && isOwnExpiry(f.name)) continue;
          if (now - f.mtimeMs > maxAgeMs) {
            if (dir === 'spool') dropped += eventsIn(f.file);
            unlink(f.file);
          }
        }
      }
      const spool = listFiles(sub('spool', env)).sort((a, b) => a.mtimeMs - b.mtimeMs);
      let total = spool.reduce((sum, f) => sum + f.size, 0);
      for (const f of spool) {
        if (total <= maxBytes) break;
        dropped += eventsIn(f.file);
        if (unlink(f.file)) total -= f.size;
      }
      addDropped(dropped, { env });
    }
    if (fs.existsSync(sub('state', env))) {
      fs.writeFileSync(marker, '', { mode: 0o600 });
      fs.utimesSync(marker, now / 1000, now / 1000);
    }
    return { purged: !enabled, dropped };
  } catch {
    return {};
  }
}

/** Key of `blocked-projects.json` for a project id; events without a project share one key. */
const blockKey = (project) => (typeof project === 'string' && project ? project : '(no-project)');

module.exports = {
  blockKey,
  root, sub, safeName, ensureRoot, rootIsSafe, append, readJson, writeJson, readStateFile, writeStateFile,
  readState, writeState, listFiles, unlink, addDropped, takeDropped, purge, sweep, SWEEP_EVERY_MS,
};

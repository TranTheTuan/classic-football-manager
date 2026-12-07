/**
 * telemetry-purge.cjs - drops what the sessions of one folder queued, once that folder is not enabled.
 * Decided per folder like the flusher's own send-or-drop check: another checkout or worktree of the same
 * remote can be enabled, so a project id says nothing about which events may go. Runs from the folder's
 * own hook runs, at most once an hour per folder.
 * @module telemetry-purge
 */

'use strict';

const fs = require('node:fs');
const path = require('node:path');
const spool = require('./telemetry-spool.cjs');

const EVERY_MS = 3600 * 1000;
const MARKER = 'project-purge.json';
const SEGMENT_SUFFIX = '.segment.json';
const EVENT_FILE = /\.(jsonl|sending)$/;

const sessionOfFile = (name) => name.replace(/\.(?:[\w-]+\.sending|jsonl)$/, '');
const sameFolder = (a, b) => typeof a === 'string' && Boolean(a) && path.resolve(a) === b;

/** Session ids (state file names) whose state names `folder` as the folder they ran in. */
function sessionsOf(folder, env) {
  const ids = new Set();
  for (const f of spool.listFiles(spool.sub('state', env))) {
    if (!f.name.endsWith('.json') || f.name === MARKER || f.name.endsWith(SEGMENT_SUFFIX)) continue;
    if (sameFolder((spool.readJson(f.file) || {}).cwd, folder)) ids.add(f.name.slice(0, -5));
  }
  return ids;
}

/** Remove the events of `folder` from a batch; the batch goes when none remain. @returns {number} files removed or rewritten away */
function purgeBatch(file, folder) {
  const batch = spool.readJson(file);
  if (!batch || !Array.isArray(batch.events) || !Array.isArray(batch.cwds) || batch.cwds.length !== batch.events.length) return 0;
  const keep = batch.events.map((_e, i) => i).filter((i) => !sameFolder(batch.cwds[i], folder));
  if (keep.length === batch.events.length) return 0;
  if (keep.length === 0) return spool.unlink(file) ? 1 : 0;
  return spool.writeJson(file, { ...batch, events: keep.map((i) => batch.events[i]), cwds: keep.map((i) => batch.cwds[i]) }) ? 1 : 0;
}

/**
 * Delete what the sessions that ran in `folder` queued: their event files, their events inside batches, their
 * state and pending segment file. Only sessions whose state names exactly this folder (and the calling session)
 * count: a worktree or subfolder of the same repo has its own config, and the flusher decides for it. Events and
 * batches without a known folder are left to the flusher.
 * @param {string} folder absolute folder the hook runs in
 * @param {{ env?: NodeJS.ProcessEnv, sessionId?: string, now?: number }} [opts]
 * @returns {{ skipped?: boolean, removed: number }}
 */
function purgeFolder(folder, { env = process.env, sessionId, now = Date.now() } = {}) {
  const result = { removed: 0 };
  try {
    const dir = path.resolve(folder);
    if (!spool.rootIsSafe(spool.root(env)) || !fs.existsSync(spool.sub('state', env))) return { ...result, skipped: true };
    const marks = spool.readStateFile(MARKER, env) || {};
    if (now - (Number(marks[dir]) || 0) < EVERY_MS) return { ...result, skipped: true };
    const sessions = sessionsOf(dir, env);
    if (sessionId) sessions.add(spool.safeName(sessionId));
    if (sessions.size > 0) {
      const stuck = new Set(); // sessions with an event file that could not be removed: their state stays for the flusher
      for (const sub of ['spool', 'rejected']) {
        for (const f of spool.listFiles(spool.sub(sub, env))) {
          if (f.name.endsWith('.batch')) { result.removed += purgeBatch(f.file, dir); continue; }
          if (!EVENT_FILE.test(f.name)) continue;
          const id = sessionOfFile(f.name);
          if (!sessions.has(id)) continue;
          if (spool.unlink(f.file)) result.removed += 1; else stuck.add(id);
        }
      }
      for (const id of sessions) {
        if (stuck.has(id)) continue;
        for (const name of [`${id}.json`, `${id}${SEGMENT_SUFFIX}`]) if (spool.unlink(path.join(spool.sub('state', env), name))) result.removed += 1;
      }
    }
    // a mark older than the interval no longer blocks anything: dropping it keeps the file from growing with every folder that ran disabled
    for (const [k, at] of Object.entries(marks)) if (now - (Number(at) || 0) >= EVERY_MS) delete marks[k];
    marks[dir] = now;
    spool.writeStateFile(MARKER, marks, { env });
  } catch { /* fail open */ }
  return result;
}

module.exports = { purgeFolder, MARKER };

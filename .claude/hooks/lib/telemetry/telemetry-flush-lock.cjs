/**
 * telemetry-flush-lock.cjs - the flusher's two lock files. `flush` is held by the run that uploads; `flush-wait`
 * is held by the one run that waits for it. A third flusher finds both held and exits at once: its events are
 * picked up by the waiter, which lists the spool only after it takes `flush`.
 * @module telemetry-flush-lock
 */

'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { releaseFileLock, removeStaleSessionStateLock } = require('../adf-config-utils.cjs');

const POLL_MS = 250;
// A run lives at most 60 s, so a lock this old belongs to a killed run. After a laptop sleep longer than this the
// wall clock jumps and a live holder's lock can be removed; the server's dedup absorbs the resulting double send.
const STALE_MS = 120000;

/** @returns {{ lock: object|null, reason: 'held'|'error'|null }} one non-blocking attempt, removing a stale lock */
function tryLock(lockPath) {
  try {
    const fd = fs.openSync(lockPath, 'wx');
    try { fs.writeFileSync(fd, String(process.pid)); } catch { /* the file is the lock */ }
    return { lock: { fd, lockPath }, reason: null };
  } catch (error) {
    if (error && error.code !== 'EEXIST') return { lock: null, reason: 'error' };
  }
  // The claim-by-rename helper re-checks the age after taking the file and puts a lock that turned out fresh back,
  // so a delayed removal never deletes the lock a newer run has just taken
  removeStaleSessionStateLock(lockPath, Date.now(), STALE_MS);
  return { lock: null, reason: 'held' };
}

/**
 * Take `flush`, waiting at most `waitMs` as the only waiter. Polls only while the lock exists.
 * @param {string} lockDir
 * @param {number} waitMs
 * @param {(ms: number) => Promise<void>} pause
 * @returns {Promise<{ lock: object|null, reason?: 'waiting'|'error'|'timeout' }>} `lock` is null when not taken
 */
async function takeFlushLock(lockDir, waitMs, pause) {
  const mainPath = path.join(lockDir, 'flush');
  let attempt = tryLock(mainPath);
  if (attempt.lock) return { lock: attempt.lock };
  if (attempt.reason === 'error' || waitMs <= 0) return { lock: null, reason: attempt.reason || 'timeout' };
  const waiter = tryLock(path.join(lockDir, 'flush-wait'));
  if (!waiter.lock) return { lock: null, reason: waiter.reason === 'held' ? 'waiting' : 'error' };
  try {
    for (let waited = 0; waited < waitMs; waited += POLL_MS) {
      await pause(POLL_MS);
      attempt = tryLock(mainPath);
      if (attempt.lock) return { lock: attempt.lock };
      if (attempt.reason === 'error') return { lock: null, reason: 'error' };
    }
    return { lock: null, reason: 'timeout' };
  } finally {
    releaseFileLock(waiter.lock);
  }
}

module.exports = { takeFlushLock, POLL_MS };

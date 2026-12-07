'use strict';

/**
 * session-lock.cjs - the per-session lock of the emitter and the bounds of a SessionEnd step.
 * The transcript read of a session is serialized by one lock file. Its holder may read a large transcript for longer than
 * the stale limit, so a lock whose process is still running is kept for up to LIVE_HOLDER_MS.
 * Tests shorten the wait with ADF_TELEMETRY_LOCK_TIMEOUT_MS and the SessionEnd read with ADF_TELEMETRY_FINAL_READ_BYTES;
 * neither is a user setting.
 * SessionEnd runs synchronously under a 10 s hook timeout, so its whole step is bounded to fit with margin: a shorter wait for
 * the lock, at most FINAL_READ_BYTES read over main and every agent file together, then git (2 s limit each) and the flusher spawn.
 * @module session-lock
 */

const path = require('node:path');

const FINAL_LOCK_WAIT_MS = 1500;
const FINAL_READ_BYTES = 8 * 1024 * 1024;
const LIVE_HOLDER_MS = 10 * 60 * 1000;

const intEnv = (value) => (Number.parseInt(value, 10) >= 0 ? Number.parseInt(value, 10) : null);

/** Options for `acquireFileLock`; `final` is the SessionEnd step. */
function lockOpts(env, final = false) {
  const wait = intEnv(env.ADF_TELEMETRY_LOCK_TIMEOUT_MS) ?? 3000;
  return { timeoutMs: final ? Math.min(wait, FINAL_LOCK_WAIT_MS) : wait, retryMs: 25, liveHolderMs: LIVE_HOLDER_MS };
}

const lockPath = (sessionId, spool, env) => path.join(spool.sub('lock', env), `${spool.safeName(sessionId)}.lock`);

/** Bytes a SessionEnd step may read over all files. */
const finalReadBytes = (env) => intEnv(env.ADF_TELEMETRY_FINAL_READ_BYTES) || FINAL_READ_BYTES;

module.exports = { lockOpts, lockPath, finalReadBytes };

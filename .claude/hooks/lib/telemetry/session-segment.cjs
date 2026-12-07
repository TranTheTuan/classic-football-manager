'use strict';

/**
 * session-segment.cjs - the segment a SessionStart(resume) records when it cannot take the session lock.
 * Only the lock holder writes the session state, so a lock-less resume leaves the state alone and writes its segment
 * (start time and start HEAD) to `state/<session>.segment.json`; the next lock holder (SessionStart, Stop, SessionEnd) merges
 * it into the state and removes the file. A later lock-less resume replaces an earlier pending segment. The file lives in the
 * state folder, so the age sweep and the purge clean it like the state itself. Fail soft, never throws.
 * @module session-segment
 */

const fs = require('node:fs');
const path = require('node:path');
const spool = require('./telemetry-spool.cjs');

const name = (sessionId) => `${spool.safeName(sessionId)}.segment.json`;

/** @param {{ started_at: number, start_head: string|null }} segment @returns {boolean} written */
function writePending(sessionId, segment, env) {
  try {
    return spool.writeStateFile(name(sessionId), { started_at: segment.started_at, start_head: segment.start_head || null }, { env });
  } catch {
    return false;
  }
}

/** @returns {{ started_at: number, start_head: string|null }|null} null when none is pending or the file is not valid */
function readPending(sessionId, env) {
  try {
    const seg = spool.readStateFile(name(sessionId), env);
    if (!seg || !Number.isFinite(seg.started_at) || seg.started_at <= 0) return null;
    return { started_at: seg.started_at, start_head: typeof seg.start_head === 'string' && seg.start_head ? seg.start_head : null };
  } catch {
    return null;
  }
}

/**
 * Remove the pending file once `seen` (what the caller merged) is in the state. A segment the caller never read (`seen` is
 * null) or one written meanwhile by another lock-less resume stays for the next lock holder.
 * The resume path takes no lock, so the file is claimed first (rename to a private name) and only the claimed content is judged:
 * a segment written after the caller's read is in the claim, and goes back unless a still later one has taken the name.
 */
function clearPending(sessionId, env, seen) {
  if (!seen) return;
  try {
    const dir = spool.sub('state', env);
    const claimName = `${name(sessionId)}.claim-${process.pid}-${Math.random().toString(36).slice(2, 8)}`;
    const claim = path.join(dir, claimName);
    try { fs.renameSync(path.join(dir, name(sessionId)), claim); } catch { return; } // none, or another holder took it
    try {
      const claimed = spool.readStateFile(claimName, env);
      if (!claimed || claimed.started_at === seen.started_at || !(claimed.started_at > 0)) return;
      // not the merged segment: give it back; a segment written since is later, so it wins and the claim is dropped
      try { fs.linkSync(claim, path.join(dir, name(sessionId))); } catch { /* a later segment is there */ }
    } finally {
      try { fs.unlinkSync(claim); } catch { /* gone */ }
    }
  } catch { /* none */ }
}

/**
 * The state with a new segment: its own start time and start HEAD, no PR links; offsets and the rest are kept.
 * A segment that is not newer than the state's own is already in it (a crash between the state write and the removal of the file):
 * applying it again would wipe the PR links found since.
 */
const withSegment = (state, segment) => (segment && segment.started_at > (state.started_at || 0)
  ? { ...state, started_at: segment.started_at, start_head: segment.start_head, pr_links: [] } : state);

module.exports = { writePending, readPending, clearPending, withSegment };

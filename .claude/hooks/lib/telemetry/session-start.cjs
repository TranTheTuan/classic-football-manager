'use strict';

/**
 * session-start.cjs - the SessionStart handler of the emitter: the session state at the start of a session.
 * Rules:
 * - Only the lock holder replaces or changes a stored state. A missing state is created by any hook, exclusively
 *   (session-facts.cjs `createState`), so it never overwrites one.
 * - A stored state that is newer than this hook's own start is never replaced: an async Stop may have created it and saved
 *   offsets while this hook was still in its git calls, and a fresh copy would make the next Stop send the whole transcript again.
 * - A resume that cannot take the lock records its segment (start time and start HEAD) in a pending file the next lock holder
 *   merges (session-segment.cjs), so the commits and duration of the earlier segment are not counted twice.
 * - The pending file is removed only after the state that holds its segment was written.
 * @module session-start
 */

const { str } = require('../telemetry-values.cjs');
const { acquireFileLock, releaseFileLock } = require('../adf-config-utils.cjs');
const segment = require('./session-segment.cjs');
const { lockOpts, lockPath } = require('./session-lock.cjs');

const hasOffsets = (state) => Boolean(state.offsets && Object.keys(state.offsets).length > 0);

/**
 * The state a SessionStart under the lock should store.
 * @param {string} source startup, clear, resume, compact (anything else is a startup)
 * @param {object} previous the stored state (pending segment applied)
 * @param {object} fresh this hook's own new state (its `started_at` is the start of the hook)
 * @returns {object|null} null when the stored state stays as it is
 */
function nextState(source, previous, fresh) {
  if (source === 'resume' || source === 'compact') {
    // a stored state that began after this hook did was created by a hook that ran meanwhile: it already is the newer segment
    if (source === 'resume' && previous.started_at >= fresh.started_at) return null;
    const state = { ...fresh, offsets: previous.offsets || {}, skill_state: previous.skill_state || null, context_state: previous.context_state || null,
      request_state: previous.request_state || null, tool_state: previous.tool_state || null, harness_version: previous.harness_version || null };
    if (source === 'compact') Object.assign(state, { started_at: previous.started_at, start_head: previous.start_head, pr_links: previous.pr_links || [] });
    return state;
  }
  // startup and clear: a state with progress, or one that began after this hook, belongs to a session that is already running
  return previous.started_at > fresh.started_at || hasOffsets(previous) ? null : fresh;
}

/** `session.start`, after the state is settled. */
function onSessionStart(p, t, facts, spool, env) {
  const source = str(p.source) || 'unknown';
  const fresh = facts.newState(p.cwd); // spawns git: before the lock; its started_at is this hook's start
  const lock = spool.ensureRoot({ env }) ? acquireFileLock(lockPath(p.session_id, spool, env), lockOpts(env)) : null;
  let state = fresh;
  try {
    const stored = spool.readState(p.session_id, env);
    // a segment left by an earlier lock-less resume is merged first, so a compact keeps it and a resume replaces it
    const pending = stored && lock ? segment.readPending(p.session_id, env) : null;
    const previous = stored && segment.withSegment(stored, pending);
    if (!previous) {
      state = facts.createState(p.session_id, fresh, env);
    } else if (!lock) {
      const resumed = source === 'resume' && fresh.started_at > previous.started_at;
      if (resumed) segment.writePending(p.session_id, fresh, env);
      state = resumed ? segment.withSegment(previous, fresh) : previous;
    } else {
      const next = nextState(source, previous, fresh);
      state = next || previous;
      if (next && spool.writeState(p.session_id, next, { env }) && pending) segment.clearPending(p.session_id, env, pending);
    }
  } finally {
    releaseFileLock(lock);
  }
  const attrs = { source, mode: require('../adf-mode.cjs').getMode(p.cwd).mode, ...facts.startFacts(p.cwd, state) };
  if (str(p.model)) attrs.model = p.model;
  if (str(p.permission_mode)) attrs.permission_mode = p.permission_mode;
  t.record('session.start', attrs, { sessionId: p.session_id, cwd: p.cwd, state, env });
}

module.exports = { onSessionStart, nextState };

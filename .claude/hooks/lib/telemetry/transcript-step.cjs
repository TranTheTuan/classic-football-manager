'use strict';

/**
 * transcript-step.cjs - the transcript read of Stop and SessionEnd, under the per-session lock.
 * Records `turn.stop`, then saves offsets and PR links only when every event was written or held on purpose. The lock and read model is the one
 * of session-start.cjs and session-segment.cjs: only the lock holder changes an existing state.
 * @module transcript-step
 */

const { str } = require('../telemetry-values.cjs');
const { acquireFileLock, releaseFileLock } = require('../adf-config-utils.cjs');
const { readTranscriptDelta } = require('../transcript-delta.cjs');
const { markSent } = require('../transcript-agent-tasks.cjs');
const segment = require('./session-segment.cjs');
const { lockOpts, lockPath, finalReadBytes } = require('./session-lock.cjs');

const MAX_PR_LINKS = 50;

/**
 * Read the transcript delta under the per-session lock, record `turn.stop`, then save offsets and PR links.
 * The event is appended before the offsets are saved: a crash in between repeats ids (deduped by key), never loses them.
 * Only the holder changes an existing state; a missing one is created first, without the lock (git runs there, never under it).
 * @param {{ final: boolean }} mode `final` is the SessionEnd step: shorter lock wait, one byte budget over all files
 * @param {{ unread?: boolean }} [info] set `unread` when bytes of the transcript stayed unread
 * @returns {object} the state after the step
 */
function transcriptStep(p, t, facts, spool, env, { final }, info = {}) {
  // nothing is read without the spool root or the lock: SessionEnd reports the transcript as unread
  const skipped = () => { if (str(p.transcript_path)) info.unread = true; };
  if (!spool.ensureRoot({ env })) { skipped(); return facts.ensureState(p.session_id, p.cwd, env); }
  // a missing state is created before the lock (git runs there, never under it); an existing one is read once, under the lock
  if (!facts.hasState(p.session_id, env)) facts.ensureState(p.session_id, p.cwd, env);
  const lock = acquireFileLock(lockPath(p.session_id, spool, env), lockOpts(env, final));
  // Without the lock nothing is read and nothing recorded (an empty 'unavailable' turn would count as missing tokens);
  // the next Stop or SessionEnd picks the lines up
  // (a segment still pending is shown in the returned state for the session summary, not written)
  if (!lock) {
    skipped();
    return segment.withSegment(spool.readState(p.session_id, env) || facts.ensureState(p.session_id, p.cwd, env), segment.readPending(p.session_id, env));
  }
  try {
    const stored = spool.readState(p.session_id, env) || facts.ensureState(p.session_id, p.cwd, env);
    const pending = segment.readPending(p.session_id, env);
    const state = segment.withSegment(stored, pending);
    const delta = readTranscriptDelta(str(p.transcript_path), state.offsets, {
      skillState: state.skill_state, contextState: state.context_state, requestState: state.request_state, toolState: state.tool_state, projectDir: p.cwd,
      ...(final ? { maxTotalBytes: finalReadBytes(env) } : {}),
    });
    info.unread = delta.more === true;
    const harnessVersion = delta.version || state.harness_version || null;
    const ctx = { sessionId: p.session_id, cwd: p.cwd, state, harnessVersion, env };
    // each event is written, held by a project block (an intended drop, counted) or failed (nothing written)
    let failed = false;
    let held = 0;
    const record = (name, attrs) => {
      const outcome = {};
      if (t.record(name, attrs, { ...ctx, outcome })) return true;
      if (!outcome.held) { failed = true; return false; }
      held += 1;
      return true;
    };
    // the task text a model gave to each subagent: content tier only (the collector routes agent.task there)
    const taskIds = delta.agentTasks.filter((task) => record('agent.task', task)).map((task) => task.agent_tool_use_id);
    const empty = delta.usage.length === 0 && delta.tools.length === 0 && delta.skillStarts.length === 0 && delta.promptContexts.length === 0;
    // A task whose write failed keeps the offsets back, so the next Stop reads the whole delta again: its turn.stop waits for that
    // step (sent now it would be sent twice). SessionEnd has no next step, so it records the turn.stop anyway.
    if ((!final || !empty) && (final || !failed)) {
      const attrs = { usage: delta.usage, tools: delta.tools, tokens_status: delta.status, final };
      if (delta.skillStarts.length) attrs.skill_starts = delta.skillStarts;
      if (delta.promptContexts.length) attrs.prompt_contexts = delta.promptContexts;
      record('turn.stop', attrs);
    }
    // one counter file per step, not per event
    spool.addDropped(held, { env });
    if (failed) {
      // nothing advances, so the next Stop reads the same lines again; the tasks already written are remembered so they are not sent twice
      const known = stored.skill_state && Array.isArray(stored.skill_state.sent) ? stored.skill_state.sent : [];
      const sent = known.filter((id) => typeof id === 'string');
      for (const id of taskIds) if (!sent.includes(id)) markSent(sent, id);
      if (taskIds.length) spool.writeState(p.session_id, { ...stored, skill_state: { ...(stored.skill_state || {}), sent } }, { env });
    } else if (delta.offsets) {
      const links = [...new Set([...(state.pr_links || []), ...delta.prLinks])].slice(-MAX_PR_LINKS);
      Object.assign(state, { offsets: delta.offsets, skill_state: delta.skillState, context_state: delta.contextState, request_state: delta.requestState, tool_state: delta.toolState, pr_links: links, harness_version: harnessVersion });
      // the pending file goes only once the state that holds its segment is saved, and only the segment this step merged
      if (spool.writeState(p.session_id, state, { env }) && pending) segment.clearPending(p.session_id, env, pending);
    }
    return state;
  } finally {
    releaseFileLock(lock);
  }
}

module.exports = { transcriptStep };

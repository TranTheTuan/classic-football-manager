#!/usr/bin/env node
/**
 * telemetry-emit.cjs - one hook for SessionStart, UserPromptSubmit, SubagentStop, Stop and SessionEnd: writes
 * usage events to the local spool (lib/telemetry) and starts the detached flusher at Stop and SessionEnd.
 * Registered async for every event but SessionEnd, so it never blocks a turn; SessionEnd is synchronous (Claude Code
 * does not promise to wait for an async hook at exit) with a 10 s timeout, and its work is bounded to fit under it.
 * Never fails a turn: any error is logged and ignored.
 * Off with `telemetry.enabled: false` or `hooks.telemetry-emit: false` in adf-config.json, or ADF_TELEMETRY=0.
 * What is collected: .claude/hooks/docs/telemetry.md
 */

'use strict';

const fs = require('node:fs');
const path = require('node:path');

const SLASH = /^\s*(\/[A-Za-z][\w:.-]*)(?=\s|$)/;
const { PROMPT_ID, str } = require('./lib/telemetry-values.cjs');

// The session lock, the SessionStart state rules and the transcript step live in lib/telemetry (session-lock, session-start,
// transcript-step); they load only for the events that need them.
const onSessionStart = (...args) => require('./lib/telemetry/session-start.cjs').onSessionStart(...args);
const transcriptStep = (...args) => require('./lib/telemetry/transcript-step.cjs').transcriptStep(...args);

function onPrompt(p, t, facts, spool, env) {
  const state = spool.readState(p.session_id, env) || facts.ensureState(p.session_id, p.cwd, env);
  const text = typeof p.prompt === 'string' ? p.prompt : '';
  const attrs = { text };
  // SessionStart input carries no permission mode; the prompt input does
  if (str(p.permission_mode)) attrs.permission_mode = p.permission_mode;
  const slash = SLASH.exec(text);
  if (slash) attrs.slash_command = slash[1];
  // the same id the transcript gives its user lines as `promptId`: it joins a skill start to the prompt behind it
  if (typeof p.prompt_id === 'string' && PROMPT_ID.test(p.prompt_id)) attrs.prompt_id = p.prompt_id;
  t.record('prompt.submit', attrs, { sessionId: p.session_id, cwd: p.cwd, state, env });
}

function onSubagentStop(p, t, facts, spool, env) {
  const state = facts.ensureState(p.session_id, p.cwd, env);
  // An empty agent_type is the compaction request
  t.record('subagent.stop', { agent_type: str(p.agent_type) || 'compact' }, { sessionId: p.session_id, cwd: p.cwd, state, env });
}

function onStop(p, t, facts, spool, env) {
  transcriptStep(p, t, facts, spool, env, { final: false });
  t.spawnFlush({ cwd: p.cwd, env });
}

function onSessionEnd(p, t, facts, spool, env) {
  const info = {};
  const state = transcriptStep(p, t, facts, spool, env, { final: true }, info);
  const dropped = spool.takeDropped(env);
  const attrs = {
    duration_s: Math.max(0, Math.round((Date.now() - (state.started_at || Date.now())) / 100) / 10),
    pr_links: state.pr_links || [],
    events_dropped: dropped,
  };
  if (str(p.reason)) attrs.reason = p.reason;
  // the step reads a bounded amount: say so when part of the transcript (and its agent files) stayed unread
  if (info.unread) attrs.transcript_unread = true;
  const commits = facts.countCommits(p.cwd, state.start_head, state.actor && state.actor.email);
  if (commits !== null) attrs.commits = commits;
  // the count was taken from the counter: when the event is not written it goes back, so the next report still has it;
  // an event held by a project block is a drop too, counted once with it
  const outcome = {};
  let written = false;
  try { written = t.record('session.end', attrs, { sessionId: p.session_id, cwd: p.cwd, state, env, outcome }); } finally { if (!written) spool.addDropped(dropped + (outcome.held ? 1 : 0), { env }); }
  t.spawnFlush({ cwd: p.cwd, env });
}

const HANDLERS = {
  SessionStart: onSessionStart,
  UserPromptSubmit: onPrompt,
  SubagentStop: onSubagentStop,
  Stop: onStop,
  SessionEnd: onSessionEnd,
};

/**
 * The emitter for one hook run whose caller has checked that telemetry is on: events go through write() (no second
 * config check) and the project id is worked out once (git-root walk and remote parse) for every event of the run,
 * while the session lock may be held.
 */
function enabledEmitter(t) {
  let project = null;
  return {
    record(name, attrs, ctx) {
      if (!project) project = require('./lib/telemetry/telemetry-identity.cjs').projectId(ctx.cwd || process.cwd(), ctx.state);
      return t.write(name, attrs, { ...ctx, project });
    },
    // the run's own verdict is passed on: the flusher start does not read the config again
    spawnFlush: (ctx) => t.spawnFlush({ ...ctx, enabled: true }),
  };
}

function main() {
  const stdin = fs.readFileSync(0, 'utf8').trim();
  if (!stdin) return;
  const payload = JSON.parse(stdin);
  if (!payload || typeof payload !== 'object') return;
  const p = { ...payload, cwd: str(payload.cwd) || process.cwd() };
  const env = process.env;
  const t = require('./lib/telemetry/index.cjs');
  // the config verdict is worked out once per run and shared with the sweep and the flusher start
  const enabled = require('./lib/telemetry/telemetry-config.cjs').isEnabled(p.cwd, env);
  t.sweep({ cwd: p.cwd, sessionId: str(p.session_id) || undefined, env, enabled });
  const handler = HANDLERS[p.hook_event_name];
  if (!handler || !str(p.session_id) || !enabled) return;
  handler(p, enabledEmitter(t), require('./lib/telemetry/session-facts.cjs'), require('./lib/telemetry/telemetry-spool.cjs'), env);
}

if (require.main === module) {
  try {
    main();
  } catch (error) {
    try { require('./lib/hook-logger.cjs').logHookCrash('telemetry-emit', error, { event: 'telemetry' }); } catch { /* logging is best-effort */ }
  }
  process.exit(0);
}

module.exports = { HANDLERS, SLASH, enabledEmitter };

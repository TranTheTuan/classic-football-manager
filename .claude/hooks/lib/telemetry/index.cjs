/**
 * telemetry/index.cjs - public entry of the usage-telemetry emitter. Every function fails open:
 * it returns a falsy value and never throws into a hook. `record()` and `recordGuard()` make no
 * network call and start no child process; only `spawnFlush()` starts the detached flusher.
 *
 * ctx shape (all optional except sessionId):
 *   sessionId       string   hook payload `session_id`
 *   cwd             string   hook payload `cwd` (project id and config are resolved from it)
 *   harnessVersion  string?  Claude Code version when known (transcript `version`); else null
 *   state           object?  `state/<session>.json` the caller already read, or null when absent;
 *                            leave undefined to let record() read it once. Fields used:
 *                            harness_version, actor {email, host, os_user}, local_project_id
 *   actor           object?  overrides state.actor (async hooks that just computed it)
 *   project         {id, remote}? the project id the caller already worked out, else it is read from cwd
 *   outcome         object? write() sets `held: true` on it when a project block dropped the event on purpose
 *   env, now        injected for tests
 *
 * @module telemetry
 */

'use strict';

const path = require('node:path');
const cp = require('node:child_process');
const cfg = require('./telemetry-config.cjs');
const spool = require('./telemetry-spool.cjs');

// The envelope (masking rules) and the flusher (http, https, otlp) load on first use, so a guard
// that records nothing while telemetry is dormant pays for neither.

/**
 * Append one masked event to the spool.
 * @param {string} name event.name
 * @param {Record<string, unknown>} attrs
 * @param {object} ctx see header
 * @returns {boolean} whether an event was written
 */
function record(name, attrs, ctx = {}) {
  try {
    if (!cfg.isEnabled(ctx.cwd, ctx.env || process.env)) return false;
    return write(name, attrs, ctx);
  } catch {
    return false;
  }
}

const restoreDropped = (n, env) => { try { spool.addDropped(n, { env }); } catch { /* best effort */ } };

/** The write half of record(), for callers that already checked that telemetry is enabled. Fails open. */
function write(name, attrs, ctx) {
  const env = ctx.env || process.env;
  let taken = 0; // dropped events this event carries: put back when the event is not written
  try {
    const { buildEvent } = require('./telemetry-envelope.cjs');
    const state = ctx.state !== undefined ? ctx.state : spool.readState(ctx.sessionId, env);
    const input = { ...(attrs || {}) };
    if (name === 'session.start' && input.spool_dropped === undefined) input.spool_dropped = taken = spool.takeDropped(env);
    const event = buildEvent(name, input, { ...ctx, state, env });
    const blocked = spool.readStateFile('blocked-projects.json', env);
    const held = blocked && blocked[spool.blockKey(event['project.id'])] > (typeof ctx.now === 'function' ? ctx.now() : Date.now());
    if (held && ctx.outcome) ctx.outcome.held = true;
    const written = !held && spool.append(event['session.id'], event, { env });
    if (!written) restoreDropped(taken, env);
    return Boolean(written);
  } catch {
    restoreDropped(taken, env);
    return false;
  }
}

/**
 * Record a guard decision: one state read, one append, no git and no child process.
 * @param {string} hook guard hook name
 * @param {'ask'|'deny'|'block'} decision
 * @param {string} [rule] short rule code, never a path or value
 * @param {{ session_id?: string, cwd?: string, tool_use_id?: string }} payload hook input
 * @param {{ env?: NodeJS.ProcessEnv }} [ctx] injected for tests
 * @returns {boolean}
 */
function recordGuard(hook, decision, rule, payload, ctx = {}) {
  try {
    const p = payload || {};
    const env = ctx.env || process.env;
    if (!cfg.isEnabled(p.cwd, env)) return false;
    const state = spool.readState(p.session_id, env);
    const attrs = { hook, decision, state_missing: !state };
    if (rule) attrs.rule = rule;
    if (p.tool_use_id) attrs.tool_use_id = p.tool_use_id;
    return write('guard.decision', attrs, { sessionId: p.session_id, cwd: p.cwd, state: state || null, env });
  } catch {
    return false;
  }
}

const hasWork = (env) => spool.listFiles(spool.sub('spool', env)).some((f) => /\.(jsonl|sending|batch)$/.test(f.name));

/**
 * Start the detached flusher (Stop/SessionEnd). Skipped when disabled, backed off or nothing is spooled.
 * @param {{ cwd?: string, env?: NodeJS.ProcessEnv, now?: number }} [ctx]
 * @returns {boolean} whether a flusher was started
 */
function spawnFlush(ctx = {}) {
  try {
    const env = ctx.env || process.env;
    const enabled = typeof ctx.enabled === 'boolean' ? ctx.enabled : cfg.isEnabled(ctx.cwd, env);
    if (!enabled || require('./telemetry-flush.cjs').backoffRemaining(ctx.now || Date.now(), env) || !hasWork(env)) return false;
    const childEnv = { ...env };
    // the flusher tunnels through HTTPS_PROXY itself (telemetry-proxy.cjs); Node's own proxy switch would route that tunnel request through the proxy again
    delete childEnv.NODE_USE_ENV_PROXY;
    const child = cp.spawn(process.execPath, [path.join(__dirname, 'telemetry-flush.cjs')], {
      detached: true, stdio: 'ignore', windowsHide: true, env: childEnv,
    });
    child.on('error', () => {});
    child.unref();
    return true;
  } catch {
    return false;
  }
}

/**
 * Enforce caps, or purge. Call on every hook entry. Machine-level off (`ADF_TELEMETRY=0`, empty key)
 * purges the whole spool; a folder that is not enabled purges only what the sessions of that folder queued, so other
 * folders' queues stay intact, also those of the same repository. Both run at most once an hour.
 * @param {{ cwd?: string, sessionId?: string, env?: NodeJS.ProcessEnv, now?: number, enabled?: boolean }} [ctx] `enabled`: the caller's own config verdict
 */
function sweep(ctx = {}) {
  try {
    const env = ctx.env || process.env;
    const machineOn = env.ADF_TELEMETRY !== '0' && Boolean(cfg.effectiveKey(env));
    if (machineOn && !(typeof ctx.enabled === 'boolean' ? ctx.enabled : cfg.isEnabled(ctx.cwd, env))) {
      require('./telemetry-purge.cjs').purgeFolder(ctx.cwd || process.cwd(), { env, sessionId: ctx.sessionId, ...(ctx.now ? { now: ctx.now } : {}) });
    }
    return spool.sweep({ enabled: machineOn, env, ...(ctx.now ? { now: ctx.now } : {}) });
  } catch {
    return {};
  }
}

module.exports = { record, write, recordGuard, spawnFlush, sweep };

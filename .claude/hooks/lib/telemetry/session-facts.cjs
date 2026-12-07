/**
 * session-facts.cjs - per-session facts the async hooks gather once and cache in state/<session>.json.
 * Spawns git, so only telemetry-emit.cjs (async hooks) calls it; guards never do.
 * @module session-facts
 */

'use strict';

const fs = require('node:fs');
const path = require('node:path');
const identity = require('./telemetry-identity.cjs');
const spool = require('./telemetry-spool.cjs');

const git = identity.runGit;

const safe = (fn) => { try { return fn() || null; } catch { return null; } };

/** @returns {string|null} current HEAD sha when it looks like a sha */
function headSha(cwd, run = git) {
  const sha = safe(() => run(cwd, ['rev-parse', 'HEAD']));
  return sha && /^[0-9a-f]{7,64}$/.test(sha) ? sha : null;
}

/**
 * Build a fresh session state (actor, `local:` project id, start HEAD).
 * @param {string} cwd
 * @param {{ now?: number, run?: Function }} [opts]
 */
function newState(cwd, { now = Date.now(), run = git } = {}) {
  const hasRemoteId = Boolean(identity.projectId(cwd, null).id);
  return {
    started_at: now,
    // where the session runs: the flusher re-checks this folder's opt-out before it sends the session's events (local only)
    cwd: typeof cwd === 'string' ? cwd : null,
    actor: identity.actor(cwd, run),
    local_project_id: hasRemoteId ? null : identity.localProjectId(cwd, run),
    start_head: headSha(cwd, run),
    harness_version: null,
    offsets: {},
    pr_links: [],
  };
}

/**
 * Create the state file only when none exists: the content is written to a temp file and hard-linked into place, so a
 * reader never sees a half-written state and a state another hook stored meanwhile is never replaced.
 * @returns {boolean} whether this call created the file
 */
function createStateFile(sessionId, state, env) {
  if (!spool.ensureRoot({ env })) return false;
  const file = path.join(spool.sub('state', env), `${spool.safeName(sessionId)}.json`);
  const tmp = `${file}.${process.pid}.${Math.random().toString(36).slice(2)}`;
  try {
    fs.writeFileSync(tmp, JSON.stringify(state), { mode: 0o600 });
    try {
      fs.linkSync(tmp, file);
      return true;
    } catch (error) {
      if (error && error.code === 'EEXIST') return false;
      // a file system without hard links: exclusive create is still never an overwrite
      fs.writeFileSync(file, JSON.stringify(state), { mode: 0o600, flag: 'wx' });
      return true;
    }
  } catch {
    return false;
  } finally {
    try { fs.unlinkSync(tmp); } catch { /* gone */ }
  }
}

/**
 * Store `state` as the session's state when none is stored yet. Never replaces one: when a hook stored a state meanwhile,
 * that one is returned.
 * @returns {object} the state that is stored, or `state` itself when nothing could be stored
 */
function createState(sessionId, state, env = process.env) {
  if (createStateFile(sessionId, state, env)) return state;
  return spool.readState(sessionId, env) || state;
}

/** Whether a state file is stored (a stat, no read): lets a hook skip the read and create step when it is there. */
function hasState(sessionId, env = process.env) {
  try { return fs.existsSync(path.join(spool.sub('state', env), `${spool.safeName(sessionId)}.json`)); } catch { return false; }
}

/**
 * The cached state, created when missing (the first async hook of a session does this) without the session lock: the
 * create is exclusive, so a state a lock holder saved meanwhile is never overwritten.
 * @returns {object} state; never throws
 */
function ensureState(sessionId, cwd, env = process.env) {
  try {
    return spool.readState(sessionId, env) || createState(sessionId, newState(cwd), env);
  } catch {
    return { started_at: Date.now(), actor: null, local_project_id: null, start_head: null, harness_version: null, offsets: {}, pr_links: [] };
  }
}

/** Branch and start HEAD for `session.start` (HEAD comes from the state, already read). */
function startFacts(cwd, state) {
  const out = {};
  const branch = safe(() => git(cwd, ['rev-parse', '--abbrev-ref', 'HEAD']));
  if (branch && branch !== 'HEAD') out.branch = branch;
  if (state && state.start_head) out.head_sha = state.start_head;
  return out;
}

/**
 * Commits by `email` since `startHead`; null when unknown. The email is matched literally and whole
 * (`<email>` as in the `Name <email>` ident), so `.` matches no other character and `x@y.com` misses `ax@y.com`.
 */
function countCommits(cwd, startHead, email, run = git) {
  if (!startHead || !email) return null;
  const n = Number(safe(() => run(cwd, ['rev-list', '--count', `${startHead}..HEAD`, '--fixed-strings', `--author=<${email}>`])));
  return Number.isInteger(n) && n >= 0 ? n : null;
}

module.exports = { newState, ensureState, createState, hasState, startFacts, headSha, countCommits };

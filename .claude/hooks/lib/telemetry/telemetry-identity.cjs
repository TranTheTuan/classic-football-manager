/**
 * telemetry-identity.cjs - who and where an event comes from. Project id is resolved from the
 * git config on disk only (no child process); `localProjectId` and `actor` spawn git and are for
 * async hooks, whose results the caller caches in the session state.
 * @module telemetry-identity
 */

'use strict';

const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
const { execFileSync } = require('node:child_process');
const { canonicalUrl } = require('../git-remote-url.cjs');

const sha256 = (text) => crypto.createHash('sha256').update(text).digest('hex');
const isFile = (p) => { try { return fs.statSync(p).isFile(); } catch { return false; } };

/**
 * Walk up from `cwd` to the nearest `.git` (directory, or a file with `gitdir:` for worktrees).
 * @param {string} cwd
 * @returns {{ root: string, commonDir: string }|null} commonDir holds `config`
 */
function findGitRoot(cwd) {
  let dir = path.resolve(String(cwd || ''));
  for (let i = 0; i < 64; i += 1) {
    const dotGit = path.join(dir, '.git');
    try {
      const st = fs.statSync(dotGit);
      if (st.isDirectory()) return { root: dir, commonDir: dotGit };
      const m = /^gitdir:\s*(.+)$/m.exec(fs.readFileSync(dotGit, 'utf8'));
      if (m) {
        const gitDir = path.resolve(dir, m[1].trim());
        let commonDir = gitDir;
        try { commonDir = path.resolve(gitDir, fs.readFileSync(path.join(gitDir, 'commondir'), 'utf8').trim()); } catch { /* plain gitdir */ }
        return { root: dir, commonDir };
      }
    } catch { /* keep walking */ }
    const parent = path.dirname(dir);
    if (parent === dir) return null;
    dir = parent;
  }
  return null;
}

/** @returns {Array<{ name: string, url: string }>} remotes in file order */
function parseRemotes(configText) {
  const remotes = [];
  let current = null;
  for (const line of String(configText).split(/\r?\n/)) {
    const section = /^\s*\[(.+?)\]\s*$/.exec(line);
    if (section) {
      const remote = /^remote\s+"(.*)"$/.exec(section[1].trim());
      current = remote ? { name: remote[1], url: '' } : null;
      if (current) remotes.push(current);
      continue;
    }
    const url = current && /^\s*url\s*=\s*(.+?)\s*$/.exec(line);
    if (url && !current.url) current.url = url[1];
  }
  return remotes.filter((r) => r.url);
}

/**
 * @param {string} cwd
 * @param {{ local_project_id?: string }|null} [state] cached `local:` id
 * @returns {{ id: string|null, remote: string|null }}
 */
function projectId(cwd, state) {
  try {
    const git = findGitRoot(cwd);
    if (!git) return { id: null, remote: null };
    const file = path.join(git.commonDir, 'config');
    const remotes = isFile(file) ? parseRemotes(fs.readFileSync(file, 'utf8')) : [];
    const chosen = remotes.find((r) => r.name === 'origin' && canonicalUrl(r.url)) || remotes.find((r) => canonicalUrl(r.url));
    if (chosen) return { id: canonicalUrl(chosen.url).toLowerCase(), remote: chosen.name };
    return { id: state && typeof state.local_project_id === 'string' ? state.local_project_id : null, remote: null };
  } catch {
    return { id: null, remote: null };
  }
}

function runGit(cwd, args, timeoutMs = 2000) {
  return execFileSync('git', ['-C', cwd, ...args], {
    encoding: 'utf8', timeout: timeoutMs, windowsHide: true, stdio: ['ignore', 'pipe', 'ignore'],
    env: { ...process.env, GIT_TERMINAL_PROMPT: '0' },
  }).trim();
}

/** `local:` + first 16 hex of sha256(root commit sha). Spawns git: async hooks only. */
function localProjectId(cwd, git = runGit) {
  try {
    const first = git(cwd, ['rev-list', '--max-parents=0', 'HEAD']).split(/\s+/)[0];
    return first ? `local:${sha256(first).slice(0, 16)}` : null;
  } catch { return null; }
}

/** @returns {{ email: string|null, host: string|null, os_user: string|null }} spawns git: async hooks only */
function actor(cwd, git = runGit) {
  const safe = (fn) => { try { return fn() || null; } catch { return null; } };
  return {
    email: safe(() => git(cwd, ['config', 'user.email'])),
    host: safe(() => os.hostname()),
    os_user: safe(() => os.userInfo().username),
  };
}

/** Provider from variable names and the base-url host only; values are never copied. */
function providerKind(env = process.env) {
  const set = (name) => Boolean(env[name]) && env[name] !== '0' && env[name] !== 'false';
  let kind = 'anthropic';
  if (set('CLAUDE_CODE_USE_BEDROCK')) kind = 'bedrock';
  else if (set('CLAUDE_CODE_USE_VERTEX')) kind = 'vertex';
  else if (set('CLAUDE_CODE_USE_FOUNDRY')) kind = 'foundry';
  else if (env.ANTHROPIC_BASE_URL) kind = 'gateway';
  const out = { kind, api_key_present: Boolean(env.ANTHROPIC_API_KEY) };
  if (env.ANTHROPIC_BASE_URL) {
    try { out.base_url_host = new URL(env.ANTHROPIC_BASE_URL).hostname; } catch { out.kind = kind === 'gateway' ? 'other' : kind; }
  }
  return out;
}

let cachedVersion;
/** @returns {string|null} version from `.claude/metadata.json` */
function adfVersion() {
  if (cachedVersion !== undefined) return cachedVersion;
  try {
    const v = JSON.parse(fs.readFileSync(path.join(__dirname, '..', '..', '..', 'metadata.json'), 'utf8')).version;
    cachedVersion = typeof v === 'string' ? v : null;
  } catch { cachedVersion = null; }
  return cachedVersion;
}

/** @returns {string|null} first 8 hex of sha256(key), null for an empty key */
function keyFingerprint(key) {
  return key ? sha256(String(key)).slice(0, 8) : null;
}

module.exports = { findGitRoot, parseRemotes, projectId, localProjectId, actor, providerKind, adfVersion, keyFingerprint, runGit };

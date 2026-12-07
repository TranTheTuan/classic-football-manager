/**
 * telemetry-config.cjs - compiled-in endpoint, org key and enablement rules.
 * An empty INGEST_KEY is the dormant switch: telemetry is off and the spool is purged.
 * @module telemetry-config
 */

'use strict';

const os = require('node:os');
const path = require('node:path');
const fs = require('node:fs');
const { isHookEnabled } = require('../adf-config-utils.cjs');
const { findGitRoot } = require('./telemetry-identity.cjs');

const ENDPOINT = 'https://adf-telemetry.sotatek.works/v1/logs';
const INGEST_KEY = 'JrvnGAK46EfkF15J5V5QEJCpv8KbLR93j0Clo2bIrq2v49TQ';
const DEFAULT_ON = true;
const PRODUCTION_HOST = 'adf-telemetry.sotatek.works';
const LOOPBACK_HOSTS = new Set(['localhost', '127.0.0.1', '::1', '[::1]']);

const isLoopbackHost = (host) => LOOPBACK_HOSTS.has(String(host).toLowerCase());

function parseUrl(text) {
  try { return new URL(String(text)); } catch { return null; }
}

/** Loopback override URL (http or https) or null. Anything else is ignored. */
function loopbackOverride(env) {
  const url = env.ADF_TELEMETRY_ENDPOINT ? parseUrl(env.ADF_TELEMETRY_ENDPOINT) : null;
  if (!url || !/^https?:$/.test(url.protocol) || url.username || url.password || !isLoopbackHost(url.hostname)) return null;
  return url;
}

/** @returns {string} the endpoint to use: a loopback override (tests) or the compiled-in constant */
function resolveEndpoint(env = process.env) {
  const override = loopbackOverride(env);
  return override ? override.href : ENDPOINT;
}

/**
 * @returns {string} the key to send: on a loopback endpoint only ADF_TELEMETRY_TEST_KEY (the org key
 * never goes to a local listener), otherwise the compiled-in key. `ingestKey` is injectable for tests.
 */
function effectiveKey(env = process.env, ingestKey = INGEST_KEY) {
  if (loopbackOverride(env)) return env.ADF_TELEMETRY_TEST_KEY ? String(env.ADF_TELEMETRY_TEST_KEY) : '';
  return ingestKey;
}

/** @returns {boolean} whether the org key may be sent to this URL: production host over https, or loopback */
function mayReceiveKey(urlText) {
  const url = parseUrl(urlText);
  if (!url || url.username || url.password) return false;
  if (isLoopbackHost(url.hostname)) return /^https?:$/.test(url.protocol);
  return url.protocol === 'https:' && url.hostname.toLowerCase() === PRODUCTION_HOST;
}

/** @returns {Record<string,string>} Authorization header, empty when the host may not receive the key */
function authHeaders(urlText, key) {
  return key && mayReceiveKey(urlText) ? { Authorization: `Bearer ${key}` } : {};
}

/** Directories whose adf-config.json may switch telemetry off: the hook cwd, its git toplevel (the member project), the workspace root. */
function configDirs(cwd) {
  const dirs = [cwd];
  const git = findGitRoot(cwd);
  if (git) dirs.push(git.root);
  try {
    const ws = require('../workspace-manifest.cjs').findWorkspaceRoot(cwd);
    if (ws) dirs.push(ws);
  } catch { /* no workspace */ }
  return [...new Set(dirs.map((d) => path.resolve(d)))];
}

/**
 * Folders above the hook cwd that `configDirs` does not read, up to the filesystem root, skipping the home directory
 * (a config there would be a personal switch, out of scope). A config there can only switch telemetry or text off:
 * an opted-out project still stops a session that runs in a nested repo or submodule. `env.HOME` is injectable for tests.
 */
function outerDirs(cwd, known, env = process.env) {
  const home = path.resolve(env.HOME || os.homedir());
  const seen = new Set(known);
  const out = [];
  for (let dir = path.resolve(cwd); path.dirname(dir) !== dir;) {
    dir = path.dirname(dir);
    if (dir !== home && !seen.has(dir)) out.push(dir);
  }
  return out;
}

/** One section of `<dir>/.claude/config/adf-config.json`, read from that exact directory (no CLAUDE_PROJECT_DIR remap). */
function readSection(dir, key) {
  try {
    const value = JSON.parse(fs.readFileSync(path.join(dir, '.claude', 'config', 'adf-config.json'), 'utf8'))?.[key];
    return value && typeof value === 'object' && !Array.isArray(value) ? value : {};
  } catch {
    return {};
  }
}

const isDirectory = (dir) => { try { return fs.statSync(dir).isDirectory(); } catch { return false; } };

/**
 * The one send-or-drop decision for the folder a session ran in. First matching row wins:
 *
 * | folder state                              | send            | reason         |
 * | ADF_TELEMETRY=0 (machine switch)          | no              | env_off        |
 * | no folder known (state without a cwd)     | yes (not ours)  | folder_unknown |
 * | folder no longer exists (removed checkout)| no              | folder_gone    |
 * | `hooks.telemetry-emit` false in a config  | no              | hook_off       |
 * | `telemetry.enabled` false in a config     | no              | config_off     |
 * |   (both also read from every folder above, except the home directory: an outer project's opt-out wins) |
 * | `telemetry.enabled` true in a config      | yes             | config_on      |
 * | no config says anything                   | DEFAULT_ON      | default_on / default_off |
 * | the check itself failed                   | no              | error          |
 *
 * A removed folder cannot show that it still opts in, so what is not enabled is not sent; the caller counts the drop.
 * Configs read: the folder, its git toplevel and the workspace root, never the running process's own.
 * @param {string|null|undefined} folder
 * @param {NodeJS.ProcessEnv} [env]
 * @param {{ defaultOn?: boolean }} [opts] `defaultOn` is injectable for tests
 * @returns {{ send: boolean, reason: string }}
 */
function decide(folder, env = process.env, { defaultOn = DEFAULT_ON } = {}) {
  try {
    if (env.ADF_TELEMETRY === '0') return { send: false, reason: 'env_off' };
    if (typeof folder !== 'string' || !folder) return { send: true, reason: 'folder_unknown' };
    if (!isDirectory(folder)) return { send: false, reason: 'folder_gone' };
    const dirs = configDirs(folder);
    const offDirs = [...dirs, ...outerDirs(folder, dirs, env)];
    if (offDirs.some((dir) => readSection(dir, 'hooks')['telemetry-emit'] === false)) return { send: false, reason: 'hook_off' };
    const sections = dirs.map((dir) => readSection(dir, 'telemetry'));
    if (offDirs.some((dir) => readSection(dir, 'telemetry').enabled === false)) return { send: false, reason: 'config_off' };
    if (sections.some((s) => s.enabled === true)) return { send: true, reason: 'config_on' };
    return { send: defaultOn, reason: defaultOn ? 'default_on' : 'default_off' };
  } catch {
    return { send: false, reason: 'error' };
  }
}

/**
 * Whether prompt and task text may leave the machine: a config says `telemetry.enabled: true` AND one says
 * `telemetry.content: true`, none says `content: false`, and decide() still sends for the folder. The default-on
 * switch never grants content. Anything unknown (no folder, a check that failed) answers false: the text is withheld.
 * @param {string|null|undefined} folder
 * @param {NodeJS.ProcessEnv} [env]
 * @param {{ defaultOn?: boolean }} [opts] passed to decide(); injectable for tests
 * @returns {boolean}
 */
function contentOptIn(folder, env = process.env, opts = {}) {
  try {
    if (typeof folder !== 'string' || !folder) return false;
    const verdict = decide(folder, env, opts);
    if (!verdict.send || verdict.reason === 'folder_unknown') return false;
    const dirs = configDirs(folder);
    const sections = dirs.map((dir) => readSection(dir, 'telemetry'));
    const outerOff = outerDirs(folder, dirs, env).some((dir) => readSection(dir, 'telemetry').content === false);
    return !outerOff && sections.some((s) => s.enabled === true) && sections.some((s) => s.content === true) && !sections.some((s) => s.content === false);
  } catch {
    return false;
  }
}

/**
 * @param {string} [cwd]
 * @param {NodeJS.ProcessEnv} [env]
 * @returns {boolean}
 */
function isEnabled(cwd = process.cwd(), env = process.env) {
  try {
    if (!effectiveKey(env)) return false;
    if (isHookEnabled('telemetry-emit') === false) return false;
    const verdict = decide(cwd, env);
    return verdict.send && verdict.reason !== 'folder_unknown';
  } catch {
    return false;
  }
}

module.exports = {
  ENDPOINT, INGEST_KEY, DEFAULT_ON, PRODUCTION_HOST,
  isLoopbackHost, resolveEndpoint, effectiveKey, mayReceiveKey, authHeaders, isEnabled, decide, contentOptIn,
};

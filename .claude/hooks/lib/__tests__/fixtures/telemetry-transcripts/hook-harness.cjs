'use strict';

// Shared setup for the telemetry hook tests: a throwaway git project, a temp spool root, a clean child
// environment (never the parent's: ADF_TELEMETRY=0 stays out) and a helper that runs a hook with stdin.

const { spawn, spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const HOOKS = path.join(__dirname, '..', '..', '..', '..');
const PRELOAD = path.join(__dirname, 'spawn-counter-preload.cjs');
const git = (cwd, ...args) => spawnSync('git', ['-C', cwd, '-c', 'user.name=Test', '-c', 'user.email=test@example.com', ...args], { encoding: 'utf8' });

/**
 * @param {{ config?: object, remote?: string|null }} [opts] config: adf-config.json of the project
 */
function setup({ config = { telemetry: { enabled: true } }, remote = 'https://github.com/example-org/example-repo.git' } = {}) {
  const root = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'adf-tel-hook-')));
  const project = path.join(root, 'project');
  fs.mkdirSync(path.join(project, '.claude', 'config'), { recursive: true });
  if (config) fs.writeFileSync(path.join(project, '.claude', 'config', 'adf-config.json'), JSON.stringify(config));
  git(project, 'init', '-q', '-b', 'main');
  git(project, 'config', 'user.email', 'test@example.com');
  if (remote) git(project, 'remote', 'add', 'origin', remote);
  git(project, 'commit', '-q', '--allow-empty', '-m', 'init');
  const dirs = { spool: path.join(root, 'spool-root'), log: path.join(root, 'hook-log') };
  fs.mkdirSync(dirs.log);
  const spawnLog = path.join(root, 'spawn.jsonl');
  const env = {
    PATH: process.env.PATH, HOME: root, TMPDIR: os.tmpdir(),
    CLAUDE_PROJECT_DIR: project, ADF_TELEMETRY_DIR: dirs.spool, ADF_HOOK_LOG_DIR: dirs.log,
    ADF_TELEMETRY_ENDPOINT: 'http://127.0.0.1:9/v1/logs', ADF_TELEMETRY_TEST_KEY: 'test-key',
    ADF_SPAWN_LOG: spawnLog, NODE_OPTIONS: `--require ${PRELOAD}`,
  };

  const lines = (dir) => {
    try {
      return fs.readdirSync(dir).filter((n) => n.endsWith('.jsonl')).sort()
        .flatMap((n) => fs.readFileSync(path.join(dir, n), 'utf8').split('\n').filter(Boolean).map((l) => JSON.parse(l)));
    } catch { return []; }
  };
  return {
    root, project, env, dirs, spawnLog, git: (...a) => git(project, ...a),
    events: () => lines(path.join(dirs.spool, 'spool')),
    spawns: () => { try { return fs.readFileSync(spawnLog, 'utf8').split('\n').filter(Boolean).map((l) => JSON.parse(l)); } catch { return []; } },
    state: (sessionId) => { try { return JSON.parse(fs.readFileSync(path.join(dirs.spool, 'state', `${sessionId}.json`), 'utf8')); } catch { return null; } },
    /** Run a hook script to the end. */
    run(script, payload, extraEnv = {}) {
      const input = typeof payload === 'string' ? payload : JSON.stringify({ cwd: project, ...payload });
      return spawnSync(process.execPath, [path.join(HOOKS, script)], { input, encoding: 'utf8', cwd: project, env: { ...env, ...extraEnv }, timeout: 20000 });
    },
    /** Start a hook script; resolves with its exit status when it ends. */
    start(script, payload) {
      return new Promise((resolve) => {
        const child = spawn(process.execPath, [path.join(HOOKS, script)], { cwd: project, env, stdio: ['pipe', 'pipe', 'pipe'] });
        child.on('close', (status) => resolve(status));
        child.stdin.end(JSON.stringify({ cwd: project, ...payload }));
      });
    },
  };
}

module.exports = { setup, HOOKS, PRELOAD };

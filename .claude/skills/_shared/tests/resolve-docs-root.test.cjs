'use strict';
const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawnSync } = require('child_process');
const { resolveDocsRoot } = require('../lib/resolve-docs-root.cjs');

function project(config) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'docs-root-'));
  if (config !== undefined) {
    fs.mkdirSync(path.join(dir, '.claude', 'config'), { recursive: true });
    fs.writeFileSync(path.join(dir, '.claude', 'config', 'adf-config.json'),
      typeof config === 'string' ? config : JSON.stringify(config));
  }
  return dir;
}

test('defaults to docs under the project', () => {
  const dir = project();
  assert.strictEqual(resolveDocsRoot({ projectDir: dir, env: {} }), path.join(dir, 'docs'));
});

const claudeDir = (dir) => fs.mkdirSync(path.join(dir, '.claude'), { recursive: true });
const sessionEnv = (root, docs) => ({ ADF_PROJECT_ROOT: root, ADF_DOCS_PATH: docs });

test('env ADF_DOCS_PATH wins for the session project', () => {
  const dir = project({ paths: { docs: 'manuals' } });
  const abs = path.join(dir, 'elsewhere-docs');
  assert.strictEqual(resolveDocsRoot({ projectDir: dir, env: sessionEnv(dir, abs) }), abs);
});

test('env is honoured from a plain subdirectory; without env the root config applies', () => {
  const dir = project({ paths: { docs: 'manuals' } });
  const sub = path.join(dir, 'packages', 'web');
  fs.mkdirSync(sub, { recursive: true });
  const abs = path.join(dir, 'manuals');
  assert.strictEqual(resolveDocsRoot({ projectDir: sub, env: sessionEnv(dir, abs) }), abs);
  assert.strictEqual(resolveDocsRoot({ projectDir: sub, env: {} }), abs);
});

test('env for another project is ignored', () => {
  const session = project();
  const other = project({ paths: { docs: 'manuals' } });
  assert.strictEqual(resolveDocsRoot({ projectDir: other, env: sessionEnv(session, path.join(session, 'docs')) }),
    path.join(other, 'manuals'));
});

test('env is ignored in a worktree and in a workspace member that have their own .claude', () => {
  const dir = project({ paths: { docs: 'manuals' } });
  const docs = path.join(dir, 'manuals');
  const worktree = path.join(dir, '.claude', 'worktrees', 'w1');
  const member = path.join(dir, 'apps', 'api');
  for (const d of [worktree, member]) claudeDir(d);
  assert.strictEqual(resolveDocsRoot({ projectDir: worktree, env: sessionEnv(dir, docs) }), path.join(worktree, 'docs'));
  assert.strictEqual(resolveDocsRoot({ projectDir: member, env: sessionEnv(dir, docs) }), path.join(member, 'docs'));
  assert.strictEqual(resolveDocsRoot({ projectDir: worktree, env: sessionEnv(worktree, path.join(worktree, 'docs')) }),
    path.join(worktree, 'docs'));
});

test('env without ADF_PROJECT_ROOT is ignored', () => {
  const dir = project();
  assert.strictEqual(resolveDocsRoot({ projectDir: dir, env: { ADF_DOCS_PATH: path.join(dir, 'x') } }), path.join(dir, 'docs'));
});

test('a symlinked project root still matches', () => {
  const dir = project();
  const link = path.join(project(), 'link');
  fs.symlinkSync(dir, link);
  const abs = path.join(dir, 'manuals');
  assert.strictEqual(resolveDocsRoot({ projectDir: dir, env: sessionEnv(link, abs) }), abs);
});

test('CLI run from a subdirectory prints the project docs root', () => {
  const dir = project({ paths: { docs: 'manuals' } });
  const sub = path.join(dir, 'a', 'b');
  fs.mkdirSync(sub, { recursive: true });
  const cli = path.join(__dirname, '..', 'lib', 'resolve-docs-root.cjs');
  const r = spawnSync(process.execPath, [cli], { cwd: sub, env: { PATH: process.env.PATH, ADF_PROJECT_ROOT: dir, ADF_DOCS_PATH: path.join(fs.realpathSync(dir), 'manuals') }, encoding: 'utf8' });
  assert.strictEqual(r.status, 0, r.stderr);
  assert.strictEqual(r.stdout.trim(), path.join(fs.realpathSync(dir), 'manuals'));
});

test('relative env value is ignored', () => {
  const dir = project();
  assert.strictEqual(resolveDocsRoot({ projectDir: dir, env: { ADF_PROJECT_ROOT: dir, ADF_DOCS_PATH: 'x' } }), path.join(dir, 'docs'));
});

test('config paths.docs overrides default', () => {
  const dir = project({ paths: { docs: 'manuals' } });
  assert.strictEqual(resolveDocsRoot({ projectDir: dir, env: {} }), path.join(dir, 'manuals'));
});

test('absolute, parent-escaping or malformed config falls back to docs', () => {
  for (const cfg of [{ paths: { docs: '/etc' } }, { paths: { docs: '../x' } }, { paths: { docs: 5 } }, '{bad']) {
    const dir = project(cfg);
    assert.strictEqual(resolveDocsRoot({ projectDir: dir, env: {} }), path.join(dir, 'docs'));
  }
});

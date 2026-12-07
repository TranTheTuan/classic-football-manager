'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { walkBounded, readHead, hasDeploySignals, safeEnvPath } = require('../deploy-signals.cjs');

function project(t, files) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-deploy-signals-'));
  t.after(() => fs.rmSync(root, { recursive: true, force: true }));
  for (const [rel, content] of Object.entries(files)) {
    fs.mkdirSync(path.join(root, path.dirname(rel)), { recursive: true });
    fs.writeFileSync(path.join(root, rel), content);
  }
  return root;
}

describe('hasDeploySignals', () => {
  it('finds platform config and reports the file', (t) => {
    const found = hasDeploySignals(project(t, { 'wrangler.toml': 'name = "x"\n' }));
    assert.deepEqual(found, { found: true, files: ['wrangler.toml'] });
  });

  it('is false for a plain library', (t) => {
    assert.equal(hasDeploySignals(project(t, { 'package.json': '{}', 'src/index.js': '' })).found, false);
  });

  it('does not treat app.json alone (Expo) as a signal, but a Procfile with heroku.yml is', (t) => {
    assert.equal(hasDeploySignals(project(t, { 'app.json': '{"expo":{}}', Procfile: 'web: node x' })).found, false);
    assert.equal(hasDeploySignals(project(t, { 'heroku.yml': 'build: {}', Procfile: 'web: node x' })).found, true);
    assert.equal(hasDeploySignals(project(t, { 'app.json': '{"buildpacks":[]}', Procfile: 'web: x' })).found, true);
  });

  it('counts a workflow only when it has an environment key', (t) => {
    const lib = project(t, { '.github/workflows/publish.yml': 'jobs:\n  p:\n    runs-on: x\n' });
    assert.equal(hasDeploySignals(lib).found, false);
    const dep = project(t, { '.github/workflows/ci.yml': 'jobs:\n  p:\n    environment: production\n' });
    assert.deepEqual(hasDeploySignals(dep).files, ['.github/workflows/ci.yml']);
  });

  it('does not count a workflow whose only environment publishes a package', (t) => {
    for (const name of ['pypi', 'npm', 'testpypi', 'crates', 'rubygems', 'release']) {
      assert.equal(hasDeploySignals(project(t, { '.github/workflows/p.yml': `jobs:\n  p:\n    environment: ${name}\n` })).found, false, name);
    }
    assert.equal(hasDeploySignals(project(t, { '.github/workflows/p.yml': 'jobs:\n  p:\n    environment: pypi\n  d:\n    environment: production\n' })).found, true);
  });

  it('counts k8s and helm folders', (t) => {
    assert.equal(hasDeploySignals(project(t, { 'k8s/deploy.yaml': 'x' })).found, true);
  });
});

describe('walkBounded', () => {
  it('does not read directories deeper than maxDepth', (t) => {
    const root = project(t, { 'a/b/c/d/deep.txt': '', 'a/b/c/ok.txt': '', 'top.txt': '' });
    const { files } = walkBounded(root, { maxDepth: 3 });
    assert.deepEqual(files, ['top.txt', 'a/b/c/ok.txt']);
  });

  it('stops after maxEntries entries and says so', (t) => {
    const many = {};
    for (let i = 0; i < 50; i++) many[`f${String(i).padStart(2, '0')}.txt`] = '';
    const walk = walkBounded(project(t, many), { maxEntries: 10 });
    assert.equal(walk.entries, 10);
    assert.equal(walk.files.length, 10);
    assert.equal(walk.truncated, true);
  });

  it('skips junk folders', (t) => {
    const root = project(t, { 'node_modules/x/wrangler.toml': '', '.claude/a.md': '', 'plans/b.md': '', 'src/c.js': '' });
    assert.deepEqual(walkBounded(root).files, ['src/c.js']);
  });

  it('skips a FIFO and a symlink to a folder outside the root', (t) => {
    const root = project(t, { 'real.txt': '' });
    const outside = project(t, { 'wrangler.toml': 'x' });
    fs.symlinkSync(outside, path.join(root, 'link'));
    fs.symlinkSync(path.join(outside, 'wrangler.toml'), path.join(root, 'fly.toml'));
    const fifo = spawnSync('mkfifo', [path.join(root, 'pipe')]);
    const { files, dirs } = walkBounded(root);
    assert.deepEqual(files, ['real.txt']);
    assert.deepEqual(dirs, []);
    assert.equal(hasDeploySignals(root).found, false);
    if (fifo.status === 0) assert.equal(readHead(path.join(root, 'pipe')), null);
  });
});

describe('readHead', () => {
  it('returns only the head of a file larger than the limit', (t) => {
    const root = project(t, { 'big.txt': 'a'.repeat(12 * 1024) });
    assert.equal(readHead(path.join(root, 'big.txt'), 4096).length, 4096);
  });

  it('returns null for a missing file and for a directory', (t) => {
    const root = project(t, { 'd/x': '' });
    assert.equal(readHead(path.join(root, 'nope')), null);
    assert.equal(readHead(path.join(root, 'd')), null);
  });
});

describe('safeEnvPath', () => {
  const docs = path.join(os.tmpdir(), 'adf-docs-root');

  it('returns the path inside deployment/ and lowercases the name', () => {
    assert.equal(safeEnvPath(docs, 'Production'), path.join(docs, 'conventions', 'deployment', 'production.md'));
    assert.equal(safeEnvPath(docs, 'web-preview'), path.join(docs, 'conventions', 'deployment', 'web-preview.md'));
  });

  it('rejects traversal, separators, backticks and non-strings', () => {
    for (const bad of ['../x', 'a/b', 'a\\b', '`x`', '..', '.hidden', '', 'a b', 'x'.repeat(64), null, 5]) {
      assert.equal(safeEnvPath(docs, bad), null, String(bad));
    }
  });
});

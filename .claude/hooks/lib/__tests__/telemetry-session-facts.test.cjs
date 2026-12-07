'use strict';

const { describe, it, before, after } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { countCommits } = require('../telemetry/session-facts.cjs');

describe('session-facts countCommits', () => {
  let dir;
  let base;
  const git = (args, email) => execFileSync('git', email ? ['-c', 'user.name=t', '-c', `user.email=${email}`, ...args] : args, { cwd: dir, encoding: 'utf8' }).trim();

  before(() => {
    dir = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-commits-'));
    git(['init', '-q']);
    git(['commit', '-q', '--allow-empty', '-m', 'base'], 'base@x.com');
    base = git(['rev-parse', 'HEAD']);
    git(['commit', '-q', '--allow-empty', '-m', 'one'], 'dev+adf@corp.com');
    git(['commit', '-q', '--allow-empty', '-m', 'two'], 'axb@x.com');
    git(['commit', '-q', '--allow-empty', '-m', 'three'], 'ab@x.com');
  });

  after(() => fs.rmSync(dir, { recursive: true, force: true }));

  it('counts commits by the exact email', () => {
    assert.strictEqual(countCommits(dir, base, 'dev+adf@corp.com'), 1);
    assert.strictEqual(countCommits(dir, base, 'axb@x.com'), 1);
  });

  it('matches the email literally and whole, never as a pattern or a substring', () => {
    assert.strictEqual(countCommits(dir, base, 'a.b@x.com'), 0);
    assert.strictEqual(countCommits(dir, base, 'b@x.com'), 0);
  });

  it('returns null without a start head or email', () => {
    assert.strictEqual(countCommits(dir, null, 'ab@x.com'), null);
    assert.strictEqual(countCommits(dir, base, null), null);
  });
});

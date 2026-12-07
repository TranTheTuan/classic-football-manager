'use strict';

// The git hook templates decide whether a commit or push goes through. pre-commit passes on the exit
// codes check-secrets.sh documents as "no finding" (0 pass, 3 scan tool missing, 4 skipped) and blocks
// on everything else, so a script that cannot be read or has a syntax error no longer waves a commit
// through. When the script a template calls is missing in an ADF project, the template says so once.

const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const TEMPLATES = path.resolve(__dirname, '..', 'templates');
const canRun = process.platform !== 'win32' && spawnSync('bash', ['--version'], { stdio: 'ignore' }).status === 0
  && spawnSync('git', ['--version'], { stdio: 'ignore' }).status === 0;
const skip = !canRun && 'bash/git not available';

/** A real git repo in a temp dir; the machine's global and system git config (and hooks) stay out. */
function repo(t, { adf = false } = {}) {
  const dir = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'qg-hook-templates-')));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const env = { ...process.env, GIT_CONFIG_GLOBAL: path.join(dir, '.empty-gitconfig'), GIT_CONFIG_NOSYSTEM: '1' };
  fs.writeFileSync(env.GIT_CONFIG_GLOBAL, '');
  assert.equal(spawnSync('git', ['init', '-q'], { cwd: dir, env }).status, 0);
  if (adf) {
    fs.mkdirSync(path.join(dir, '.claude'));
    fs.writeFileSync(path.join(dir, '.claude', '.adf-manifest'), '{}\n');
  }
  return { dir, env };
}

/** Writes a script at the path the template computes: <repo>/.claude/skills/adf-quality-gates/<rel>. */
function stub(dir, rel, body) {
  const file = path.join(dir, '.claude', 'skills', 'adf-quality-gates', rel);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, body);
  return file;
}

const runTemplate = ({ dir, env }, name) => spawnSync('bash', [path.join(TEMPLATES, name)], { cwd: dir, env, encoding: 'utf8', timeout: 30000 });

test('pre-commit passes on exit 0, 3 and 4 of the secrets check', { skip }, (t) => {
  for (const code of [0, 3, 4]) {
    const r = repo(t);
    stub(r.dir, 'checks/check-secrets.sh', `exit ${code}\n`);
    const out = runTemplate(r, 'pre-commit-hook.sh');
    assert.equal(out.status, 0, `exit ${code}: ${out.stdout}${out.stderr}`);
  }
});

test('pre-commit blocks with the secret message on exit 1', { skip }, (t) => {
  const r = repo(t);
  stub(r.dir, 'checks/check-secrets.sh', 'exit 1\n');
  const out = runTemplate(r, 'pre-commit-hook.sh');
  assert.equal(out.status, 1);
  assert.match(out.stdout, /Secret detected/);
});

test('pre-commit blocks when the secrets check could not run', { skip }, (t) => {
  const broken = repo(t);
  stub(broken.dir, 'checks/check-secrets.sh', 'if then fi (\n');
  const out = runTemplate(broken, 'pre-commit-hook.sh');
  assert.equal(out.status, 1, 'a script with a syntax error blocks');
  assert.match(out.stdout, /could not run \(exit 2\)/);

  const crash = repo(t);
  stub(crash.dir, 'checks/check-secrets.sh', 'exit 77\n');
  assert.match(runTemplate(crash, 'pre-commit-hook.sh').stdout, /could not run \(exit 77\)/);
});

test('pre-commit blocks when the secrets check cannot be read', { skip: skip || (process.getuid && process.getuid() === 0 && 'root reads any file') }, (t) => {
  const r = repo(t);
  const file = stub(r.dir, 'checks/check-secrets.sh', 'exit 0\n');
  fs.chmodSync(file, 0o000);
  const out = runTemplate(r, 'pre-commit-hook.sh');
  assert.equal(out.status, 1);
  assert.match(out.stdout, /could not run \(exit 126\)/);
});

test('both templates pass and print one line when their script is missing in an ADF project', { skip }, (t) => {
  for (const name of ['pre-commit-hook.sh', 'pre-push-hook.sh']) {
    const r = repo(t, { adf: true });
    const out = runTemplate(r, name);
    assert.equal(out.status, 0, name);
    assert.equal(out.stdout, '', name);
    assert.equal(out.stderr.trim().split('\n').length, 1, `${name}: ${out.stderr}`);
    assert.match(out.stderr, /ADF quality gates: .* is missing/);
  }
});

test('both templates stay silent when their script is missing outside an ADF project', { skip }, (t) => {
  for (const name of ['pre-commit-hook.sh', 'pre-push-hook.sh']) {
    const out = runTemplate(repo(t), name);
    assert.equal(out.status, 0, name);
    assert.equal(out.stdout + out.stderr, '', name);
  }
});

test('pre-push runs the three checks when run-all.sh exists', { skip }, (t) => {
  const r = repo(t, { adf: true });
  stub(r.dir, 'run-all.sh', 'echo "ran $*"\n');
  const out = runTemplate(r, 'pre-push-hook.sh');
  assert.equal(out.status, 0);
  assert.deepEqual(out.stdout.trim().split('\n'), ['ran --check secrets', 'ran --check sast', 'ran --check deps']);
  assert.equal(out.stderr, '');
});

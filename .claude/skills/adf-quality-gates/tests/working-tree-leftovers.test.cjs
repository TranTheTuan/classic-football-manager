'use strict';

// Gate runs and setup leave nothing in the project's working tree that the user did not ask for:
// reports under .quality-gates/reports/ ignore themselves, and setup seeds the gitleaks config inside
// .quality-gates/ instead of a root .gitleaks.toml (which the secrets gate would read first).

const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const SKILL = path.resolve(__dirname, '..');
const canRun = process.platform !== 'win32' && spawnSync('bash', ['--version'], { stdio: 'ignore' }).status === 0
  && spawnSync('git', ['--version'], { stdio: 'ignore' }).status === 0;

function repo(t) {
  const dir = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'qg-leftovers-')));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  spawnSync('git', ['init', '-q'], { cwd: dir });
  fs.writeFileSync(path.join(dir, 'app.js'), 'console.log(1);\n');
  return dir;
}

const run = (dir, script, args = []) => spawnSync('bash', [path.join(SKILL, script), ...args], {
  cwd: dir, encoding: 'utf8', timeout: 60000,
  env: { ...process.env, ADF_REPORTS_PATH: '', QUALITY_GATES_RUN_DIR: '', QUALITY_GATES_RUN_ID: '' },
});

const untracked = (dir) => spawnSync('git', ['status', '--porcelain', '--untracked-files=all'], { cwd: dir, encoding: 'utf8' })
  .stdout.split('\n').filter(Boolean).map((l) => l.slice(3));

test('a gate run writes its report without leaving untracked files', { skip: !canRun && 'bash/git not available' }, (t) => {
  const dir = repo(t);
  const r = run(dir, 'checks/check-file-size.sh');
  assert.notEqual(r.status, null, 'the gate finished');
  assert.ok(fs.readdirSync(path.join(dir, '.quality-gates/reports/raw')).length > 0, 'the report was written');
  assert.deepEqual(untracked(dir), ['app.js']);
});

test('setup seeds the gitleaks config inside .quality-gates/, never at the root', { skip: !canRun && 'bash/git not available' }, (t) => {
  const dir = repo(t);
  const r = run(dir, 'setup/setup-all.sh', ['--non-interactive', '--json', '--stacks=node', '--gates=secrets,file-size']);
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.equal(fs.existsSync(path.join(dir, '.gitleaks.toml')), false);
  assert.ok(fs.existsSync(path.join(dir, '.quality-gates/gitleaks.toml')));
});

test('a project root .gitleaks.toml stays the only gitleaks config', { skip: !canRun && 'bash/git not available' }, (t) => {
  const dir = repo(t);
  fs.writeFileSync(path.join(dir, '.gitleaks.toml'), '# the project\'s own rules\n');
  const r = run(dir, 'setup/setup-all.sh', ['--non-interactive', '--json', '--stacks=node', '--gates=secrets,file-size']);
  assert.equal(r.status, 0, r.stdout + r.stderr);
  assert.equal(fs.readFileSync(path.join(dir, '.gitleaks.toml'), 'utf8'), '# the project\'s own rules\n');
  assert.equal(fs.existsSync(path.join(dir, '.quality-gates/gitleaks.toml')), false);
});

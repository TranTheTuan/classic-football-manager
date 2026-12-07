'use strict';

// member-worktrees.cjs: create / remove act on every member a plan's scope names; worktrees live
// under <workspace>/worktrees/ and branch inside the member.

const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { memberGitWorkspace, setManifestMember, localOrigin } = require('../../../../hooks/__tests__/fixtures/member-git-fixtures.cjs');
const { writePlan } = require('../../../../hooks/lib/__tests__/scope-test-fixtures.cjs');
const { git } = require('./workspace-test-helpers.cjs');

const SCRIPT = path.join(__dirname, '..', 'member-worktrees.cjs');

function worktree(cwd, ...args) {
  const r = spawnSync(process.execPath, [SCRIPT, ...args, '--json'], { cwd, encoding: 'utf8', input: '' });
  let json = null;
  try { json = JSON.parse(r.stdout); } catch { /* not JSON */ }
  return { code: r.status, json, stderr: r.stderr };
}

/** Point the member's proto submodule at the local tcx-proto clone, so checkout works offline. */
function localProtoUrl(ws, name) {
  const dir = ws.members[name];
  fs.writeFileSync(path.join(dir, '.gitmodules'), `[submodule "src/protos"]\n\tpath = src/protos\n\turl = file://${ws.members['tcx-proto']}\n`);
  git(dir, 'add', '.gitmodules');
  git(dir, 'commit', '--quiet', '-m', 'chore: local proto url');
}

const branches = (dir) => git(dir, 'branch', '--format=%(refname:short)').split('\n');

// Submodule clones from a local path are refused by default since git 2.38.1
const saved = {};
before(() => {
  for (const [k, v] of Object.entries({ GIT_CONFIG_COUNT: '1', GIT_CONFIG_KEY_0: 'protocol.file.allow', GIT_CONFIG_VALUE_0: 'always' })) { saved[k] = process.env[k]; process.env[k] = v; }
});
after(() => {
  for (const [k, v] of Object.entries(saved)) { if (v === undefined) delete process.env[k]; else process.env[k] = v; }
});

describe('member worktree branching', () => {
  function onlyOrder(t) {
    const ws = memberGitWorkspace(t);
    localProtoUrl(ws, 'order');
    const plan = path.relative(ws.root, writePlan(ws.root, '261028-1138-order', ['scope: [services/order]']));
    return { ws, plan };
  }

  it('branches inside the member, places the worktree under <workspace>/worktrees and leaves the rest alone', (t) => {
    const { ws, plan } = onlyOrder(t);
    const r = worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    assert.equal(r.code, 0, JSON.stringify(r.json));
    const expected = path.join(ws.root, 'worktrees', 'order-login-fix');
    assert.deepEqual(r.json.results.map((x) => [x.member, x.status, x.branch, x.worktreePath]), [['order', 'created', 'feat/login-fix', expected]]);
    assert.ok(fs.existsSync(path.join(expected, 'package.json')));
    assert.ok(branches(ws.members.order).includes('feat/login-fix'));
    assert.ok(!branches(ws.root).includes('feat/login-fix'), 'the workspace repo gets no branch');
    assert.ok(!branches(ws.members.gateway).includes('feat/login-fix'), 'other members are untouched');
  });

  it("bases the branch on the member's open release when its manifest flow is release-train", (t) => {
    const { ws, plan } = onlyOrder(t);
    const order = ws.members.order;
    setManifestMember(ws.root, 'order', { git: { flow: 'release-train', enforcement: 'ask', mainBranch: 'main' } });
    localOrigin(t, order);
    git(order, 'push', '--quiet', 'origin', 'HEAD:refs/heads/release/1.2.0');
    git(order, 'fetch', '--quiet', 'origin');
    const r = worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    assert.equal(r.code, 0, JSON.stringify(r.json));
    assert.equal(r.json.results[0].baseBranch, 'origin/release/1.2.0');
    assert.equal(r.json.results[0].baseBranchSource, 'git-workflow');
  });

  it('resolves a worktree it made back to the member rules', (t) => {
    const { ws, plan } = onlyOrder(t);
    setManifestMember(ws.root, 'order', { git: { flow: 'trunk', enforcement: 'deny', mainBranch: 'main' } });
    const wt = worktree(ws.root, 'create', 'login-fix', '--plan', plan).json.results[0].worktreePath;
    const { getGitConfig } = require('../../../../hooks/lib/git-flow-config.cjs');
    const c = getGitConfig(wt);
    assert.deepEqual([c.flow, c.enforcement, c.root], ['trunk', 'deny', wt]);
  });

  it('--prefix and --no-prefix set the branch name', (t) => {
    const { ws, plan } = onlyOrder(t);
    assert.equal(worktree(ws.root, 'create', 'login-fix', '--plan', plan, '--prefix', 'fix', '--dry-run').json.results[0].branch, 'fix/login-fix');
    assert.equal(worktree(ws.root, 'create', 'Kai/Login', '--plan', plan, '--no-prefix', '--dry-run').json.results[0].branch, 'Kai/Login');
  });
});

describe('member worktrees create and remove', () => {
  /** Workspace whose order and gateway carry a submodule that can be cloned offline, and a plan scoped to both. */
  function scoped(t) {
    const ws = memberGitWorkspace(t);
    for (const name of ['order', 'gateway']) localProtoUrl(ws, name);
    const plan = writePlan(ws.root, '261028-1138-login-fix', ['scope: [services/order, services/gateway]']);
    return { ws, plan: path.relative(ws.root, plan) };
  }

  it('creates one worktree per member in scope with the same branch and submodules checked out', (t) => {
    const { ws, plan } = scoped(t);
    const r = worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    assert.equal(r.code, 0, JSON.stringify(r.json));
    assert.deepEqual(r.json.results.map((x) => [x.member, x.status, x.branch]), [['gateway', 'created', 'feat/login-fix'], ['order', 'created', 'feat/login-fix']]);
    for (const name of ['order', 'gateway']) {
      const wt = path.join(ws.root, 'worktrees', `${name}-login-fix`);
      assert.ok(fs.existsSync(path.join(wt, 'src', 'protos', 'order', 'order.proto')), `${name}: submodule checked out`);
      assert.ok(branches(ws.members[name]).includes('feat/login-fix'));
    }
    assert.ok(!branches(ws.members.core).includes('feat/login-fix'), 'members outside the scope are untouched');
  });

  it('is idempotent: a second run reports existing', (t) => {
    const { ws, plan } = scoped(t);
    worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    const again = worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    assert.equal(again.code, 0, JSON.stringify(again.json));
    assert.deepEqual(again.json.results.map((x) => x.status), ['existing', 'existing']);
  });

  it('reports a member that is not cloned as failed and still creates the other', (t) => {
    const { ws, plan } = scoped(t);
    fs.rmSync(path.join(ws.members.gateway, '.git'), { recursive: true });
    const r = worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    assert.equal(r.code, 1);
    const byMember = Object.fromEntries(r.json.results.map((x) => [x.member, x]));
    assert.equal(byMember.gateway.status, 'failed');
    assert.match(byMember.gateway.error, /not cloned/);
    assert.equal(byMember.order.status, 'created');
    assert.ok(fs.existsSync(byMember.order.worktreePath));
  });

  it('create --dry-run creates nothing', (t) => {
    const { ws, plan } = scoped(t);
    const r = worktree(ws.root, 'create', 'login-fix', '--plan', plan, '--dry-run');
    assert.equal(r.code, 0, JSON.stringify(r.json));
    assert.equal(r.json.dryRun, true);
    assert.deepEqual(r.json.results.map((x) => x.status), ['created', 'created']);
    assert.ok(!fs.existsSync(path.join(ws.root, 'worktrees', 'order-login-fix')));
  });

  it('remove --dry-run lists both, remove removes both and keeps the branches', (t) => {
    const { ws, plan } = scoped(t);
    worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    const dry = worktree(ws.root, 'remove', 'login-fix', '--plan', plan, '--dry-run');
    assert.equal(dry.code, 0, JSON.stringify(dry.json));
    assert.deepEqual(dry.json.results.map((x) => [x.member, x.status]), [['gateway', 'removed'], ['order', 'removed']]);
    assert.ok(fs.existsSync(path.join(ws.root, 'worktrees', 'order-login-fix')), 'dry run removes nothing');
    const real = worktree(ws.root, 'remove', 'login-fix', '--plan', plan);
    assert.equal(real.code, 0, JSON.stringify(real.json));
    for (const name of ['order', 'gateway']) {
      assert.ok(!fs.existsSync(path.join(ws.root, 'worktrees', `${name}-login-fix`)));
      assert.ok(branches(ws.members[name]).includes('feat/login-fix'), 'branch kept');
    }
    const missing = worktree(ws.root, 'remove', 'login-fix', '--plan', plan);
    assert.equal(missing.code, 1);
    assert.deepEqual(missing.json.results.map((x) => x.status), ['failed', 'failed']);
  });

  it('refuses outside a workspace, without --plan, and for a plan that names no member', (t) => {
    const { ws } = scoped(t);
    assert.equal(worktree(ws.members.order, 'create', 'x', '--plan', 'plans/p').json.error.code, 'NOT_A_WORKSPACE');
    assert.equal(worktree(ws.root, 'create', 'x').json.error.code, 'MISSING_ARGS');
    writePlan(ws.root, 'empty', ['scope: [docs]']);
    assert.match(worktree(ws.root, 'create', 'x', '--plan', 'plans/empty').json.error.message, /names no workspace member/);
    assert.match(worktree(ws.root, 'create', 'x', '--plan', '../outside').json.error.message, /--plan must be a folder/);
  });

  it('remove refuses a modified submodule even when .gitmodules says ignore = dirty', (t) => {
    const { ws, plan } = scoped(t);
    const order = ws.members.order;
    fs.appendFileSync(path.join(order, '.gitmodules'), '\tignore = dirty\n');
    git(order, 'add', '.gitmodules');
    git(order, 'commit', '--quiet', '-m', 'chore: hide submodule changes');
    const made = worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    assert.equal(made.code, 0, JSON.stringify(made.json));
    const wt = path.join(ws.root, 'worktrees', 'order-login-fix');
    fs.appendFileSync(path.join(wt, 'src', 'protos', 'order', 'order.proto'), '// local edit\n');
    assert.equal(git(wt, 'status', '--porcelain'), '', 'git status alone does not show the edit');
    const r = worktree(ws.root, 'remove', 'login-fix', '--plan', plan);
    assert.equal(r.code, 1);
    const byMember = Object.fromEntries(r.json.results.map((x) => [x.member, x]));
    assert.equal(byMember.order.status, 'failed');
    assert.match(byMember.order.error, /uncommitted or untracked changes/);
    assert.equal(byMember.gateway.status, 'removed');
    assert.ok(fs.existsSync(path.join(wt, 'src', 'protos', 'order', 'order.proto')), 'the edit is still there');
  });

  it('reports existing only for a worktree on the same branch', (t) => {
    const { ws, plan } = scoped(t);
    worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    git(path.join(ws.root, 'worktrees', 'order-login-fix'), 'switch', '--quiet', '-c', 'feat/other');
    fs.mkdirSync(path.join(ws.root, 'worktrees', 'gateway-login-fix'), { recursive: true, force: true });
    fs.rmSync(path.join(ws.root, 'worktrees', 'gateway-login-fix'), { recursive: true });
    git(ws.members.gateway, 'worktree', 'prune');
    fs.mkdirSync(path.join(ws.root, 'worktrees', 'gateway-login-fix'));
    const r = worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    assert.equal(r.code, 1);
    const byMember = Object.fromEntries(r.json.results.map((x) => [x.member, x]));
    assert.match(byMember.order.error, /is a worktree on feat\/other, not feat\/login-fix/);
    assert.match(byMember.gateway.error, /exists but is not a worktree of gateway/);
  });

  it('stops on an invalid manifest', (t) => {
    const { ws, plan } = scoped(t);
    fs.writeFileSync(path.join(ws.root, 'adf-workspace.json'), '{ "version": 1 }');
    const r = worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    assert.equal(r.code, 1);
    assert.match(r.json.error.message, /run workspace\.cjs check/);
    assert.ok(!fs.existsSync(path.join(ws.root, 'worktrees', 'order-login-fix')));
  });
});

describe('member worktrees safety', () => {
  /** Workspace with a plan scoped to order (and gateway when `both`), submodules cloned offline. */
  function fixture(t, both = false) {
    const ws = memberGitWorkspace(t);
    const names = both ? ['order', 'gateway'] : ['order'];
    for (const name of names) localProtoUrl(ws, name);
    const plan = path.relative(ws.root, writePlan(ws.root, '261121-0900-safety', [`scope: [${names.map((n) => `services/${n}`).join(', ')}]`]));
    return { ws, plan };
  }
  const wtOf = (ws, name, slug = 'login-fix') => path.join(ws.root, 'worktrees', `${name}-${slug}`);

  it('remove refuses untracked files without --force and keeps them', (t) => {
    const { ws, plan } = fixture(t);
    worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    fs.writeFileSync(path.join(wtOf(ws, 'order'), 'notes.txt'), 'keep me\n');
    const r = worktree(ws.root, 'remove', 'login-fix', '--plan', plan);
    assert.equal(r.code, 1);
    assert.equal(r.json.results[0].code, 'WORKTREE_DIRTY');
    assert.ok(fs.existsSync(path.join(wtOf(ws, 'order'), 'notes.txt')), 'untracked file must survive');
  });

  it('remove --force discards a dirty worktree and keeps the branch', (t) => {
    const { ws, plan } = fixture(t);
    worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    fs.writeFileSync(path.join(wtOf(ws, 'order'), 'notes.txt'), 'x\n');
    const r = worktree(ws.root, 'remove', 'login-fix', '--plan', plan, '--force');
    assert.equal(r.code, 0, JSON.stringify(r.json));
    assert.ok(!fs.existsSync(wtOf(ws, 'order')));
    assert.ok(branches(ws.members.order).includes('feat/login-fix'));
  });

  it('--no-prefix refuses a name with ..', (t) => {
    const { ws, plan } = fixture(t);
    const r = worktree(ws.root, 'create', 'kai/../../../etc/passwd', '--plan', plan, '--no-prefix', '--dry-run');
    assert.equal(r.code, 1);
    assert.equal(r.json.error.code, 'INVALID_FEATURE_NAME');
  });

  it('an env template never overwrites a tracked .env', (t) => {
    const { ws, plan } = fixture(t);
    const order = ws.members.order;
    fs.writeFileSync(path.join(order, '.env'), 'API_KEY=committed\n');
    fs.writeFileSync(path.join(order, '.env.example'), 'API_KEY=\n');
    git(order, 'add', '-f', '.env', '.env.example');
    git(order, 'commit', '--quiet', '-m', 'chore: track env');
    const r = worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    assert.equal(r.code, 0, JSON.stringify(r.json));
    assert.equal(fs.readFileSync(path.join(wtOf(ws, 'order'), '.env'), 'utf8'), 'API_KEY=committed\n');
    assert.equal(git(wtOf(ws, 'order'), 'status', '--porcelain'), '', 'worktree stays clean');
  });

  it('$(...) in a branch name never runs', (t) => {
    const { ws, plan } = fixture(t);
    const marker = path.join(ws.root, 'PWNED');
    const evil = 'x$(touch${IFS}' + marker + ')';
    for (const kind of ['create', 'remove']) worktree(ws.root, kind, evil, '--plan', plan, '--no-prefix');
    assert.ok(!fs.existsSync(marker), 'injected command must not run');
  });

  it('falls back to a hash for a name with no ASCII letters', (t) => {
    const { ws, plan } = fixture(t);
    const r = worktree(ws.root, 'create', '测试功能', '--plan', plan, '--dry-run');
    assert.equal(r.code, 0, JSON.stringify(r.json));
    assert.match(r.json.results[0].branch, /^feat\/feature-[0-9a-f]{8}$/);
  });

  it('warns that uncommitted changes in the member checkout do not come along', (t) => {
    const { ws, plan } = fixture(t);
    fs.writeFileSync(path.join(ws.members.order, 'notes.txt'), 'wip\n');
    const r = worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    assert.equal(r.code, 0, JSON.stringify(r.json));
    assert.match((r.json.results[0].warnings || []).join('\n'), /Uncommitted changes in the member checkout \(0 modified, 0 staged, 1 untracked\)/);
    assert.ok(!fs.existsSync(path.join(wtOf(ws, 'order'), 'notes.txt')));
  });

  it('reports MKDIR_FAILED per member when the worktrees directory cannot be made, without crashing', (t) => {
    const { ws, plan } = fixture(t, true);
    fs.writeFileSync(path.join(ws.root, 'worktrees'), 'not a dir\n');
    const r = worktree(ws.root, 'create', 'login-fix', '--plan', plan);
    assert.equal(r.code, 1);
    assert.ok(r.json, `JSON output expected: ${r.stderr}`);
    assert.deepEqual(r.json.results.map((x) => [x.member, x.status, x.code]), [['gateway', 'failed', 'MKDIR_FAILED'], ['order', 'failed', 'MKDIR_FAILED']]);
  });

  it('a member whose step throws fails alone; the others still run', (t) => {
    const { ws, plan } = fixture(t, true);
    const { runScope } = require('../member-worktrees.cjs');
    const { createMemberWorktree } = require('../lib/member-worktree-git.cjs');
    const ops = {
      create: (dir, o) => { if (dir === ws.members.gateway) throw new Error('boom'); return createMemberWorktree(dir, o); },
      remove: () => ({ ok: true }),
    };
    const r = runScope('create', { root: ws.root, plan, branch: 'feat/login-fix', prefix: 'feat', worktreeName: 'login-fix', ops });
    const byMember = Object.fromEntries(r.results.map((x) => [x.member, x]));
    assert.equal(r.ok, false);
    assert.deepEqual([byMember.gateway.status, byMember.gateway.code, byMember.gateway.error], ['failed', 'MEMBER_FAILED', 'boom']);
    assert.equal(byMember.order.status, 'created');
    assert.ok(fs.existsSync(wtOf(ws, 'order')));
  });

  it('rejects an unknown flag', (t) => {
    const { ws, plan } = fixture(t);
    const r = worktree(ws.root, 'create', 'login-fix', '--plan', plan, '--bogus');
    assert.equal(r.code, 1);
    assert.equal(r.json.error.code, 'UNKNOWN_FLAG');
    assert.ok(!fs.existsSync(wtOf(ws, 'order')));
  });
});

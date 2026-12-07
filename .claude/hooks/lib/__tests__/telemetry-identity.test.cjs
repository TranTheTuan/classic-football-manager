'use strict';

const { describe, it, mock } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const cp = require('node:child_process');
const id = require('../telemetry/telemetry-identity.cjs');

const tmp = () => fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'adf-tel-id-')));
const TOKEN = 'ghp_' + 'a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8'; // adf-allow-secret

function repo(remotes) {
  const dir = tmp();
  fs.mkdirSync(path.join(dir, '.git'));
  const text = remotes.map(([name, url]) => `[core]\n\tbare = false\n[remote "${name}"]\n\turl = ${url}\n\tfetch = +refs/heads/*:refs/remotes/${name}/*\n`).join('');
  fs.writeFileSync(path.join(dir, '.git', 'config'), text);
  return dir;
}

describe('telemetry-identity projectId', () => {
  const cases = [
    ['https with user:token', `https://user:${TOKEN}@GitHub.com/Acme/Repo.git`, 'https://github.com/acme/repo'],
    ['ssh with port', 'ssh://git@host.example:22/x/y.git', 'https://host.example/x/y'],
    ['scp form', 'git@host.example:x/y.git', 'https://host.example/x/y'],
  ];
  for (const [label, url, want] of cases) {
    it(`canonicalises ${label}`, () => {
      const dir = repo([['origin', url]]);
      assert.deepStrictEqual(id.projectId(dir, null), { id: want, remote: 'origin' });
    });
  }

  it('never carries the token of a remote url (raw url would leak it)', () => {
    const dir = repo([['origin', `https://x-access-token:${TOKEN}@github.com/acme/repo.git`]]);
    const out = JSON.stringify(id.projectId(dir, null));
    assert.ok(!out.includes(TOKEN), out);
    assert.ok(!out.includes('x-access-token'), out);
    assert.match(out, /github\.com\/acme\/repo/);
  });

  it('falls back to the first remote when there is no origin', () => {
    const dir = repo([['upstream', 'https://github.com/acme/up.git'], ['fork', 'https://github.com/me/fork.git']]);
    assert.deepStrictEqual(id.projectId(dir, null), { id: 'https://github.com/acme/up', remote: 'upstream' });
  });

  it('prefers origin over earlier remotes', () => {
    const dir = repo([['upstream', 'https://github.com/acme/up.git'], ['origin', 'https://github.com/acme/main.git']]);
    assert.strictEqual(id.projectId(dir, null).id, 'https://github.com/acme/main');
  });

  it('follows a worktree .git file and commondir', () => {
    const main = repo([['origin', 'https://github.com/acme/wt.git']]);
    const gitdir = path.join(main, '.git', 'worktrees', 'w1');
    fs.mkdirSync(gitdir, { recursive: true });
    fs.writeFileSync(path.join(gitdir, 'commondir'), '../..\n');
    const wt = tmp();
    fs.writeFileSync(path.join(wt, '.git'), `gitdir: ${gitdir}\n`);
    fs.mkdirSync(path.join(wt, 'sub'));
    assert.deepStrictEqual(id.projectId(path.join(wt, 'sub'), null), { id: 'https://github.com/acme/wt', remote: 'origin' });
  });

  it('no remote: uses the cached local id, else null', () => {
    const dir = repo([]);
    assert.deepStrictEqual(id.projectId(dir, { local_project_id: 'local:0123456789abcdef' }), { id: 'local:0123456789abcdef', remote: null });
    assert.deepStrictEqual(id.projectId(dir, null), { id: null, remote: null });
  });

  it('not a repo: null', () => assert.deepStrictEqual(id.projectId(tmp(), null), { id: null, remote: null }));

  it('local project id is the hash of the root commit', () => {
    const got = id.localProjectId('/x', () => 'abc123\n');
    assert.match(got, /^local:[0-9a-f]{16}$/);
    assert.strictEqual(id.localProjectId('/x', () => { throw new Error('no git'); }), null);
  });

  it('projectId starts no child process', () => {
    const dir = repo([['origin', 'https://github.com/acme/repo.git']]);
    const counters = ['spawn', 'spawnSync', 'execFile', 'execFileSync', 'exec', 'execSync'].map((m) => mock.method(cp, m, () => { throw new Error('spawned'); }));
    try { id.projectId(dir, null); } finally { counters.forEach((c) => c.mock.restore()); }
    assert.deepStrictEqual(counters.map((c) => c.mock.callCount()), [0, 0, 0, 0, 0, 0]);
  });
});

describe('telemetry-identity misc', () => {
  it('actor tolerates git failure', () => {
    const a = id.actor('/x', () => { throw new Error('x'); });
    assert.strictEqual(a.email, null);
    assert.strictEqual(typeof a.host, 'string');
  });

  it('providerKind reads names and the host only', () => {
    assert.deepStrictEqual(id.providerKind({}), { kind: 'anthropic', api_key_present: false });
    assert.strictEqual(id.providerKind({ CLAUDE_CODE_USE_BEDROCK: '1' }).kind, 'bedrock');
    assert.strictEqual(id.providerKind({ CLAUDE_CODE_USE_VERTEX: '1' }).kind, 'vertex');
    const gw = id.providerKind({ ANTHROPIC_BASE_URL: 'https://gw.example:8443/p?k=secret', ANTHROPIC_API_KEY: 'sk-ant-xyz' });
    assert.deepStrictEqual(gw, { kind: 'gateway', api_key_present: true, base_url_host: 'gw.example' });
    assert.ok(!JSON.stringify(gw).includes('sk-ant'));
  });

  it('keyFingerprint is 8 hex, null when empty; adfVersion is a string', () => {
    assert.match(id.keyFingerprint('abc'), /^[0-9a-f]{8}$/);
    assert.strictEqual(id.keyFingerprint(''), null);
    assert.match(id.adfVersion(), /^\d+\.\d+\.\d+/);
  });
});

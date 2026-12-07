'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const cfg = require('../telemetry/telemetry-config.cjs');
const { buildRequest } = require('../telemetry/telemetry-otlp.cjs');

const tmp = () => fs.mkdtempSync(path.join(os.tmpdir(), 'adf-tel-cfg-'));
const LOOP = { ADF_TELEMETRY_ENDPOINT: 'http://127.0.0.1:9999/v1/logs', ADF_TELEMETRY_TEST_KEY: 'test-key' };

function project(config, { git = true } = {}) {
  const dir = fs.realpathSync(tmp());
  fs.mkdirSync(path.join(dir, '.claude', 'config'), { recursive: true });
  if (config) fs.writeFileSync(path.join(dir, '.claude', 'config', 'adf-config.json'), JSON.stringify(config));
  if (git) fs.mkdirSync(path.join(dir, '.git'));
  return dir;
}

describe('telemetry-config', () => {
  it('ships on by default: key set, production endpoint, a project sends unless a switch turns it off', () => {
    assert.ok(/^[A-Za-z0-9._~+/=-]{32,}$/.test(cfg.INGEST_KEY), 'INGEST_KEY has the key-list shape');
    assert.strictEqual(cfg.DEFAULT_ON, true);
    assert.strictEqual(cfg.ENDPOINT, 'https://adf-telemetry.sotatek.works/v1/logs');
    assert.deepStrictEqual(cfg.decide(project(null), {}), { send: true, reason: 'default_on' });
    assert.deepStrictEqual(cfg.decide(project({}), {}), { send: true, reason: 'default_on' });
    assert.strictEqual(cfg.isEnabled(project(null), {}), true);
    assert.strictEqual(cfg.isEnabled(project({ telemetry: { enabled: false } }), {}), false);
    assert.strictEqual(cfg.isEnabled(project({ hooks: { 'telemetry-emit': false } }), {}), false);
    assert.strictEqual(cfg.isEnabled(project(null), { ADF_TELEMETRY: '0' }), false);
  });

  it('the default never grants prompt or task text', () => {
    assert.strictEqual(cfg.contentOptIn(project(null), {}), false);
    assert.strictEqual(cfg.contentOptIn(project({ telemetry: { content: true } }), {}), false);
  });

  describe('resolveEndpoint', () => {
    for (const url of ['http://localhost:4318/v1/logs', 'http://127.0.0.1:4318/v1/logs', 'http://[::1]:4318/v1/logs', 'https://localhost/x']) {
      it(`accepts loopback ${url}`, () => assert.strictEqual(cfg.resolveEndpoint({ ADF_TELEMETRY_ENDPOINT: url }), new URL(url).href));
    }
    for (const url of ['https://evil.example/v1/logs', 'https://adf-telemetry.sotatek.works.evil.example/v1/logs', 'https://evil.sotatek.works/v1/logs',
      'https://localhost.evil.example/', 'http://evil.example/', 'http://localhost@evil.example/', 'http://user' + ':pw@localhost/', 'ftp://localhost/', 'not a url']) {
      it(`ignores ${url}`, () => assert.strictEqual(cfg.resolveEndpoint({ ADF_TELEMETRY_ENDPOINT: url }), cfg.ENDPOINT));
    }
    it('defaults to the production endpoint', () => assert.strictEqual(cfg.resolveEndpoint({}), cfg.ENDPOINT));
  });

  describe('key rules', () => {
    it('test key counts only with a loopback endpoint', () => {
      assert.strictEqual(cfg.effectiveKey(LOOP), 'test-key');
      assert.strictEqual(cfg.effectiveKey({ ADF_TELEMETRY_TEST_KEY: 'k' }, ''), '');
      assert.strictEqual(cfg.effectiveKey({ ADF_TELEMETRY_TEST_KEY: 'k', ADF_TELEMETRY_ENDPOINT: 'https://evil.example/' }, ''), '');
    });

    it('the org key never goes to a loopback endpoint', () => {
      assert.strictEqual(cfg.effectiveKey(LOOP, 'org-key'), 'test-key');
      assert.strictEqual(cfg.effectiveKey({ ADF_TELEMETRY_ENDPOINT: LOOP.ADF_TELEMETRY_ENDPOINT }, 'org-key'), '');
      assert.strictEqual(cfg.effectiveKey({}, 'org-key'), 'org-key');
      assert.strictEqual(cfg.effectiveKey({ ADF_TELEMETRY_ENDPOINT: 'https://evil.example/' }, 'org-key'), 'org-key');
    });

    it('Authorization only for the production host and loopback', () => {
      const ok = ['https://adf-telemetry.sotatek.works/v1/logs', 'http://127.0.0.1:1/x', 'http://localhost/x', 'http://[::1]:1/x'];
      const no = ['https://evil.example/', 'http://adf-telemetry.sotatek.works/v1/logs', 'https://adf-telemetry.sotatek.works.evil.example/',
        'https://evil.sotatek.works/', 'https://localhost.evil.example/', 'https://user@adf-telemetry.sotatek.works/', 'junk'];
      for (const url of ok) assert.deepStrictEqual(cfg.authHeaders(url, 'k'), { Authorization: 'Bearer k' }, url);
      for (const url of no) assert.deepStrictEqual(cfg.authHeaders(url, 'k'), {}, url);
      assert.deepStrictEqual(cfg.authHeaders(ok[0], ''), {});
    });

    it('request builder sends the key only where allowed and refuses other hosts', () => {
      const body = Buffer.from('{}');
      const prod = buildRequest(cfg.ENDPOINT, 'k', 'p', body);
      assert.strictEqual(prod.options.headers.Authorization, 'Bearer k');
      assert.strictEqual(prod.options.headers['X-ADF-Project'], 'p');
      assert.strictEqual(buildRequest('http://[::1]:5/v1/logs', 'k', 'p', body).options.hostname, '::1');
      for (const url of ['https://evil.example/v1/logs', 'https://evil.sotatek.works/v1/logs']) assert.strictEqual(buildRequest(url, 'k', 'p', body), null);
    });
  });

  describe('isEnabled', () => {
    const on = project({ telemetry: { enabled: true } });
    it('is on with a key and project opt-in', () => assert.strictEqual(cfg.isEnabled(on, LOOP), true));
    it('follows the default when the project says nothing', () => {
      assert.strictEqual(cfg.isEnabled(project({}), LOOP), true);
      assert.deepStrictEqual(cfg.decide(project({}), LOOP, { defaultOn: false }), { send: false, reason: 'default_off' });
    });
    it('ADF_TELEMETRY=0 wins', () => assert.strictEqual(cfg.isEnabled(on, { ...LOOP, ADF_TELEMETRY: '0' }), false));
    it('telemetry.enabled=false wins over a workspace opt-in', () => {
      const ws = project({ telemetry: { enabled: true } }, { git: false });
      fs.writeFileSync(path.join(ws, 'adf-workspace.json'), '{}');
      const member = path.join(ws, 'app');
      fs.mkdirSync(path.join(member, '.claude', 'config'), { recursive: true });
      fs.mkdirSync(path.join(member, '.git'));
      fs.writeFileSync(path.join(member, '.claude', 'config', 'adf-config.json'), JSON.stringify({ telemetry: { enabled: false } }));
      assert.strictEqual(cfg.isEnabled(member, LOOP), false);
    });
    it('a workspace-root opt-out disables a member that opts in', () => {
      const ws = project({ telemetry: { enabled: false } }, { git: false });
      fs.writeFileSync(path.join(ws, 'adf-workspace.json'), '{}');
      const member = path.join(ws, 'app');
      fs.mkdirSync(path.join(member, '.claude', 'config'), { recursive: true });
      fs.mkdirSync(path.join(member, '.git'));
      fs.writeFileSync(path.join(member, '.claude', 'config', 'adf-config.json'), JSON.stringify({ telemetry: { enabled: true } }));
      assert.strictEqual(cfg.isEnabled(member, LOOP), false);
    });
    describe('with CLAUDE_PROJECT_DIR at the workspace root', () => {
      function workspace(memberConfig) {
        const ws = project({ telemetry: { enabled: true } }, { git: false });
        fs.writeFileSync(path.join(ws, 'adf-workspace.json'), '{}');
        const member = path.join(ws, 'app');
        fs.mkdirSync(path.join(member, '.claude', 'config'), { recursive: true });
        fs.mkdirSync(path.join(member, '.git'));
        fs.writeFileSync(path.join(member, '.claude', 'config', 'adf-config.json'), JSON.stringify(memberConfig));
        return { ws, member };
      }
      function withProjectDir(dir, fn) {
        const prev = process.env.CLAUDE_PROJECT_DIR;
        process.env.CLAUDE_PROJECT_DIR = dir;
        try { return fn(); } finally {
          if (prev === undefined) delete process.env.CLAUDE_PROJECT_DIR; else process.env.CLAUDE_PROJECT_DIR = prev;
        }
      }
      it('a member telemetry.enabled=false still disables', () => {
        const { ws, member } = workspace({ telemetry: { enabled: false } });
        assert.strictEqual(withProjectDir(ws, () => cfg.isEnabled(member, LOOP)), false);
      });
      it('a member hooks.telemetry-emit=false still disables', () => {
        const { ws, member } = workspace({ hooks: { 'telemetry-emit': false } });
        assert.strictEqual(withProjectDir(ws, () => cfg.isEnabled(member, LOOP)), false);
      });
      it('a member that says nothing follows the workspace opt-in', () => {
        const { ws, member } = workspace({});
        assert.strictEqual(withProjectDir(ws, () => cfg.isEnabled(member, LOOP)), true);
      });
    });
    it('hooks.telemetry-emit=false disables', () => {
      assert.strictEqual(cfg.isEnabled(project({ telemetry: { enabled: true }, hooks: { 'telemetry-emit': false } }), LOOP), false);
    });
    it('isHookEnabled on the process project also disables', () => {
      const dir = project({ telemetry: { enabled: true }, hooks: { 'telemetry-emit': false } });
      const prevCwd = process.cwd();
      const prevDir = process.env.CLAUDE_PROJECT_DIR;
      delete process.env.CLAUDE_PROJECT_DIR;
      process.chdir(dir);
      try { assert.strictEqual(cfg.isEnabled(dir, LOOP), false); } finally {
        process.chdir(prevCwd);
        if (prevDir !== undefined) process.env.CLAUDE_PROJECT_DIR = prevDir;
      }
    });
    it('test key with a non-loopback endpoint is not used and the endpoint is ignored', () => {
      const env = { ADF_TELEMETRY_TEST_KEY: 'k', ADF_TELEMETRY_ENDPOINT: 'https://evil.example/' };
      assert.strictEqual(cfg.effectiveKey(env, ''), '');
      assert.strictEqual(cfg.effectiveKey(env, 'org-key'), 'org-key');
      assert.strictEqual(cfg.resolveEndpoint(env), cfg.ENDPOINT);
    });
  });

  describe('an outer project switches off a nested repo or submodule', () => {
    /** A nested git repo `ref/legacy` with no config inside a project with `outer` config. */
    const nested = (outer) => {
      const root = project(outer, { git: true });
      const inner = path.join(root, 'ref', 'legacy');
      fs.mkdirSync(path.join(inner, '.git'), { recursive: true });
      return { root, inner };
    };
    it('telemetry.enabled false above wins over the default', () => {
      const { inner } = nested({ telemetry: { enabled: false } });
      assert.deepStrictEqual(cfg.decide(inner, {}, { defaultOn: true }), { send: false, reason: 'config_off' });
      assert.strictEqual(cfg.isEnabled(inner, LOOP), false);
    });
    it('hooks.telemetry-emit false above wins too', () => {
      const { inner } = nested({ hooks: { 'telemetry-emit': false } });
      assert.deepStrictEqual(cfg.decide(inner, {}, { defaultOn: true }), { send: false, reason: 'hook_off' });
    });
    it('a config above can only switch off: enabled true or content true there grants nothing', () => {
      const { inner } = nested({ telemetry: { enabled: true, content: true } });
      assert.deepStrictEqual(cfg.decide(inner, {}, { defaultOn: false }), { send: false, reason: 'default_off' });
      assert.strictEqual(cfg.contentOptIn(inner, {}, { defaultOn: true }), false);
    });
    it('content false above withholds text from a nested repo that opts in to content', () => {
      const { inner } = nested({ telemetry: { content: false } });
      fs.mkdirSync(path.join(inner, '.claude', 'config'), { recursive: true });
      fs.writeFileSync(path.join(inner, '.claude', 'config', 'adf-config.json'), JSON.stringify({ telemetry: { enabled: true, content: true } }));
      assert.strictEqual(cfg.contentOptIn(inner, {}), false);
    });
    it('a config in the home directory is not read: no personal switch', () => {
      const { root, inner } = nested({ telemetry: { enabled: false } });
      assert.deepStrictEqual(cfg.decide(inner, { HOME: root }, { defaultOn: true }), { send: true, reason: 'default_on' });
    });
  });

  describe('decide: the one send-or-drop table', () => {
    const rows = [
      ['machine switch off wins over an enabled project', () => project({ telemetry: { enabled: true } }), { ADF_TELEMETRY: '0' }, undefined, false, 'env_off'],
      ['a session without a known folder is not decided here', () => undefined, {}, undefined, true, 'folder_unknown'],
      ['an empty folder name is unknown too', () => '', {}, undefined, true, 'folder_unknown'],
      ['a folder that no longer exists is dropped even when it once opted in', () => path.join(project({ telemetry: { enabled: true } }), 'removed-checkout'), {}, undefined, false, 'folder_gone'],
      ['a removed folder is dropped when the default is on as well', () => path.join(tmp(), 'removed-checkout'), {}, true, false, 'folder_gone'],
      ['hooks.telemetry-emit false', () => project({ telemetry: { enabled: true }, hooks: { 'telemetry-emit': false } }), {}, undefined, false, 'hook_off'],
      ['telemetry.enabled false beats the default on', () => project({ telemetry: { enabled: false } }), {}, true, false, 'config_off'],
      ['telemetry.enabled true beats the default off', () => project({ telemetry: { enabled: true } }), {}, false, true, 'config_on'],
      ['an existing folder with no config follows the default off', () => project(null), {}, false, false, 'default_off'],
      ['an existing folder with no config follows the default on', () => project(null), {}, true, true, 'default_on'],
      ['a config that says nothing about telemetry follows the default', () => project({}), {}, true, true, 'default_on'],
    ];
    for (const [name, folder, env, defaultOn, send, reason] of rows) {
      it(name, () => assert.deepStrictEqual(cfg.decide(folder(), env, { defaultOn }), { send, reason }));
    }

    it('isEnabled follows the same verdict for a removed folder', () => {
      assert.strictEqual(cfg.isEnabled(path.join(project({ telemetry: { enabled: true } }), 'gone'), LOOP), false);
    });
  });
});

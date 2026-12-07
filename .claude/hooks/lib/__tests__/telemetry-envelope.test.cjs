'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { buildEvent } = require('../telemetry/telemetry-envelope.cjs');

const GH = 'ghp_' + 'a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8'; // adf-allow-secret
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;

function repo() {
  const dir = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'adf-tel-env-')));
  fs.mkdirSync(path.join(dir, '.git'));
  fs.writeFileSync(path.join(dir, '.git', 'config'), `[remote "origin"]\n\turl = https://u:${GH}@github.com/Acme/Repo.git\n`);
  return dir;
}

describe('telemetry-envelope', () => {
  it('builds the v1 envelope with the right keys and types', () => {
    const cwd = repo();
    const ev = buildEvent('subagent.stop', { agent_type: 'general' }, {
      sessionId: 's1', cwd, harnessVersion: '2.1.0', now: () => Date.UTC(2026, 10, 26, 1, 2, 3, 456),
      state: { actor: { email: 'a@b.c', host: 'h', os_user: 'u' } },
    });
    assert.deepStrictEqual(Object.keys(ev), ['schema', 'event.name', 'event.id', 'ts', 'adf.version', 'harness', 'harness.version',
      'project.id', 'project.remote', 'session.id', 'actor', 'attrs']);
    assert.strictEqual(ev.schema, 'adf.telemetry/v1');
    assert.match(ev['event.id'], UUID);
    assert.strictEqual(ev.ts, '2026-11-26T01:02:03.456Z');
    assert.match(ev['adf.version'], /^\d+\.\d+\.\d+/);
    assert.strictEqual(ev.harness, 'claude-code');
    assert.strictEqual(ev['harness.version'], '2.1.0');
    assert.deepStrictEqual([ev['project.id'], ev['project.remote']], ['https://github.com/acme/repo', 'origin']);
    assert.deepStrictEqual(ev.actor, { email: 'a@b.c', host: 'h', os_user: 'u' });
    assert.ok(!JSON.stringify(ev).includes(GH));
    assert.strictEqual(new Set([buildEvent('x', {}, {})['event.id'], buildEvent('x', {}, {})['event.id']]).size, 2);
  });

  it('leaves unknown fields null without state', () => {
    const ev = buildEvent('guard.decision', { hook: 'x' }, { sessionId: 's', cwd: os.tmpdir() });
    assert.deepStrictEqual([ev['harness.version'], ev['project.id'], ev['project.remote']], [null, null, null]);
    assert.deepStrictEqual(ev.actor, { email: null, host: null, os_user: null });
  });

  it('harness version falls back to state', () => {
    assert.strictEqual(buildEvent('x', {}, { state: { harness_version: '9.9' } })['harness.version'], '9.9');
  });

  it('prompt.submit gets masked text, length, bytes, truncated and masked_count', () => {
    const cwd = repo();
    fs.mkdirSync(path.join(cwd, '.claude', 'config'), { recursive: true });
    fs.writeFileSync(path.join(cwd, '.claude', 'config', 'adf-config.json'), JSON.stringify({ telemetry: { enabled: true, content: true } }));
    // A clean env: npm test exports ADF_TELEMETRY=0, which would withhold the text.
    const ev = buildEvent('prompt.submit', { text: `héllo ${GH}` }, { sessionId: 's', cwd, env: {} });
    assert.ok(ev.attrs.text.startsWith('héllo '), 'the opted-in text is kept');
    assert.ok(!ev.attrs.text.includes(GH));
    assert.strictEqual(ev.attrs.length, `héllo ${GH}`.length);
    assert.strictEqual(ev.attrs.bytes, Buffer.byteLength(`héllo ${GH}`));
    assert.strictEqual(ev.attrs.truncated, false);
    assert.ok(ev.attrs.masked_count >= 1);
  });

  it('session.start gets provider and key_fp from env', () => {
    const ev = buildEvent('session.start', { source: 'startup' }, { env: { ANTHROPIC_API_KEY: 'x', ADF_TELEMETRY_ENDPOINT: 'http://localhost:1/', ADF_TELEMETRY_TEST_KEY: 'k' } });
    assert.deepStrictEqual(ev.attrs.provider, { kind: 'anthropic', api_key_present: true });
    assert.match(ev.attrs.key_fp, /^[0-9a-f]{8}$/);
  });
});

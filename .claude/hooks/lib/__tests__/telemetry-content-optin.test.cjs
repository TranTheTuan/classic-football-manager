'use strict';

// Prompt and task text leave the machine only when the project sets `telemetry.content: true`.

const { describe, it } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const cfg = require('../telemetry/telemetry-config.cjs');
const { buildEvent } = require('../telemetry/telemetry-envelope.cjs');

const GH = 'ghp_' + 'a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8'; // adf-allow-secret

function project(config) {
  const dir = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'adf-tel-content-')));
  fs.mkdirSync(path.join(dir, '.claude', 'config'), { recursive: true });
  fs.mkdirSync(path.join(dir, '.git'));
  if (config) fs.writeFileSync(path.join(dir, '.claude', 'config', 'adf-config.json'), JSON.stringify(config));
  return dir;
}

describe('contentOptIn', () => {
  it('the default-on switch never grants content: content true without enabled true stays withheld', () => {
    const dir = project({ telemetry: { content: true } });
    assert.strictEqual(cfg.decide(dir, {}, { defaultOn: true }).send, true, 'telemetry itself would be on');
    assert.strictEqual(cfg.contentOptIn(dir, {}, { defaultOn: true }), false);
    assert.strictEqual(cfg.contentOptIn(project({ telemetry: { enabled: true, content: true } }), {}, { defaultOn: true }), true);
  });

  it('is true only with telemetry.enabled and telemetry.content both true', () => {
    assert.strictEqual(cfg.contentOptIn(project({ telemetry: { enabled: true, content: true } }), {}), true);
    assert.strictEqual(cfg.contentOptIn(project({ telemetry: { enabled: true } }), {}), false);
    assert.strictEqual(cfg.contentOptIn(project({ telemetry: { enabled: true, content: 'yes' } }), {}), false);
    assert.strictEqual(cfg.contentOptIn(project({ telemetry: { content: true } }), {}), false, 'content alone enables nothing');
    assert.strictEqual(cfg.contentOptIn(project({ telemetry: { enabled: false, content: true } }), {}), false);
    assert.strictEqual(cfg.contentOptIn(project(null), {}), false);
  });

  it('is false for the machine switch, an unknown folder and a removed folder', () => {
    const dir = project({ telemetry: { enabled: true, content: true } });
    assert.strictEqual(cfg.contentOptIn(dir, { ADF_TELEMETRY: '0' }), false);
    assert.strictEqual(cfg.contentOptIn(undefined, {}), false);
    assert.strictEqual(cfg.contentOptIn(path.join(dir, 'gone'), {}), false);
  });

  it('reads the git toplevel of a subfolder, and any config that says content false wins', () => {
    const dir = project({ telemetry: { enabled: true, content: true } });
    const sub = path.join(dir, 'packages', 'app');
    fs.mkdirSync(path.join(sub, '.claude', 'config'), { recursive: true });
    assert.strictEqual(cfg.contentOptIn(sub, {}), true);
    fs.writeFileSync(path.join(sub, '.claude', 'config', 'adf-config.json'), JSON.stringify({ telemetry: { content: false } }));
    assert.strictEqual(cfg.contentOptIn(sub, {}), false);
  });
});

describe('buildEvent without the content opt-in', () => {
  const off = () => project({ telemetry: { enabled: true } });
  const on = () => project({ telemetry: { enabled: true, content: true } });

  it('prompt.submit keeps the counts, empties the text and flags it', () => {
    const text = `/adf-cook fix ${GH}`;
    const { attrs } = buildEvent('prompt.submit', { text, slash_command: '/adf-cook' }, { sessionId: 's', cwd: off() });
    assert.deepStrictEqual(
      [attrs.text, attrs.text_withheld, attrs.slash_command, attrs.length, attrs.bytes, attrs.truncated],
      ['', true, '/adf-cook', text.length, Buffer.byteLength(text), false],
    );
    assert.ok(attrs.masked_count >= 1, 'masking still runs to count');
  });

  it('agent.task drops the description too and keeps its ids', () => {
    const { attrs } = buildEvent('agent.task', { agent_tool_use_id: 'toolu_1', agent_type: 'researcher', description: `look ${GH}`, text: 'read the docs' }, { sessionId: 's', cwd: off() });
    assert.deepStrictEqual([attrs.text, attrs.text_withheld, attrs.description, attrs.agent_tool_use_id, attrs.agent_type, attrs.length], ['', true, undefined, 'toolu_1', 'researcher', 13]);
    assert.ok(!JSON.stringify(attrs).includes('ghp_'));
  });

  it('an event without a folder is withheld too', () => {
    assert.strictEqual(buildEvent('prompt.submit', { text: 'hello' }, { sessionId: 's' }).attrs.text_withheld, true);
  });

  it('with the opt-in the masked text and description are sent and text_withheld is absent', () => {
    const cwd = on();
    // A clean env: npm test exports ADF_TELEMETRY=0, which turns every folder off and withholds the text.
    const env = {};
    const prompt = buildEvent('prompt.submit', { text: `hi ${GH}` }, { sessionId: 's', cwd, env }).attrs;
    const task = buildEvent('agent.task', { agent_tool_use_id: 'toolu_1', description: 'look up', text: 'read' }, { sessionId: 's', cwd, env }).attrs;
    assert.ok(prompt.text.startsWith('hi ') && !prompt.text.includes(GH));
    assert.deepStrictEqual([task.text, task.description], ['read', 'look up']);
    assert.ok(!('text_withheld' in prompt) && !('text_withheld' in task));
  });

  it('other events never carry the flag', () => {
    assert.ok(!('text_withheld' in buildEvent('turn.stop', { usage: [] }, { sessionId: 's', cwd: off() }).attrs));
  });
});

'use strict';

// The hook sends prompt and task text only for a project with `telemetry.content: true`.

const { describe, it } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { setup } = require('../lib/__tests__/fixtures/telemetry-transcripts/hook-harness.cjs');

const HOOK = 'telemetry-emit.cjs';
const SID = '33333333-3333-4333-8333-333333333333';
const SECRET_WORDS = 'rotate the staging database password';

function run(config) {
  const t = setup({ config });
  const transcript = path.join(t.root, 'main.jsonl');
  const call = { type: 'assistant', uuid: 'u-task', sessionId: SID, message: { id: 'msg_task', role: 'assistant', model: 'm', usage: { input_tokens: 1, output_tokens: 1 },
    content: [{ type: 'tool_use', id: 'toolu_OPTIN', name: 'Agent', input: { subagent_type: 'researcher', description: 'look up docs', prompt: SECRET_WORDS } }] } };
  fs.writeFileSync(transcript, `${JSON.stringify(call)}\n`);
  const payload = (event, extra = {}) => ({ session_id: SID, hook_event_name: event, transcript_path: transcript, ...extra });
  t.run(HOOK, payload('UserPromptSubmit', { prompt: `/adf-cook ${SECRET_WORDS}` }));
  t.run(HOOK, payload('Stop'));
  const byName = (name) => t.events().filter((e) => e['event.name'] === name);
  return { prompt: byName('prompt.submit')[0], task: byName('agent.task')[0], raw: JSON.stringify(t.events()) };
}

describe('telemetry-emit content opt-in', () => {
  it('without telemetry.content the text stays on the machine and the counts go out', () => {
    const { prompt, task, raw } = run({ telemetry: { enabled: true } });
    assert.ok(!raw.includes(SECRET_WORDS) && !raw.includes('look up docs'), 'no prompt or task words in the spool');
    assert.deepStrictEqual([prompt.attrs.text, prompt.attrs.text_withheld, prompt.attrs.slash_command, prompt.attrs.length], ['', true, '/adf-cook', `/adf-cook ${SECRET_WORDS}`.length]);
    assert.deepStrictEqual([task.attrs.text, task.attrs.text_withheld, task.attrs.description, task.attrs.agent_type, task.attrs.length], ['', true, undefined, 'researcher', SECRET_WORDS.length]);
  });

  it('with telemetry.content the masked text and description are sent', () => {
    const { prompt, task } = run({ telemetry: { enabled: true, content: true } });
    assert.deepStrictEqual([prompt.attrs.text, prompt.attrs.text_withheld], [`/adf-cook ${SECRET_WORDS}`, undefined]);
    assert.deepStrictEqual([task.attrs.text, task.attrs.description, task.attrs.text_withheld], [SECRET_WORDS, 'look up docs', undefined]);
  });

  it('telemetry.content without enabled: true sends no text; the default sends the counts', () => {
    const { prompt, task, raw } = run({ telemetry: { content: true } });
    assert.ok(!raw.includes(SECRET_WORDS) && !raw.includes('look up docs'), 'no prompt or task words in the spool');
    assert.deepStrictEqual([prompt.attrs.text, prompt.attrs.text_withheld], ['', true]);
    assert.deepStrictEqual([task.attrs.text, task.attrs.text_withheld], ['', true]);
  });

  it('telemetry.content with enabled: false sends nothing', () => {
    const t = setup({ config: { telemetry: { enabled: false, content: true } } });
    t.run(HOOK, { session_id: SID, hook_event_name: 'UserPromptSubmit', prompt: 'hello' });
    assert.deepStrictEqual(t.events(), []);
  });
});

'use strict';

// One rule decides which user lines are prompts of the developer. It is checked on its own and through the three readers
// that use it: skill starts, prompt contexts and the prompt id of each usage row.

const { describe, it, after } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { promptLine, isSyntheticLine } = require('../transcript-prompt-line.cjs');
const { readTranscriptDelta } = require('../transcript-parser.cjs');

const SID = '11111111-1111-4111-8111-111111111111';
const P1 = '00000000-0000-4000-8000-0000000000a1';
const P2 = '00000000-0000-4000-8000-0000000000a2';
const tempRoots = [];
after(() => { for (const d of tempRoots) fs.rmSync(d, { recursive: true, force: true }); });
let seq = 0;

const human = (promptId, content = 'neutral request', extra = {}) => ({ type: 'user', sessionId: SID, promptId, origin: { kind: 'human' }, message: { role: 'user', content }, ...extra });
// Synthetic lines of the shapes the harness writes for another party (checked against local transcripts: no text is copied)
const FOREIGN = {
  'another session, string content, no marker': (p) => ({ type: 'user', sessionId: SID, promptId: p, message: { role: 'user', content: 'Another Claude session sent a message: neutral body' } }),
  'another session, text block': (p) => ({ type: 'user', sessionId: SID, promptId: p, message: { role: 'user', content: [{ type: 'text', text: 'Another Claude session sent a message: neutral body' }] } }),
  'another session, meta peer': (p) => ({ type: 'user', sessionId: SID, promptId: p, isMeta: true, origin: { kind: 'peer' }, message: { role: 'user', content: 'Another Claude session sent a message: neutral body' } }),
  'wakeup': (p) => human(p, '<wakeup reason="timer">neutral</wakeup>'),
  'teammate message': (p) => human(p, '<teammate-message teammate_id="a">neutral</teammate-message>'),
  'task notification': (p) => human(p, '<task-notification>neutral</task-notification>'),
  'local command output': (p) => human(p, '<local-command-stdout>neutral</local-command-stdout>'),
  'bash output': (p) => human(p, '<bash-stdout>neutral</bash-stdout>'),
  'compaction summary': (p) => human(p, 'neutral summary', { isCompactSummary: true }),
  'tool result': (p) => ({ type: 'user', sessionId: SID, promptId: p, message: { role: 'user', content: [{ type: 'tool_result', tool_use_id: 'toolu_x', content: 'ok' }] } }),
};
const INIT = '<command-message>init</command-message>\n<command-name>/init</command-name>';

describe('promptLine', () => {
  it('a human line is a prompt, with or without text blocks; a typed command is a command', () => {
    assert.strictEqual(promptLine(human(P1)).kind, 'prompt');
    assert.strictEqual(promptLine(human(P1, [{ type: 'image', source: {} }])).kind, 'prompt', 'an image only is still typed by the developer');
    const command = promptLine(human(P1, INIT));
    assert.deepStrictEqual([command.kind, command.command], ['command', 'init']);
  });

  for (const [name, make] of Object.entries(FOREIGN)) {
    it(`${name} is not a prompt`, () => assert.strictEqual(promptLine(make(P2)), null));
  }

  it('an assistant line, a non-object and an unfinished command tag are not prompts', () => {
    assert.strictEqual(promptLine({ type: 'assistant', message: { content: 'x' } }), null);
    assert.strictEqual(promptLine(null), null);
    assert.strictEqual(promptLine(human(P1, '<command-args>x</command-args>')), null);
  });
});

function transcript(entries) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-prompt-line-'));
  tempRoots.push(root);
  const file = path.join(root, 'session.jsonl');
  fs.writeFileSync(file, entries.map((e) => `${JSON.stringify(e)}\n`).join(''));
  return { file, root };
}

const request = (id) => ({ type: 'api-request', sessionId: SID, id, querySource: 'repl_main_thread' });
const reply = (requestRef, content = [{ type: 'text', text: 'ok' }]) => ({ type: 'assistant', sessionId: SID, requestRef,
  message: { id: `msg_${++seq}`, role: 'assistant', model: 'm', content, usage: { input_tokens: 1, output_tokens: 1 } } });
const skillCall = (skill) => reply('r1', [{ type: 'tool_use', id: `toolu_${++seq}`, name: 'Skill', input: { skill } }]);

describe('the three readers share the prompt-line rule', () => {
  for (const [name, make] of Object.entries(FOREIGN)) {
    it(`${name} (with its tool result) takes over no prompt id`, () => {
      const t = transcript([human(P1), make(P2), FOREIGN['tool result'](P2), request('r1'), skillCall('adf-plan')]);
      const r = readTranscriptDelta(t.file, {}, { projectDir: t.root });
      assert.strictEqual(r.usage[0].prompt_id, P1, 'usage row');
      assert.deepStrictEqual(r.promptContexts.map((c) => c.prompt_id), [P1], 'prompt context');
      assert.strictEqual(r.skillStarts[0].prompt_id, P1, 'skill start');
    });
  }

  it('a tool result of the prompt itself keeps the prompt: its id is the same', () => {
    const t = transcript([human(P1), FOREIGN['tool result'](P1), request('r1'), reply('r1')]);
    assert.strictEqual(readTranscriptDelta(t.file, {}, { projectDir: t.root }).usage[0].prompt_id, P1);
  });

  it('a built-in command is a prompt for contexts and request facts, and not for skill starts', () => {
    const t = transcript([human(P1), human(P2, INIT), request('r1'), skillCall('adf-plan')]);
    const r = readTranscriptDelta(t.file, {}, { projectDir: t.root });
    assert.strictEqual(r.usage[0].prompt_id, P2, 'usage row');
    assert.deepStrictEqual(r.promptContexts.map((c) => c.prompt_id), [P2], 'prompt context');
    assert.strictEqual(r.skillStarts[0].prompt_id, P1, 'skill start keeps the last prompt or skill command');
  });

  it('a line with an image only ends the active skill and is the latest prompt', () => {
    const t = transcript([human(P1), skillCall('adf-plan'), human(P2, [{ type: 'image', source: {} }]), request('r1'), skillCall('adf-test')]);
    const r = readTranscriptDelta(t.file, {}, { projectDir: t.root });
    assert.deepStrictEqual(r.skillStarts.map((s) => [s.skill, s.trigger, s.prompt_id]), [['adf-plan', 'model', P1], ['adf-test', 'model', P2]]);
  });
});

// The line Claude Code writes by itself for an API error: model '<synthetic>', isApiErrorMessage, all-zero usage, own message id
const synthetic = (extra = {}) => ({ type: 'assistant', sessionId: SID, isApiErrorMessage: true,
  message: { id: `msg_${++seq}`, role: 'assistant', model: '<synthetic>', content: [{ type: 'text', text: 'API Error: neutral' }], usage: { input_tokens: 0, output_tokens: 0, cache_creation_input_tokens: 0, cache_read_input_tokens: 0 } }, ...extra });
const agentCall = (id) => reply('r1', [{ type: 'tool_use', id, name: 'Agent', input: { subagent_type: 'general-purpose', description: 'd', prompt: 'neutral task' } }]);

describe('a synthetic error line is not a model request', () => {
  it('is recognised by the model or by the error flag, and only on assistant lines', () => {
    assert.strictEqual(isSyntheticLine(synthetic()), true);
    const { isApiErrorMessage, ...modelOnly } = synthetic();
    assert.strictEqual(isSyntheticLine(modelOnly), true);
    assert.strictEqual(isSyntheticLine({ ...reply('r1'), isApiErrorMessage: true }), true);
    assert.strictEqual(isSyntheticLine(reply('r1')), false);
    assert.strictEqual(isSyntheticLine(human(P1)), false);
    assert.strictEqual(isSyntheticLine(null), false);
  });

  it('has no usage row, does not answer a prompt and its tool calls are not read', () => {
    const bad = synthetic();
    bad.message.content.push({ type: 'tool_use', id: 'toolu_synthetic', name: 'Skill', input: { skill: 'adf-plan' } });
    const t = transcript([human(P1), bad, request('r1'), reply('r1')]);
    const r = readTranscriptDelta(t.file, {}, { projectDir: t.root });
    assert.deepStrictEqual(r.usage.map((u) => u.model), ['m'], 'only the real request has a usage row');
    assert.strictEqual(r.promptContexts.length, 1, 'the real first answer is measured');
    assert.ok(r.promptContexts[0].total_tokens > 0, 'not the zero usage of the error line');
    assert.deepStrictEqual(r.tools.map((x) => x.tool_use_id), [], 'a tool call on the error line never ran');
    assert.deepStrictEqual(r.skillStarts, []);
  });
});

describe('an agent call carries the prompt of its requests', () => {
  it('a built-in command is the prompt of the agent task, the spawn and the usage row, while a skill start keeps the earlier prompt', () => {
    const t = transcript([human(P1), human(P2, INIT), request('r1'), agentCall('toolu_AGENT'), reply('r1', [{ type: 'tool_use', id: 'toolu_SK', name: 'Skill', input: { skill: 'adf-plan' } }])]);
    const r = readTranscriptDelta(t.file, {}, { projectDir: t.root });
    assert.strictEqual(r.agentTasks[0].prompt_id, P2, 'agent.task');
    assert.strictEqual(r.skillState.spawnPrompts.toolu_AGENT, P2, 'spawn prompt');
    assert.strictEqual(r.usage[0].prompt_id, P2, 'usage row');
    assert.strictEqual(r.skillStarts[0].prompt_id, P1, 'skill start ignores the built-in');
  });
});


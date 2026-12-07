'use strict';

const { describe, it, after } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { readTranscriptDelta } = require('../transcript-parser.cjs');

const SID = '11111111-1111-4111-8111-111111111111';
let seq = 0;
const tempRoots = [];
after(() => { for (const d of tempRoots) fs.rmSync(d, { recursive: true, force: true }); });
const uuid = () => `00000000-0000-4000-8000-${String(++seq).padStart(12, '0')}`;

const slash = (name, promptId) => ({ type: 'user', uuid: uuid(), sessionId: SID, promptId, message: { role: 'user', content: `<command-message>${name}</command-message>\n<command-name>/${name}</command-name>\n<command-args></command-args>` } });
const prompt = (promptId, text = 'neutral request') => ({ type: 'user', uuid: uuid(), sessionId: SID, promptId, origin: { kind: 'human' }, message: { role: 'user', content: text } });
const result = (id, promptId) => ({ type: 'user', uuid: uuid(), sessionId: SID, promptId, message: { role: 'user', content: [{ type: 'tool_result', tool_use_id: id, content: 'ok' }] } });
const toolUse = (name, input, id) => ({ type: 'assistant', uuid: uuid(), sessionId: SID, message: { id: `msg_${id}`, role: 'assistant', content: [{ type: 'tool_use', id, name, input }], usage: { input_tokens: 1, output_tokens: 1 } } });
const skillCall = (skill, id) => toolUse('Skill', { skill }, id);
const agentCall = (id, input = {}) => toolUse('Agent', { subagent_type: 'researcher', description: 'look it up', prompt: 'find the thing', ...input }, id);
const lines = (entries) => entries.map((e) => `${JSON.stringify(e)}\n`).join('');

function setup(entries, { subagents = {} } = {}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-provenance-'));
  tempRoots.push(root);
  for (const name of ['adf-cook', 'adf-plan', 'adf-docs']) {
    fs.mkdirSync(path.join(root, '.claude', 'skills', name), { recursive: true });
    fs.writeFileSync(path.join(root, '.claude', 'skills', name, 'SKILL.md'), '---\nname: x\n---\n');
  }
  const transcript = path.join(root, 'session.jsonl');
  fs.writeFileSync(transcript, lines(entries));
  for (const [id, { meta, entries: subEntries }] of Object.entries(subagents)) {
    const dir = path.join(root, 'session', 'subagents');
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, `agent-${id}.jsonl`), lines(subEntries));
    if (meta) fs.writeFileSync(path.join(dir, `agent-${id}.meta.json`), JSON.stringify(meta));
  }
  return { transcript, read: (offsets, skillState) => readTranscriptDelta(transcript, offsets, { skillState, projectDir: root }) };
}

describe('skill start prompt id', () => {
  it('a slash start carries the id of its own line, a model start the id of the user line before it', () => {
    const t = setup([slash('adf-cook', 'P1'), prompt('P2'), result('toolu_X', 'P2'), skillCall('adf-plan', 'toolu_A')]);
    assert.deepStrictEqual(t.read().skillStarts.map((s) => [s.skill, s.trigger, s.prompt_id]), [['adf-cook', 'slash', 'P1'], ['adf-plan', 'model', 'P2']]);
  });

  it('a skill start called from a skill keeps the prompt that began the chain', () => {
    const t = setup([slash('adf-cook', 'P1'), skillCall('adf-plan', 'toolu_A'), result('toolu_A', 'P1'), skillCall('adf-docs', 'toolu_B')]);
    assert.deepStrictEqual(t.read().skillStarts.map((s) => [s.trigger, s.prompt_id]), [['slash', 'P1'], ['skill', 'P1'], ['skill', 'P1']]);
  });

  it('a start in a later read uses the prompt id saved with the state', () => {
    const first = setup([prompt('P1')]);
    const a = first.read();
    fs.appendFileSync(first.transcript, lines([skillCall('adf-plan', 'toolu_A')]));
    assert.strictEqual(first.read(a.offsets, JSON.parse(JSON.stringify(a.skillState))).skillStarts[0].prompt_id, 'P1');
    assert.strictEqual(first.read(a.offsets).skillStarts[0].prompt_id, undefined, 'without saved state the id is unknown, not guessed');
  });

  it('lines copied by a fork do not change the prompt id', () => {
    const copy = { ...prompt('OLD'), requestSessionId: 'other-session' };
    const t = setup([prompt('P1'), copy, skillCall('adf-plan', 'toolu_A')]);
    assert.strictEqual(t.read().skillStarts[0].prompt_id, 'P1');
  });

  it('a line without a prompt id leaves the id unset', () => {
    const t = setup([prompt(undefined), skillCall('adf-plan', 'toolu_A')]);
    assert.ok(!('prompt_id' in t.read().skillStarts[0]));
  });
});

// line shapes the harness writes for turns no human started (fields as observed in real transcripts)
const harness = (promptId, content, extra) => ({ type: 'user', uuid: uuid(), sessionId: SID, promptId, message: { role: 'user', content }, ...extra });
const notification = (promptId) => harness(promptId, '<task-notification>\n<task-id>t1</task-id>\n</task-notification>', { origin: { kind: 'task-notification' } });
const wakeup = (promptId) => harness(promptId, 'Stall watch: nothing changed for 10 minutes.', { isMeta: true });
const peer = (promptId) => harness(promptId, 'review is done', { isMeta: true, origin: { kind: 'peer', name: 'code-reviewer' } });
const oldPeer = (promptId) => harness(promptId, 'Another Claude session sent a message:\n<teammate-message>hi</teammate-message>');
const compact = (promptId) => harness(promptId, 'This session is being continued from a previous conversation.', { isCompactSummary: true });

describe('prompt id only follows genuine prompts', () => {
  const other = { notification, wakeup, peer, 'old peer line': oldPeer, 'compact summary': compact };
  for (const [name, make] of Object.entries(other)) {
    it(`a ${name} between a slash line and a Skill call keeps the slash prompt id`, () => {
      const t = setup([slash('adf-cook', 'P1'), make('N1'), skillCall('adf-plan', 'toolu_A')]);
      const [, start] = t.read().skillStarts;
      assert.deepStrictEqual([start.trigger, start.parent_skill, start.prompt_id], ['skill', 'adf-cook', 'P1']);
    });
  }

  it('a meta line before a model start and an Agent call does not change their prompt id', () => {
    const t = setup([prompt('P1'), wakeup('M1'), skillCall('adf-plan', 'toolu_A'), agentCall('toolu_AGENT')]);
    const r = t.read();
    assert.deepStrictEqual([r.skillStarts[0].prompt_id, r.agentTasks[0].prompt_id], ['P1', 'P1']);
  });

  it('a later human prompt moves it past a notification', () => {
    const t = setup([prompt('P1'), notification('N1'), prompt('P2'), skillCall('adf-plan', 'toolu_A')]);
    assert.strictEqual(t.read().skillStarts[0].prompt_id, 'P2');
  });

  it('an id that is not a short word-and-dash string is dropped', () => {
    const t = setup([prompt('P1'), prompt('bad id with spaces'), skillCall('adf-plan', 'toolu_A'), agentCall('toolu_B', { subagent_type: 'x'.repeat(200) })]);
    const r = t.read();
    assert.strictEqual(r.skillStarts[0].prompt_id, 'P1');
    assert.strictEqual(r.agentTasks[0].agent_type.length, 64);
  });
});

describe('subagent start provenance', () => {
  const sub = (entries, meta = { agentType: 'researcher', toolUseId: 'toolu_AGENT' }) => ({ subagents: { a1: { meta, entries } } });

  it('carries the spawning call id, the main-thread skill at the call and the prompt of the subagent lines', () => {
    const t = setup([slash('adf-cook', 'P1'), agentCall('toolu_AGENT')], sub([prompt('P1', 'delegated'), skillCall('adf-plan', 'toolu_S1'), skillCall('adf-docs', 'toolu_S2')]));
    const starts = t.read().skillStarts.filter((s) => s.thread === 'subagent');
    assert.deepStrictEqual(starts.map((s) => [s.skill, s.trigger, s.parent_skill, s.agent_parent_skill, s.agent_tool_use_id, s.prompt_id]), [
      ['adf-plan', 'model', 'adf-cook', 'adf-cook', 'toolu_AGENT', 'P1'],
      ['adf-docs', 'skill', 'adf-plan', 'adf-cook', 'toolu_AGENT', 'P1'],
    ]);
  });

  it('a forked skill is spawned by the Skill call: its id and the skill name come through', () => {
    const t = setup([prompt('P1'), skillCall('adf-cook', 'toolu_FORK')], sub([prompt('P1'), skillCall('adf-plan', 'toolu_S1')], { agentType: 'fork', toolUseId: 'toolu_FORK' }));
    const [start] = t.read().skillStarts.filter((s) => s.thread === 'subagent');
    assert.deepStrictEqual([start.agent_tool_use_id, start.agent_parent_skill], ['toolu_FORK', 'adf-cook']);
  });

  it('without a skill at the Agent call there is an agent id but no agent parent skill; without meta neither', () => {
    const withMeta = setup([prompt('P1'), agentCall('toolu_AGENT')], sub([skillCall('adf-plan', 'toolu_S1')]));
    const [a] = withMeta.read().skillStarts;
    assert.deepStrictEqual([a.agent_tool_use_id, a.agent_parent_skill], ['toolu_AGENT', undefined]);
    const noMeta = setup([prompt('P1')], { subagents: { a1: { entries: [skillCall('adf-plan', 'toolu_S1')] } } });
    const [b] = noMeta.read().skillStarts;
    assert.deepStrictEqual([b.agent_tool_use_id, b.agent_parent_skill], [undefined, undefined]);
  });
});

describe('subagent prompt id', () => {
  const sub = (entries, meta = { agentType: 'researcher', toolUseId: 'toolu_AGENT' }) => ({ subagents: { a1: { meta, entries } } });
  const bare = (text) => ({ type: 'user', uuid: uuid(), sessionId: SID, message: { role: 'user', content: text } });

  it('inherits the main-thread prompt at the Agent call when its own first line has none', () => {
    const t = setup([prompt('P1'), agentCall('toolu_AGENT'), notification('N1')], sub([bare('delegated'), skillCall('adf-plan', 'toolu_S1'), agentCall('toolu_NESTED')]));
    const r = t.read();
    assert.strictEqual(r.skillStarts[0].prompt_id, 'P1');
    assert.strictEqual(r.agentTasks.find((x) => x.agent_tool_use_id === 'toolu_NESTED').prompt_id, 'P1');
  });

  it('takes the promptId of its own first line when it has one', () => {
    const t = setup([prompt('P1'), agentCall('toolu_AGENT')], sub([prompt('P9', 'delegated'), skillCall('adf-plan', 'toolu_S1')]));
    assert.strictEqual(t.read().skillStarts[0].prompt_id, 'P9');
  });
});

describe('agent tasks', () => {
  it('one task per Agent call with its type, description, text, prompt id and the active skill', () => {
    const t = setup([slash('adf-cook', 'P1'), agentCall('toolu_A'), result('toolu_A', 'P1')]);
    assert.deepStrictEqual(t.read().agentTasks, [{
      agent_tool_use_id: 'toolu_A', text: 'find the thing', agent_type: 'researcher', description: 'look it up', prompt_id: 'P1', parent_skill: 'adf-cook',
    }]);
  });

  it('reads nothing but type, description and prompt of the call', () => {
    const t = setup([prompt('P1'), agentCall('toolu_A', { run_in_background: true, model: 'haiku', secret_extra: 'x' })]);
    assert.deepStrictEqual(Object.keys(t.read().agentTasks[0]).sort(), ['agent_tool_use_id', 'agent_type', 'description', 'prompt_id', 'text']);
  });

  it('a call without task text or id is skipped; the Task name works too', () => {
    const t = setup([prompt('P1'), agentCall('toolu_A', { prompt: '' }), toolUse('Task', { prompt: 'old name' }, 'toolu_B'), toolUse('Agent', { prompt: 'no id' }, '')]);
    assert.deepStrictEqual(t.read().agentTasks.map((x) => x.agent_tool_use_id), ['toolu_B']);
  });

  it('each call is returned once across reads, even when the offsets are lost', () => {
    const t = setup([prompt('P1'), agentCall('toolu_A')]);
    const first = t.read();
    assert.strictEqual(first.agentTasks.length, 1);
    const state = JSON.parse(JSON.stringify(first.skillState));
    assert.deepStrictEqual(t.read({}, state).agentTasks, [], 'a re-read from the start does not repeat it');
    fs.appendFileSync(t.transcript, lines([agentCall('toolu_B')]));
    assert.deepStrictEqual(t.read(first.offsets, state).agentTasks.map((x) => x.agent_tool_use_id), ['toolu_B']);
  });

  it('a call inside a subagent is a task of that thread with no parent skill; fork copies are skipped', () => {
    const copy = { ...agentCall('toolu_COPY'), requestSessionId: 'other-session' };
    const t = setup([slash('adf-cook', 'P1'), agentCall('toolu_A'), copy], { subagents: { a1: { meta: { toolUseId: 'toolu_A' }, entries: [prompt('P1'), agentCall('toolu_NESTED')] } } });
    const tasks = t.read().agentTasks;
    assert.deepStrictEqual(tasks.map((x) => [x.agent_tool_use_id, x.parent_skill]), [['toolu_A', 'adf-cook'], ['toolu_NESTED', undefined]]);
  });

  it('the sent ids are bounded in the saved state', () => {
    const t = setup(Array.from({ length: 250 }, (_, i) => agentCall(`toolu_${i}`)));
    const r = t.read();
    assert.strictEqual(r.agentTasks.length, 250);
    assert.ok(r.skillState.sent.length <= 200);
  });
});

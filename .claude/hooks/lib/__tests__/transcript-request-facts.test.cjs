'use strict';

const { describe, it, after } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { readTranscriptDelta } = require('../transcript-parser.cjs');

const SID = '11111111-1111-4111-8111-111111111111';
const P1 = '00000000-0000-4000-8000-0000000000a1';
const P2 = '00000000-0000-4000-8000-0000000000a2';
const tempRoots = [];
after(() => { for (const d of tempRoots) fs.rmSync(d, { recursive: true, force: true }); });
let seq = 0;

const request = (id, querySource = 'repl_main_thread') => ({ type: 'api-request', sessionId: SID, id, querySource });
const user = (promptId) => ({ type: 'user', sessionId: SID, promptId, origin: { kind: 'human' }, message: { role: 'user', content: 'neutral request' } });
const reply = (requestRef, extra = {}) => ({ type: 'assistant', sessionId: SID, requestRef, ...extra,
  message: { id: `msg_${++seq}`, role: 'assistant', model: 'm', content: [{ type: 'text', text: 'ok' }], usage: { input_tokens: 1, output_tokens: 1 } } });

function setup(entries, subagents = {}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-request-facts-'));
  tempRoots.push(root);
  const transcript = path.join(root, 'session.jsonl');
  const lines = (list) => list.map((e) => `${JSON.stringify(e)}\n`).join('');
  fs.writeFileSync(transcript, lines(entries));
  for (const [name, { meta, entries: sub }] of Object.entries(subagents)) {
    const dir = path.join(root, 'session', 'subagents');
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, `agent-${name}.jsonl`), lines(sub));
    if (meta) fs.writeFileSync(path.join(dir, `agent-${name}.meta.json`), JSON.stringify(meta));
  }
  return { transcript, append: (list) => fs.appendFileSync(transcript, lines(list)), read: () => readTranscriptDelta(transcript, {}, { projectDir: root }) };
}

describe('request facts on usage rows', () => {
  it('each row carries its prompt, thread, query source, effort, skill and thinking time', () => {
    const t = setup([user(P1), request('r1'), reply('r1', { effort: 'medium', attributionSkill: 'adf-plan', thinkingDurationMs: 1200 }),
      user(P2), request('r2', 'compact'), reply('r2')]);
    const [a, b] = t.read().usage;
    assert.deepStrictEqual([a.prompt_id, a.thread, a.query_source, a.effort, a.attribution_skill, a.thinking_ms], [P1, 'main', 'repl_main_thread', 'medium', 'adf-plan', 1200]);
    assert.deepStrictEqual([b.prompt_id, b.query_source], [P2, 'compact']);
    for (const k of ['effort', 'attribution_skill', 'thinking_ms']) assert.strictEqual(k in b, false, k);
  });

  it('many subagent threads never evict the main thread\'s prompt, in memory or after a save', () => {
    const { createRequestFacts } = require('../transcript-request-facts.cjs');
    const facts = createRequestFacts();
    facts.onEntry(user(P1), { key: 'main', subagent: false });
    for (let i = 0; i < 80; i += 1) facts.onEntry({ ...user(`sub-${i}`) }, { key: `agent-${i}.jsonl`, subagent: true });
    assert.strictEqual(facts.state().prompts.main, P1);
    assert.strictEqual(createRequestFacts(JSON.parse(JSON.stringify(facts.state()))).state().prompts.main, P1);
  });

  it('a read that ends between an api-request line and its assistant line keeps the query source (saved in request_state)', () => {
    const lines = [user(P1), request('r1', 'compact'), reply('r1')];
    const t = setup(lines.slice(0, 2));
    const first = t.read();
    assert.deepStrictEqual(first.usage, []);
    t.append([lines[2]]);
    const second = readTranscriptDelta(t.transcript, first.offsets, { requestState: JSON.parse(JSON.stringify(first.requestState)) });
    assert.strictEqual(second.usage[0].query_source, 'compact');
    assert.strictEqual(readTranscriptDelta(t.transcript, first.offsets).usage[0].query_source, undefined, 'without the saved state it is lost');
  });

  it('the saved request ids are bounded per thread and the main thread is kept', () => {
    const { createRequestFacts } = require('../transcript-request-facts.cjs');
    const facts = createRequestFacts();
    facts.onEntry(request('keep-me', 'repl_main_thread'), { key: 'main', subagent: false });
    for (let i = 0; i < 120; i += 1) facts.onEntry(request(`id-${i}`, 'x'), { key: `agent-${i % 80}.jsonl`, subagent: true });
    for (let i = 0; i < 200; i += 1) facts.onEntry(request(`main-${i}`, 'x'), { key: 'main', subagent: false });
    const { sources } = facts.state();
    assert.ok(Object.keys(sources).length <= 64);
    assert.ok(Object.keys(sources.main).length <= 50);
    assert.ok(sources.main['main-199']);
  });

  it('a built-in command is a prompt: its requests carry its own prompt id, as prompt_contexts does', () => {
    const init = { type: 'user', sessionId: SID, promptId: P2, origin: { kind: 'human' }, message: { role: 'user', content: '<command-name>/init</command-name>' } };
    const out = setup([user(P1), request('r1'), reply('r1'), init, request('r2'), reply('r2'), { type: 'user', sessionId: SID, promptId: 'notification-1', origin: { kind: 'task-notification' }, message: { role: 'user', content: 'x' } }, request('r3'), reply('r3')]).read();
    assert.deepStrictEqual(out.usage.map((u) => u.prompt_id), [P1, P2, P2]);
  });

  it('the latest prompt of a thread is saved with the offsets, so a reply read later keeps it', () => {
    const t = setup([user(P1), request('r1')]);
    const first = t.read();
    t.append([reply('r1')]);
    const second = readTranscriptDelta(t.transcript, first.offsets, { requestState: JSON.parse(JSON.stringify(first.requestState)) });
    assert.strictEqual(second.usage[0].prompt_id, P1);
    assert.strictEqual(readTranscriptDelta(t.transcript, first.offsets).usage[0].prompt_id === P1, false);
  });

  it('missing or malformed values stay absent; long values are cut', () => {
    const t = setup([request('r1'), reply('unknown-ref', { effort: 7, attributionSkill: '', thinkingDurationMs: -3 }),
      reply('r1', { effort: 'e'.repeat(40), attributionSkill: 's'.repeat(100), thinkingDurationMs: 1.5 })]);
    const [a, b] = t.read().usage;
    assert.deepStrictEqual(a, { ...a, thread: 'main' });
    for (const k of ['prompt_id', 'query_source', 'effort', 'attribution_skill', 'thinking_ms']) assert.strictEqual(k in a, false, k);
    assert.deepStrictEqual([b.effort.length, b.attribution_skill.length, 'thinking_ms' in b], [16, 64, false]);
  });

  it('a subagent row is marked and takes the prompt that spawned it; its request ids are its own', () => {
    const call = { type: 'assistant', sessionId: SID, requestRef: 'm1', message: { id: 'msg_call', role: 'assistant', model: 'm', usage: { input_tokens: 1, output_tokens: 1 },
      content: [{ type: 'tool_use', id: 'toolu_agent', name: 'Agent', input: { description: 'd', prompt: 'p', subagent_type: 'general-purpose' } }] } };
    const t = setup([user(P1), request('m1'), request('only-in-main'), call], { a1: { meta: { agentType: 'general-purpose', toolUseId: 'toolu_agent' }, entries: [request('m1', 'agent:custom'), reply('m1'), reply('only-in-main')] } });
    const rows = t.read().usage;
    const [sub, stray] = rows.filter((r) => r.thread === 'subagent');
    assert.strictEqual('query_source' in stray, false);
    assert.deepStrictEqual([sub.prompt_id, sub.query_source], [P1, 'agent:custom']);
    assert.strictEqual(rows.find((r) => r.message_id === 'msg_call').query_source, 'repl_main_thread');
  });

  it('a subagent whose first line is a meta line still takes its prompt id from it', () => {
    const first = { ...user(P2), isMeta: true };
    const t = setup([user(P1)], { a1: { entries: [first, request('m1', 'agent:custom'), reply('m1')] } });
    assert.strictEqual(t.read().usage[0].prompt_id, P2);
  });

  it('carries no text: only the six documented keys are added to a row', () => {
    const row = setup([user(P1), request('r1'), reply('r1', { effort: 'low', attributionSkill: 'x', thinkingDurationMs: 1, content: 'CONTENT-MARKER' })]).read().usage[0];
    assert.deepStrictEqual(Object.keys(row).sort(), ['attribution_skill', 'cache_creation_input_tokens', 'cache_read_input_tokens', 'effort', 'input_tokens', 'message_id', 'model',
      'output_tokens', 'prompt_id', 'query_source', 'thinking_ms', 'thread']);
  });

  it('the saved request state keeps only the ids still waiting for their assistant line', () => {
    const t = setup([user(P1), request('matched'), reply('matched'), request('waiting')]);
    const r = t.read();
    assert.strictEqual(r.usage[0].query_source, 'repl_main_thread');
    assert.deepStrictEqual(Object.keys(r.requestState.sources.main), ['waiting']);
    t.append([reply('waiting')]);
    const next = readTranscriptDelta(t.transcript, r.offsets, { requestState: r.requestState });
    assert.strictEqual(next.usage[0].query_source, 'repl_main_thread', 'the waiting id still finds its source');
    assert.deepStrictEqual(next.requestState.sources, {}, 'nothing waits any more');
  });

  it('every line of one message keeps the source of its request within a read', () => {
    const second = reply('r1');
    second.message.id = 'msg_two_blocks';
    const first = reply('r1');
    first.message.id = 'msg_two_blocks';
    const row = setup([user(P1), request('r1'), first, second]).read().usage[0];
    assert.strictEqual(row.query_source, 'repl_main_thread');
  });
});

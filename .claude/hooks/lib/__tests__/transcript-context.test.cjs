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
const HASH = 'a'.repeat(64);
// Strings that must never leave the transcript: file content, a path, names of a tool, a skill and an MCP server
const SECRET_CONTENT = 'CONTENT-MARKER-do-not-send';
const SECRET_PATH = '/home/zed/private-marker/CLAUDE.md';
const NAMES = ['tool-name-marker', 'skill-name-marker', 'mcp-server-marker'];

const tempRoots = [];
after(() => { for (const d of tempRoots) fs.rmSync(d, { recursive: true, force: true }); });
let seq = 0;
const id = () => `msg_${++seq}`;

const shape = { type: 'api-request-shape', sessionId: SID, shapeHash: HASH, shape: { system: [{ type: 'text', text: 'x'.repeat(100) }, { type: 'text', text: 'y'.repeat(50) }],
  tools: [{ name: NAMES[0], description: 'd', input_schema: { type: 'object' } }, { name: 'second', description: 'd', input_schema: { type: 'object' } }] } };
const request = (hash = HASH) => ({ type: 'api-request', sessionId: SID, shapeHash: hash, querySource: 'repl_main_thread' });
const attach = (attachment) => ({ type: 'attachment', sessionId: SID, attachment });
const user = (promptId, extra = {}) => ({ type: 'user', sessionId: SID, promptId, origin: { kind: 'human' }, message: { role: 'user', content: 'neutral request' }, ...extra });
const toolResult = (promptId) => ({ type: 'user', sessionId: SID, promptId, message: { role: 'user', content: [{ type: 'tool_result', tool_use_id: 't1', content: 'ok' }] } });
const reply = (usage, extra = {}) => ({ type: 'assistant', sessionId: SID, message: { id: id(), role: 'assistant', model: 'm', content: [{ type: 'text', text: 'ok' }], usage }, ...extra });
const usage = (input, read, created, thinking) => ({ input_tokens: input, output_tokens: 5, cache_read_input_tokens: read, cache_creation_input_tokens: created,
  ...(thinking === undefined ? {} : { output_tokens_details: { thinking_tokens: thinking } }) });

const startup = [
  attach({ type: 'instructions', files: [{ path: SECRET_PATH, type: 'Project', content: SECRET_CONTENT }, { path: SECRET_PATH, type: 'AutoMem', content: 'abc' }, { path: SECRET_PATH, type: 'Brand-new', content: 'zz' }] }),
  attach({ type: 'skill_listing', content: `${NAMES[1]} ${SECRET_CONTENT}`, skillCount: 2, isInitial: true, names: [NAMES[1], 'second-skill'] }),
  attach({ type: 'agent_listing_delta', addedLines: ['aaaa', 'bb'], addedTypes: ['t1', 't2'], isInitial: true }),
  attach({ type: 'mcp_instructions_delta', addedNames: [NAMES[2]], addedBlocks: ['mmmmm'] }),
  attach({ type: 'deferred_tools_delta', addedNames: ['a', 'bb', 'ccc'], addedLines: ['a', 'bb', 'ccc'], removedNames: ['a'] }),
  attach({ type: 'hook_additional_context', content: ['hhhh'], hookEvent: 'PreToolUse' }),
  attach({ type: 'hook_success', hookEvent: 'SessionStart', content: 'ssss' }),
  attach({ type: 'hook_success', hookEvent: 'PostToolUse', content: '', stdout: 'not-shown-to-the-model' }),
  attach({ type: 'hook_blocking_error', hookEvent: 'Stop', blockingError: { blockingError: 'bbbbbb', command: 'cmd-marker' } }),
  attach({ type: 'prompt_snapshot', systemPrompt: ['p'.repeat(500)] }),
  attach({ type: 'date', date: '2026-01-01' }),
];
const firstPrompt = (usageRow) => [shape, user(P1), request(), ...startup, reply(usageRow), toolResult(P1), request(), reply(usage(1, 9000, 10))];

function setup(entries) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-transcript-context-'));
  tempRoots.push(root);
  const transcript = path.join(root, 'session.jsonl');
  const write = (list) => fs.writeFileSync(transcript, list.map((e) => (typeof e === 'string' ? e : JSON.stringify(e)) + '\n').join(''));
  write(entries);
  return { root, transcript, write, read: (offsets, contextState) => readTranscriptDelta(transcript, offsets, { contextState, projectDir: root }) };
}

describe('prompt context structure', () => {
  it('one entry per prompt at its first assistant message: real total and the category sizes', () => {
    const t = setup(firstPrompt(usage(2, 31596, 43368, 7)));
    const out = t.read();
    assert.strictEqual(out.promptContexts.length, 1);
    const [ctx] = out.promptContexts;
    assert.strictEqual(ctx.prompt_id, P1);
    assert.deepStrictEqual([ctx.total_tokens, ctx.cache_read_tokens, ctx.cache_creation_tokens], [74966, 31596, 43368]);
    assert.deepStrictEqual([ctx.system_chars, ctx.tools_count], [150, 2]);
    assert.strictEqual(ctx.tools_chars, JSON.stringify(shape.shape.tools).length);
    assert.deepStrictEqual(ctx.instruction_files, { Project: 1, AutoMem: 1, Other: 1 });
    assert.deepStrictEqual([ctx.instructions_chars, ctx.skills_count, ctx.skills_chars, ctx.agents_chars, ctx.mcp_chars, ctx.deferred_tools_count],
      [SECRET_CONTENT.length + 5, 2, NAMES[1].length + 1 + SECRET_CONTENT.length, 'aaaa'.length + 'bb'.length + 2, 5 + 1, 2]);
    assert.strictEqual(ctx.deferred_tools_chars, 2 + 3 + 4 - 2);
    // additional context, hook_success `content` (not `stdout`), and a blocking Stop hook's reason
    assert.strictEqual(ctx.hook_context_chars, 'hhhh'.length + 1 + 'ssss'.length + 'bbbbbb'.length);
    assert.strictEqual(ctx.other_attachment_chars, JSON.stringify({ type: 'date', date: '2026-01-01' }).length);
    assert.strictEqual(ctx.context_status, 'ok');
  });

  it('the second prompt gets its own entry with the sums so far; later messages of a prompt add none', () => {
    const t = setup([...firstPrompt(usage(2, 100, 200)), user(P2), request(), attach({ type: 'hook_additional_context', content: ['more'] }), reply(usage(3, 400, 5)), reply(usage(3, 400, 5))]);
    const [a, b] = t.read().promptContexts;
    assert.deepStrictEqual([a.prompt_id, a.total_tokens, b.prompt_id, b.total_tokens], [P1, 302, P2, 408]);
    assert.strictEqual(b.hook_context_chars, a.hook_context_chars + 5);
    assert.strictEqual(b.instructions_chars, a.instructions_chars);
  });

  it('a compaction starts the attachment sums over; a non-initial listing adds to the earlier one', () => {
    const t = setup([...firstPrompt(usage(1, 1, 1)), { type: 'system', subtype: 'compact_boundary', sessionId: SID }, user(P2), request(),
      attach({ type: 'skill_listing', content: 'abc', skillCount: 1, names: ['s1'], isInitial: true }), attach({ type: 'skill_listing', content: 'de', skillCount: 2, names: ['s2', 's3'], isInitial: false }),
      reply(usage(1, 1, 1))]);
    const [, after2] = t.read().promptContexts;
    assert.deepStrictEqual([after2.skills_chars, after2.skills_count, after2.instructions_chars, after2.mcp_chars, after2.instruction_files], [5, 3, 0, 0, {}]);
  });

  it('what is in context now: removals subtract and a re-sent listing replaces what it repeats', () => {
    const lists = [
      attach({ type: 'mcp_instructions_delta', addedNames: ['m1', 'm2'], addedBlocks: ['aaaa', 'bbbbbb'], removedNames: [] }),
      attach({ type: 'instructions', files: [{ path: '/a', type: 'Project', content: 'x'.repeat(10) }, { path: '/b', type: 'Project', content: 'y'.repeat(20) }] }),
      attach({ type: 'skill_listing', content: 'x'.repeat(30), names: ['s1', 's2', 's3'], isInitial: true }),
      attach({ type: 'agent_listing_delta', addedTypes: ['a1', 'a2'], addedLines: ['aa', 'bbb'], removedTypes: [], isInitial: true }),
    ];
    const resent = [
      attach({ type: 'mcp_instructions_delta', addedNames: ['m1'], addedBlocks: ['aaaa'], removedNames: ['m2'] }),
      attach({ type: 'instructions', files: [{ path: '/a', type: 'Project', content: 'x'.repeat(10) }, { path: '/b', type: 'Project', content: 'y'.repeat(20) }, { path: '/c', type: 'User', content: 'z' }] }),
      attach({ type: 'skill_listing', content: 'x'.repeat(20), names: ['s2', 's3'], isInitial: false }),
      attach({ type: 'agent_listing_delta', addedTypes: [], addedLines: [], removedTypes: ['a1'], isInitial: false }),
    ];
    const ctx = (entries) => setup([user(P1), request(), ...entries, reply(usage(1, 1, 1)), shape]).read().promptContexts[0];
    const before = ctx(lists);
    assert.deepStrictEqual([before.mcp_chars, before.instructions_chars, before.skills_count, before.skills_chars, before.agents_chars], [5 + 7, 30, 3, 30, 3 + 4]);
    const after = ctx([...lists, ...resent]);
    assert.deepStrictEqual([after.mcp_chars, after.instruction_files, after.instructions_chars, after.skills_count, after.skills_chars, after.agents_chars],
      [5, { Project: 2, User: 1 }, 31, 3, 10 + 10 + 10, 4]);
  });

  it('the maps survive a resume: a startup set re-sent in the next read is not counted twice', () => {
    const startupSet = [attach({ type: 'instructions', files: [{ path: '/a', type: 'Project', content: 'x'.repeat(10) }] }), attach({ type: 'mcp_instructions_delta', addedNames: ['m1'], addedBlocks: ['aaaa'] })];
    const t = setup([user(P1), request(), ...startupSet, reply(usage(1, 1, 1))]);
    const first = t.read();
    t.write([user(P1), request(), ...startupSet, reply(usage(1, 1, 1)), user(P2), request(), ...startupSet, reply(usage(1, 1, 1))]);
    const second = t.read(first.offsets, JSON.parse(JSON.stringify(first.contextState)));
    assert.deepStrictEqual([second.promptContexts[0].instructions_chars, second.promptContexts[0].mcp_chars, second.promptContexts[0].instruction_files], [10, 5, { Project: 1 }]);
    assert.ok(!JSON.stringify(first.contextState).includes('/a'), 'paths stay out of the saved state');
  });

  it('status: partial without any attachment, unavailable without a request shape; neither throws', () => {
    const partial = setup([shape, user(P1), request(), reply(usage(1, 2, 3))]).read();
    assert.strictEqual(partial.promptContexts[0].context_status, 'partial');
    assert.strictEqual(partial.promptContexts[0].total_tokens, 6);
    const none = setup([user(P1), request('f'.repeat(64)), ...startup, reply(usage(1, 2, 3))]).read();
    const [ctx] = none.promptContexts;
    assert.strictEqual(ctx.context_status, 'unavailable');
    assert.strictEqual('system_chars' in ctx, false);
    assert.strictEqual(none.status, 'ok');
  });

  it('malformed records are ignored', () => {
    const t = setup([{ type: 'api-request-shape', shapeHash: HASH, shape: 'x' }, attach(null), attach({ type: 'instructions', files: 'no' }), attach({ type: 'skill_listing', skillCount: -4 }),
      user(P1), request(), reply(usage(1, 2, 3))]);
    const [ctx] = t.read().promptContexts;
    assert.deepStrictEqual([ctx.skills_count, ctx.instructions_chars, ctx.total_tokens], [0, 0, 6]);
  });

  it('resumes mid-file from the saved state', () => {
    const all = firstPrompt(usage(2, 100, 200));
    const t = setup(all.slice(0, 5));
    const first = t.read();
    assert.deepStrictEqual(first.promptContexts, []);
    t.write([...all, user(P2), request(), reply(usage(1, 1, 1))]);
    const second = t.read(first.offsets, JSON.parse(JSON.stringify(first.contextState)));
    const whole = setup([...all, user(P2), request(), reply(usage(1, 1, 1))]).read();
    assert.deepStrictEqual(second.promptContexts, whole.promptContexts);
    assert.strictEqual(second.promptContexts.length, 2);
  });

  it('a prompt already answered is not recorded again after a resume', () => {
    const t = setup(firstPrompt(usage(1, 2, 3)));
    const first = t.read();
    t.write([...firstPrompt(usage(1, 2, 3)), toolResult(P1), request(), reply(usage(1, 2, 3))]);
    assert.deepStrictEqual(t.read(first.offsets, first.contextState).promptContexts, []);
  });

  it('task notifications, meta lines and subagent files make no entry', () => {
    const t = setup([shape, user(P1, { origin: { kind: 'task-notification' } }), user(P2, { isMeta: true }), request(), ...startup, reply(usage(1, 2, 3))]);
    assert.deepStrictEqual(t.read().promptContexts, []);
    const sub = setup(firstPrompt(usage(1, 2, 3)));
    const dir = path.join(sub.root, 'session', 'subagents');
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, 'agent-x.jsonl'), [user('sub-1'), reply(usage(9, 9, 9))].map((e) => JSON.stringify(e)).join('\n') + '\n');
    assert.deepStrictEqual(sub.read().promptContexts.map((c) => c.prompt_id), [P1]);
  });

  it('the output holds no content, path or name from the transcript', () => {
    const out = setup(firstPrompt(usage(2, 3, 4))).read();
    const sent = JSON.stringify({ promptContexts: out.promptContexts, contextState: out.contextState });
    for (const secret of [SECRET_CONTENT, SECRET_PATH, 'private-marker', ...NAMES, 'Brand-new']) assert.ok(!sent.includes(secret), `${secret} leaked`);
  });

  it('api-request-blob lines are skipped without being parsed', () => {
    const t = setup([shape, user(P1), '{"type":"api-request-blob","body":"{not json', request(), reply(usage(1, 2, 3))]);
    const out = t.read();
    assert.strictEqual(out.status, 'ok');
    assert.strictEqual(out.promptContexts.length, 1);
  });
});

describe('thinking tokens', () => {
  it('are copied to the usage row when Claude Code writes them, and absent otherwise', () => {
    const t = setup([user(P1), reply(usage(1, 2, 3, 57)), user(P2), reply(usage(1, 2, 3)), reply({ ...usage(1, 2, 3), output_tokens_details: { thinking_tokens: -1 } })]);
    const rows = t.read().usage;
    assert.strictEqual(rows[0].thinking_tokens, 57);
    assert.strictEqual('thinking_tokens' in rows[1], false);
    assert.strictEqual('thinking_tokens' in rows[2], false);
  });

  it('a zero is kept as zero', () => {
    assert.strictEqual(setup([user(P1), reply(usage(1, 2, 3, 0))]).read().usage[0].thinking_tokens, 0);
  });
});

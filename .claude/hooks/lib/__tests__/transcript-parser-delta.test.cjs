'use strict';

const { describe, it, mock } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { readTranscriptDelta } = require('../transcript-parser.cjs');

const FIXTURES = path.join(__dirname, 'fixtures', 'telemetry-transcripts');
const tmp = () => fs.mkdtempSync(path.join(os.tmpdir(), 'adf-delta-'));
const byId = (list, key, id) => list.find((e) => e[key] === id);

/** Copy the main fixture (and its subagent folder) into a temp dir. */
function copyFixture() {
  const dir = tmp();
  fs.cpSync(FIXTURES, dir, { recursive: true });
  return path.join(dir, 'main.jsonl');
}

describe('readTranscriptDelta', () => {
  it('reads one usage entry per message id, from the main file and the subagent files', () => {
    const r = readTranscriptDelta(path.join(FIXTURES, 'main.jsonl'));
    assert.strictEqual(r.status, 'ok');
    assert.deepStrictEqual(r.usage.map((u) => u.message_id).sort(), [
      'msg_01FIXTUREAAAAAAAAAAAAAAA', 'msg_01FIXTUREBBBBBBBBBBBBBBB', 'msg_01FIXTURECCCCCCCCCCCCCCC', 'msg_01FIXTUREDDDDDDDDDDDDDDD',
    ]);
    assert.deepStrictEqual(byId(r.usage, 'message_id', 'msg_01FIXTUREAAAAAAAAAAAAAAA'), {
      message_id: 'msg_01FIXTUREAAAAAAAAAAAAAAA', model: 'claude-haiku-5-5',
      input_tokens: 2, output_tokens: 141, cache_creation_input_tokens: 35554, cache_read_input_tokens: 12260,
      prompt_id: '00000000-0000-4000-8000-0000000000a1', thread: 'main',
    });
    assert.strictEqual(r.version, '2.1.332');
    assert.strictEqual(r.tail, false);
  });

  it('extracts tool names, skill, subagent_type and is_error, subagent tools included', () => {
    const r = readTranscriptDelta(path.join(FIXTURES, 'main.jsonl'));
    assert.deepStrictEqual(byId(r.tools, 'tool_use_id', 'toolu_01FIXTURESKILL0000000000'),
      { tool_use_id: 'toolu_01FIXTURESKILL0000000000', tool: 'Skill', is_error: false, skill: 'adf-docs-seeker' });
    assert.deepStrictEqual(byId(r.tools, 'tool_use_id', 'toolu_01FIXTUREAGENT0000000000'),
      { tool_use_id: 'toolu_01FIXTUREAGENT0000000000', tool: 'Agent', is_error: false, subagent_type: 'general-purpose' });
    assert.strictEqual(byId(r.tools, 'tool_use_id', 'toolu_01FIXTUREREAD0000000000000').is_error, true);
    assert.strictEqual(byId(r.tools, 'tool_use_id', 'toolu_01FIXTUREBASH00000000000').is_error, true);
    assert.strictEqual(r.tools.length, 5);
    for (const t of r.tools) assert.deepStrictEqual(Object.keys(t).filter((k) => !['tool_use_id', 'tool', 'skill', 'subagent_type', 'is_error'].includes(k)), []);
  });

  it('rebuilds PR links from a parsed match and drops other URLs', () => {
    const r = readTranscriptDelta(path.join(FIXTURES, 'main.jsonl'));
    assert.deepStrictEqual(r.prLinks, ['https://github.com/example-org/example-repo/pull/42']);
  });

  it('keeps GitLab merge requests under subgroups, with or without the `-/`, and still drops what is not a PR link', () => {
    const file = path.join(tmp(), 'prs.jsonl');
    const lines = [
      { type: 'assistant', sessionId: 's', message: { id: 'm1', role: 'assistant', model: 'm', usage: { input_tokens: 1, output_tokens: 1 }, content: [{ type: 'tool_use', id: 't1', name: 'Bash', input: {} }] } },
      { type: 'user', sessionId: 's', message: { role: 'user', content: [{ type: 'tool_result', tool_use_id: 't1', content: [
        'https://GitLab.com/group/sub/project/-/merge_requests/12 https://gitlab.com/group/sub/deeper/project/merge_requests/13',
        'https://github.com/org/repo/pull/7 https://github.com/org/repo/issues/9 https://gitlab.com/solo/merge_requests/4',
      ].join('\n') }] } },
    ];
    fs.writeFileSync(file, lines.map((l) => `${JSON.stringify(l)}\n`).join(''));
    assert.deepStrictEqual(readTranscriptDelta(file).prLinks.sort(), [
      'https://github.com/org/repo/pull/7',
      'https://gitlab.com/group/sub/deeper/project/merge_requests/13',
      'https://gitlab.com/group/sub/project/merge_requests/12',
    ]);
  });

  it('reads a large transcript in slices that end on a line boundary and add up to one whole read', () => {
    const file = path.join(tmp(), 'big.jsonl');
    const entry = (n) => ({ type: 'assistant', sessionId: 's', message: { id: `msg_${n}`, role: 'assistant', model: 'm', content: [{ type: 'text', text: 'x'.repeat(n === 7 ? 900 : 40) }], usage: { input_tokens: n, output_tokens: 1 } } });
    fs.writeFileSync(file, Array.from({ length: 20 }, (_, i) => `${JSON.stringify(entry(i + 1))}\n`).join(''));
    const whole = readTranscriptDelta(file);
    const ids = [];
    let offsets = {};
    let steps = 0;
    for (;;) {
      const r = readTranscriptDelta(file, offsets, { maxReadBytes: 400 });
      steps += 1;
      // a slice that stops early is still 'ok' (the rest is read by the next call, and `more` says so); it never cuts a line
      assert.strictEqual(r.status, 'ok', 'a slice never cuts a line and an unread rest is not a token gap');
      ids.push(...r.usage.map((u) => u.message_id));
      if (r.offsets.main === offsets.main) break;
      offsets = r.offsets;
    }
    assert.ok(steps > 3, 'the file took several slices');
    assert.deepStrictEqual(ids, whole.usage.map((u) => u.message_id));
    assert.strictEqual(offsets.main, fs.statSync(file).size);
  });

  it('a main slice that stops early reports more, not partial, and leaves the agent files for later, so a spawn past the slice still reaches its subagent', () => {
    const root = tmp();
    const file = path.join(root, 'big.jsonl');
    const fill = (n) => ({ type: 'assistant', sessionId: 's', message: { id: `msg_fill_${n}`, role: 'assistant', model: 'm', content: [{ type: 'text', text: 'x'.repeat(60) }], usage: { input_tokens: 1, output_tokens: 1 } } });
    const spawn = { type: 'assistant', sessionId: 's', message: { id: 'msg_spawn', role: 'assistant', model: 'm', usage: { input_tokens: 1, output_tokens: 1 },
      content: [{ type: 'tool_use', id: 'toolu_AG', name: 'Agent', input: { subagent_type: 'general-purpose', prompt: 'p' } }] } };
    const rows = [...Array.from({ length: 12 }, (_, i) => fill(i)), { type: 'user', sessionId: 's', promptId: 'prompt-1', origin: { kind: 'human' }, message: { role: 'user', content: 'go' } }, spawn];
    fs.writeFileSync(file, rows.map((r) => `${JSON.stringify(r)}\n`).join(''));
    const dir = path.join(root, 'big', 'subagents');
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, 'agent-a1.jsonl'), `${JSON.stringify({ type: 'assistant', sessionId: 's', message: { id: 'msg_sub', role: 'assistant', model: 'm', usage: { input_tokens: 2, output_tokens: 2 }, content: [] } })}\n`);
    fs.writeFileSync(path.join(dir, 'agent-a1.meta.json'), JSON.stringify({ agentType: 'general-purpose', toolUseId: 'toolu_AG' }));
    let offsets = {};
    let skillState;
    let sawPartial = false;
    const subRows = [];
    for (let i = 0; i < 40; i += 1) {
      const r = readTranscriptDelta(file, offsets, { maxReadBytes: 500, skillState });
      if (r.more) { assert.strictEqual(r.status, 'ok', 'an unread rest is read later, not a token gap'); sawPartial = true; assert.strictEqual(r.offsets['agent-a1.jsonl'], undefined, 'agent files wait for main'); }
      subRows.push(...r.usage.filter((u) => u.thread === 'subagent'));
      offsets = r.offsets; skillState = r.skillState;
      if (!r.more) break;
    }
    assert.ok(sawPartial);
    assert.deepStrictEqual(subRows.map((u) => [u.message_id, u.prompt_id]), [['msg_sub', 'prompt-1']], 'the subagent keeps the prompt of the spawning line');
  });

  it('a line longer than the byte budget is read once, not again for every slice it needs', () => {
    const root = tmp();
    const file = path.join(root, 'long.jsonl');
    const line = JSON.stringify({ type: 'assistant', sessionId: 's', message: { id: 'msg_long', role: 'assistant', model: 'm', usage: { input_tokens: 1, output_tokens: 1 }, content: [{ type: 'text', text: 'x'.repeat(3 * 1024 * 1024) }] } });
    fs.writeFileSync(file, `${line}\n${JSON.stringify({ type: 'user', sessionId: 's', message: { role: 'user', content: 'next' } })}\n`);
    const real = fs.readSync;
    let bytes = 0;
    let reads = 0;
    const spy = mock.method(fs, 'readSync', (...args) => { const n = real(...args); bytes += n; reads += 1; return n; });
    let r;
    try { r = readTranscriptDelta(file, {}, { maxReadBytes: 1024 }); } finally { spy.mock.restore(); }
    assert.deepStrictEqual(r.usage.map((u) => u.message_id), ['msg_long']);
    assert.ok(r.offsets.main >= line.length + 1, 'the whole line was taken');
    assert.ok(bytes <= 2 * (line.length + 1), `bytes read ${bytes} for a line of ${line.length}`);
    assert.ok(reads < 64, `${reads} reads: chunks grow instead of staying at the budget`);
  });

  it('a spawn waiting for its subagent file is kept past the spawn limit until the file is read', () => {
    const root = tmp();
    const file = path.join(root, 'spawns.jsonl');
    const rows = [{ type: 'user', sessionId: 's', promptId: 'prompt-1', origin: { kind: 'human' }, message: { role: 'user', content: 'go' } }];
    for (let i = 0; i < 70; i += 1) {
      rows.push({ type: 'assistant', sessionId: 's', message: { id: `msg_spawn_${i}`, role: 'assistant', model: 'm', usage: { input_tokens: 1, output_tokens: 1 },
        content: [{ type: 'tool_use', id: `toolu_AG${i}`, name: 'Agent', input: { subagent_type: 'general-purpose', prompt: 'p' } }] } });
    }
    fs.writeFileSync(file, rows.map((r) => `${JSON.stringify(r)}\n`).join(''));
    const dir = path.join(root, 'spawns', 'subagents');
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, 'agent-a1.jsonl'), `${JSON.stringify({ type: 'assistant', sessionId: 's', message: { id: 'msg_sub', role: 'assistant', model: 'm', usage: { input_tokens: 2, output_tokens: 2 }, content: [] } })}\n`);
    fs.writeFileSync(path.join(dir, 'agent-a1.meta.json'), JSON.stringify({ agentType: 'general-purpose', toolUseId: 'toolu_AG0' }));
    let offsets = {};
    let skillState;
    let requestState;
    let steps = 0;
    const subRows = [];
    for (; steps < 60; steps += 1) {
      const r = readTranscriptDelta(file, offsets, { maxReadBytes: 3000, skillState, requestState });
      subRows.push(...r.usage.filter((u) => u.thread === 'subagent'));
      offsets = r.offsets; skillState = r.skillState; requestState = r.requestState;
      if (r.more) assert.ok(Object.keys(skillState.spawnPrompts).length >= 1);
      else break;
    }
    assert.ok(steps >= 3, 'main needed several slices');
    assert.deepStrictEqual(subRows.map((u) => [u.message_id, u.prompt_id]), [['msg_sub', 'prompt-1']], 'the oldest spawn still gives the subagent its prompt');
    assert.ok(Object.keys(skillState.spawnPrompts).length <= 50, 'once everything is read the map is bounded again');
  });

  it('a total byte budget spreads over main and the agent files', () => {
    const file = copyFixture();
    const whole = readTranscriptDelta(file);
    const small = readTranscriptDelta(file, {}, { maxTotalBytes: 200 });
    assert.strictEqual(small.more, true);
    assert.strictEqual(small.status, 'ok', 'an unread rest is read by the next step, not a token gap');
    assert.ok(small.usage.length < whole.usage.length);
    const rest = readTranscriptDelta(file, small.offsets);
    assert.deepStrictEqual([...small.usage, ...rest.usage].map((u) => u.message_id).sort(), whole.usage.map((u) => u.message_id).sort());
  });

  it('the byte budget is shared: files after the one that used it up are left for the next step', () => {
    const root = tmp();
    const file = path.join(root, 's.jsonl');
    const row = (id) => `${JSON.stringify({ type: 'assistant', sessionId: 's', message: { id, role: 'assistant', model: 'm', content: [{ type: 'text', text: 'x'.repeat(100) }], usage: { input_tokens: 1, output_tokens: 1 } } })}\n`;
    fs.writeFileSync(file, row('msg_m1'));
    const dir = path.join(root, 's', 'subagents');
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, 'agent-a1.jsonl'), row('msg_a1'));
    fs.writeFileSync(path.join(dir, 'agent-a2.jsonl'), row('msg_a2'));
    const size = fs.statSync(file).size;
    const first = readTranscriptDelta(file, {}, { maxTotalBytes: size * 2 });
    assert.deepStrictEqual(first.usage.map((u) => u.message_id).sort(), ['msg_a1', 'msg_m1']);
    assert.strictEqual(first.more, true);
    assert.strictEqual(first.offsets['agent-a2.jsonl'], undefined);
    const second = readTranscriptDelta(file, first.offsets, { maxTotalBytes: size * 2 });
    assert.deepStrictEqual(second.usage.map((u) => u.message_id), ['msg_a2']);
    assert.strictEqual(second.more, false);
  });

  it('does not open an agent file that has not grown, and forgets the offsets of agent files that are gone', () => {
    const file = copyFixture();
    const first = readTranscriptDelta(file);
    const agentKeys = Object.keys(first.offsets).filter((k) => k !== 'main');
    assert.ok(agentKeys.length > 0);
    const calls = [];
    const real = fs.openSync;
    const open = mock.method(fs, 'openSync', (f, ...rest) => { calls.push(String(f)); return real(f, ...rest); });
    try { readTranscriptDelta(file, first.offsets); } finally { open.mock.restore(); }
    assert.deepStrictEqual(calls.filter((f) => /agent-/.test(f)), [], 'unchanged agent files are not opened');
    const stale = { ...first.offsets, 'agent-gone.jsonl': 99 };
    assert.deepStrictEqual(Object.keys(readTranscriptDelta(file, stale).offsets).sort(), Object.keys(first.offsets).sort());
    fs.appendFileSync(path.join(path.dirname(file), path.basename(file, '.jsonl'), 'subagents', agentKeys[0]), `${JSON.stringify({ type: 'assistant', sessionId: 's', message: { id: 'msg_new', role: 'assistant', model: 'm', content: [], usage: { input_tokens: 1, output_tokens: 1 } } })}\n`);
    assert.deepStrictEqual(readTranscriptDelta(file, first.offsets).usage.map((u) => u.message_id), ['msg_new'], 'a file that grew is read from its offset');
  });

  it('requiring the transcript parser loads no telemetry module until readTranscriptDelta is called', () => {
    const script = `const p = require(${JSON.stringify(path.join(__dirname, '..', 'transcript-parser.cjs'))});
      const loaded = () => Object.keys(require.cache).filter((f) => /transcript-(delta|context|request-facts|skill-starts)/.test(f)).length;
      const before = loaded(); p.readTranscriptDelta('/no/such/file.jsonl'); console.log(JSON.stringify([before, loaded() > 0]));`;
    const out = require('node:child_process').spawnSync(process.execPath, ['-e', script], { encoding: 'utf8' });
    assert.deepStrictEqual(JSON.parse(out.stdout), [0, true], out.stderr);
  });

  it('skips lines copied by a fork (requestSessionId differs from sessionId)', () => {
    const r = readTranscriptDelta(path.join(FIXTURES, 'fork.jsonl'));
    assert.deepStrictEqual(r.usage.map((u) => u.message_id), ['msg_01FIXTUREEEEEEEEEEEEEEEE']);
  });

  it('advances the offset only to the last complete line and reads a trailing partial line whole next time', () => {
    const file = copyFixture();
    const full = fs.readFileSync(file);
    const lastStart = full.lastIndexOf('\n', full.length - 2) + 1;
    fs.writeFileSync(file, full.subarray(0, lastStart + 20)); // last line is partial
    const first = readTranscriptDelta(file);
    assert.strictEqual(first.offsets.main, lastStart);
    assert.strictEqual(first.tail, true);
    assert.strictEqual(byId(first.tools, 'tool_use_id', 'toolu_01FIXTUREREAD0000000000000').is_error, false, 'result line not read yet');
    fs.writeFileSync(file, full);
    const second = readTranscriptDelta(file, first.offsets);
    assert.strictEqual(second.offsets.main, full.length);
    assert.strictEqual(second.tail, false);
  });

  it('a second call at the end offsets yields nothing new', () => {
    const file = copyFixture();
    const first = readTranscriptDelta(file);
    const again = readTranscriptDelta(file, first.offsets);
    assert.deepStrictEqual([again.usage, again.tools, again.prLinks], [[], [], []]);
    assert.strictEqual(again.status, 'ok');
  });

  it('reads only what a subagent file gained since its own offset', () => {
    const file = copyFixture();
    const first = readTranscriptDelta(file);
    const subFile = path.join(path.dirname(file), 'main', 'subagents', 'agent-a0000000000000001.jsonl');
    const line = { type: 'assistant', sessionId: '11111111-1111-4111-8111-111111111111', message: { id: 'msg_01FIXTURENEWAAAAAAAAAAAA', model: 'm', content: [], usage: { input_tokens: 1, output_tokens: 2 } } };
    fs.appendFileSync(subFile, `${JSON.stringify(line)}\n`);
    const next = readTranscriptDelta(file, first.offsets);
    assert.deepStrictEqual(next.usage.map((u) => u.message_id), ['msg_01FIXTURENEWAAAAAAAAAAAA']);
    assert.strictEqual(next.usage[0].cache_read_input_tokens, 0);
  });

  it('a message line without usage gives status partial', () => {
    const dir = tmp();
    const file = path.join(dir, 't.jsonl');
    fs.writeFileSync(file, `${JSON.stringify({ type: 'assistant', message: { id: 'msg_x', content: [] } })}\n${JSON.stringify({ type: 'assistant', message: { id: 'msg_y', content: [], usage: { input_tokens: 1 } } })}\n`);
    const r = readTranscriptDelta(file);
    assert.strictEqual(r.status, 'partial');
    assert.deepStrictEqual(r.usage.map((u) => u.message_id), ['msg_y']);
  });

  it('garbage gives status unavailable, a missing file too, and neither throws', () => {
    const dir = tmp();
    const file = path.join(dir, 't.jsonl');
    fs.writeFileSync(file, 'not json\n{broken\n');
    const garbage = readTranscriptDelta(file);
    assert.strictEqual(garbage.status, 'unavailable');
    assert.deepStrictEqual(garbage.usage, []);
    assert.strictEqual(readTranscriptDelta(path.join(dir, 'missing.jsonl')).status, 'unavailable');
    assert.strictEqual(readTranscriptDelta(undefined).status, 'unavailable');
  });

  it('some bad lines among good ones give partial, and the good ones still count', () => {
    const dir = tmp();
    const file = path.join(dir, 't.jsonl');
    const good = { type: 'assistant', message: { id: 'msg_z', model: 'm', content: [], usage: { input_tokens: 1, output_tokens: 1 } } };
    fs.writeFileSync(file, `junk\n${JSON.stringify(good)}\n`);
    const r = readTranscriptDelta(file);
    assert.strictEqual(r.status, 'partial');
    assert.strictEqual(r.usage.length, 1);
  });

  it('an offset beyond the file size restarts at 0 (rotated file)', () => {
    const file = copyFixture();
    const r = readTranscriptDelta(file, { main: 10 ** 9 });
    assert.strictEqual(r.usage.length, 4);
    assert.strictEqual(r.offsets.main, fs.statSync(file).size);
  });

  it('counts a message once even when the same id repeats across lines of one read', () => {
    const r = readTranscriptDelta(path.join(FIXTURES, 'main.jsonl'));
    assert.strictEqual(r.usage.filter((u) => u.message_id === 'msg_01FIXTUREAAAAAAAAAAAAAAA').length, 1);
  });
});

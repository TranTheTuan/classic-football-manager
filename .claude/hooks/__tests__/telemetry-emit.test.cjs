'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { setup } = require('../lib/__tests__/fixtures/telemetry-transcripts/hook-harness.cjs');

const FIXTURES = path.join(__dirname, '..', 'lib', '__tests__', 'fixtures', 'telemetry-transcripts');
const HOOK = 'telemetry-emit.cjs';
const SID = '11111111-1111-4111-8111-111111111111';
// Built at run time so no secret-looking literal sits in the repository
const FAKE_TOKEN = ['gh', 'p_', 'a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8'].join('');

/** A project plus a copy of the main transcript fixture (and its subagent folder). */
function withTranscript(opts) {
  const t = setup(opts);
  const dir = path.join(t.root, 'claude-projects');
  fs.cpSync(FIXTURES, dir, { recursive: true });
  const transcript = path.join(dir, 'main.jsonl');
  const payload = (event, extra = {}) => ({ session_id: SID, hook_event_name: event, transcript_path: transcript, ...extra });
  return { ...t, transcript, payload, byName: (name) => t.events().filter((e) => e['event.name'] === name) };
}

/** Hold the per-session lock as a live process (this test process) whose file is `ageMs` old. */
function holdLock(t, ageMs) {
  const dir = path.join(t.dirs.spool, 'lock');
  fs.mkdirSync(dir, { recursive: true });
  const file = path.join(dir, `${SID}.lock`);
  fs.writeFileSync(file, String(process.pid));
  const when = new Date(Date.now() - ageMs);
  fs.utimesSync(file, when, when);
  return file;
}

describe('telemetry-emit session lock', () => {
  // the wait for a held lock is cut short for the test; nothing below asserts on elapsed time
  const SHORT = { ADF_TELEMETRY_LOCK_TIMEOUT_MS: '0' };

  it('Stop records nothing while the session lock is held: no empty unavailable turn.stop', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    const file = holdLock(t, 0);
    t.run(HOOK, t.payload('Stop'), SHORT);
    assert.deepStrictEqual(t.byName('turn.stop'), []);
    assert.deepStrictEqual(t.state(SID).offsets, {});
    fs.unlinkSync(file);
    t.run(HOOK, t.payload('Stop'));
    assert.ok(t.byName('turn.stop').length >= 1, 'the next Stop reads the lines the locked one skipped');
  });

  it('a lock whose holder is still running is not cleared as stale however long the read takes', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    const file = holdLock(t, 60 * 1000);
    t.run(HOOK, t.payload('Stop'), SHORT);
    assert.ok(fs.existsSync(file), 'the live holder keeps its lock');
    assert.deepStrictEqual(t.byName('turn.stop'), []);
  });

  it('SessionStart that cannot take the lock leaves an existing state alone, and still creates a missing one', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    t.run(HOOK, t.payload('Stop'));
    const before = t.state(SID);
    assert.ok(Object.keys(before.offsets).length > 0);
    const file = holdLock(t, 0);
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }), SHORT);
    assert.deepStrictEqual(t.state(SID), before, 'offsets, sent list and skill state survive');
    assert.strictEqual(t.byName('session.start').length, 2, 'the event is still recorded');
    fs.unlinkSync(file);
    const other = '55555555-5555-4555-8555-555555555555';
    fs.writeFileSync(path.join(t.dirs.spool, 'lock', `${other}.lock`), String(process.pid));
    t.run(HOOK, { ...t.payload('SessionStart', { source: 'startup' }), session_id: other }, SHORT);
    assert.ok(t.state(other), 'a session without a state gets one');
  });

  describe('a resume that cannot take the lock', () => {
    const OLD_HEAD = 'a'.repeat(40);
    const LINK = 'https://github.com/o/r/pull/1';
    const pendingFile = (t) => path.join(t.dirs.spool, 'state', `${SID}.segment.json`);
    const stateFile = (t) => path.join(t.dirs.spool, 'state', `${SID}.json`);
    /** A session with offsets, an old segment and a PR link, then a resume that finds the lock held. */
    function lockedResume() {
      const t = withTranscript();
      t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
      t.run(HOOK, t.payload('Stop'));
      const old = JSON.parse(fs.readFileSync(stateFile(t), 'utf8'));
      fs.writeFileSync(stateFile(t), JSON.stringify({ ...old, started_at: 1000, start_head: OLD_HEAD, pr_links: [LINK], skill_state: { sent: ['toolu_x'] } }));
      const before = fs.readFileSync(stateFile(t), 'utf8');
      const lock = holdLock(t, 0);
      t.run(HOOK, t.payload('SessionStart', { source: 'resume' }), SHORT);
      return { t, old, before, lock };
    }

    it('leaves the state file untouched and records its segment in a pending file', () => {
      const { t, before, lock } = lockedResume();
      assert.strictEqual(fs.readFileSync(stateFile(t), 'utf8'), before, 'only the lock holder writes the state');
      const pending = JSON.parse(fs.readFileSync(pendingFile(t), 'utf8'));
      assert.ok(pending.started_at > 1000);
      assert.notStrictEqual(pending.start_head, OLD_HEAD);
      assert.strictEqual(t.byName('session.start').length, 2, 'the event is still recorded');
      fs.unlinkSync(lock);
    });

    it('resume first: the next lock holder merges the segment and keeps offsets, skill state and the pending file is gone', () => {
      const { t, old, lock } = lockedResume();
      const { started_at: segmentStart } = JSON.parse(fs.readFileSync(pendingFile(t), 'utf8'));
      fs.unlinkSync(lock);
      t.run(HOOK, t.payload('Stop'));
      const after = t.state(SID);
      assert.strictEqual(after.started_at, segmentStart);
      assert.notStrictEqual(after.start_head, OLD_HEAD);
      assert.deepStrictEqual([after.pr_links, after.offsets, after.skill_state.sent], [[], old.offsets, ['toolu_x']]);
      assert.strictEqual(fs.existsSync(pendingFile(t)), false);
    });

    it('holder first: a holder that finished before the resume loses nothing, and a SessionStart holder merges it too', () => {
      const { t, lock } = lockedResume();
      fs.unlinkSync(lock);
      t.run(HOOK, t.payload('SessionStart', { source: 'compact' }));
      const after = t.state(SID);
      assert.ok(after.started_at > 1000, 'a compact keeps the merged segment');
      assert.strictEqual(fs.existsSync(pendingFile(t)), false);
    });

    it('a segment left by a crash after the state was written is not applied twice', () => {
      const { t, lock } = lockedResume();
      fs.unlinkSync(lock);
      const saved = fs.readFileSync(pendingFile(t), 'utf8');
      t.run(HOOK, t.payload('Stop'));
      fs.writeFileSync(pendingFile(t), saved);
      fs.writeFileSync(stateFile(t), JSON.stringify({ ...t.state(SID), pr_links: [LINK] }));
      t.run(HOOK, t.payload('Stop'));
      assert.deepStrictEqual(t.state(SID).pr_links, [LINK], 'the links found since are kept');
      assert.strictEqual(fs.existsSync(pendingFile(t)), false);
    });

    it('a compact or startup without the lock leaves the state alone and writes no pending file', () => {
      const { t, before, lock } = lockedResume();
      fs.unlinkSync(pendingFile(t));
      t.run(HOOK, t.payload('SessionStart', { source: 'compact' }), SHORT);
      t.run(HOOK, t.payload('SessionStart', { source: 'startup' }), SHORT);
      assert.strictEqual(fs.readFileSync(stateFile(t), 'utf8'), before);
      assert.strictEqual(fs.existsSync(pendingFile(t)), false);
      fs.unlinkSync(lock);
    });

    it('SessionEnd without the lock reports the new segment and says the transcript stayed unread', () => {
      const { t, lock } = lockedResume();
      t.run(HOOK, t.payload('SessionEnd', { reason: 'other' }), SHORT);
      const [end] = t.byName('session.end');
      assert.strictEqual(end.attrs.transcript_unread, true);
      assert.ok(end.attrs.duration_s < 3600, 'duration counts from the new segment, not the old start');
      assert.deepStrictEqual(end.attrs.pr_links, []);
      fs.unlinkSync(lock);
    });
  });

  it('SessionEnd with an unusable spool root says the transcript stayed unread', () => {
    const t = withTranscript();
    const blocker = path.join(t.root, 'a-file');
    fs.writeFileSync(blocker, '');
    t.run(HOOK, t.payload('SessionEnd', { reason: 'other' }), { ADF_TELEMETRY_DIR: path.join(blocker, 'root') });
    const spool = require('../lib/telemetry/telemetry-spool.cjs');
    const { HANDLERS } = require('../telemetry-emit.cjs');
    const facts = require('../lib/telemetry/session-facts.cjs');
    const recorded = [];
    const env = { ADF_TELEMETRY_DIR: path.join(blocker, 'root'), ADF_HOOK_LOG_DIR: t.dirs.log };
    HANDLERS.SessionEnd({ ...t.payload('SessionEnd'), cwd: t.project }, { record: (name, attrs) => recorded.push([name, attrs]), spawnFlush: () => false }, facts, spool, env);
    const end = recorded.find(([name]) => name === 'session.end');
    assert.strictEqual(end[1].transcript_unread, true);
  });

  it('SessionEnd reads a bounded amount and says when part of the transcript stayed unread', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    t.run(HOOK, t.payload('SessionEnd', { reason: 'other' }), { ADF_TELEMETRY_FINAL_READ_BYTES: '300' });
    const [end] = t.byName('session.end');
    assert.strictEqual(end.attrs.transcript_unread, true);
    assert.ok(t.byName('turn.stop').every((e) => e.attrs.tokens_status === 'partial'), 'a partial read is not reported ok');
    t.run(HOOK, t.payload('Stop'));
    t.run(HOOK, t.payload('SessionEnd', { reason: 'other' }));
    assert.strictEqual(t.byName('session.end')[1].attrs.transcript_unread, undefined, 'a complete read sets nothing');
  });

  it('SessionEnd says the transcript stayed unread when the file exists but cannot be opened', { skip: process.platform === 'win32' || (process.getuid && process.getuid() === 0) }, () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    fs.chmodSync(t.transcript, 0o000);
    try {
      t.run(HOOK, t.payload('SessionEnd', { reason: 'other' }));
    } finally { fs.chmodSync(t.transcript, 0o600); }
    assert.strictEqual(t.byName('session.end')[0].attrs.transcript_unread, true);
  });

  it('SessionStart reads, writes and creates the state only while it holds the session lock, and frees it', () => {
    const t = withTranscript();
    const env = { ADF_TELEMETRY_DIR: t.dirs.spool, ADF_HOOK_LOG_DIR: t.dirs.log };
    const spool = require('../lib/telemetry/telemetry-spool.cjs');
    const facts = require('../lib/telemetry/session-facts.cjs');
    const { HANDLERS } = require('../telemetry-emit.cjs');
    const file = path.join(t.dirs.spool, 'lock', `${SID}.lock`);
    const seen = [];
    const held = () => fs.existsSync(file);
    const watched = { ...spool, readState: (...a) => { seen.push(['read', held()]); return spool.readState(...a); },
      writeState: (...a) => { seen.push(['write', held()]); return spool.writeState(...a); } };
    const watchedFacts = { ...facts, createState: (...a) => { seen.push(['create', held()]); return facts.createState(...a); } };
    const run = (source) => HANDLERS.SessionStart({ session_id: SID, cwd: t.project, source }, { record: () => true, spawnFlush: () => false }, watchedFacts, watched, env);
    run('compact');
    assert.deepStrictEqual(seen.splice(0), [['read', true], ['create', true]], 'no state yet: created');
    run('compact');
    assert.deepStrictEqual(seen.splice(0), [['read', true], ['write', true]], 'a state is stored: replaced');
    assert.strictEqual(fs.existsSync(file), false, 'the lock is released');
  });
});

describe('telemetry-emit registration', () => {
  it('SessionEnd runs synchronously with a bounded timeout; the other events stay async', () => {
    const settings = JSON.parse(fs.readFileSync(path.join(__dirname, '..', '..', 'settings.json'), 'utf8'));
    const registered = Object.entries(settings.hooks).flatMap(([event, groups]) => groups.flatMap((g) => g.hooks.filter((h) => /telemetry-emit\.cjs/.test(h.command)).map((h) => [event, h])));
    assert.deepStrictEqual(registered.map(([event]) => event).sort(), ['SessionEnd', 'SessionStart', 'Stop', 'SubagentStop', 'UserPromptSubmit']);
    for (const [event, hook] of registered) {
      // async is shipped as an explicit false: the installer syncs only fields ADF ships, so an entry installed
      // with async: true is turned synchronous on update only when false is written out
      if (event === 'SessionEnd') assert.deepStrictEqual([hook.async, Number.isInteger(hook.timeout) && hook.timeout > 1.5 && hook.timeout <= 60], [false, true]);
      else assert.strictEqual(hook.async, true, event);
    }
  });
});

describe('telemetry-emit emitter', () => {
  it('works the project id out once per run and writes without a second enabled check', () => {
    const { enabledEmitter } = require('../telemetry-emit.cjs');
    const calls = [];
    const emitter = enabledEmitter({ write: (name, attrs, ctx) => { calls.push(ctx); return true; }, record: () => { throw new Error('record() re-checks the config'); }, spawnFlush: () => false });
    const cwd = path.join(__dirname, '..', '..', '..');
    emitter.record('subagent.stop', {}, { cwd, state: null });
    emitter.record('turn.stop', {}, { cwd, state: null });
    assert.strictEqual(calls.length, 2);
    assert.ok(calls[0].project && typeof calls[0].project === 'object');
    assert.strictEqual(calls[0].project, calls[1].project);
  });
});

describe('telemetry-emit dispatcher', () => {
  it('SessionStart caches the session facts and records session.start', () => {
    const t = withTranscript();
    const r = t.run(HOOK, t.payload('SessionStart', { source: 'startup', model: 'claude-haiku-5-5' }));
    assert.strictEqual(r.status, 0, r.stderr);
    const [event] = t.byName('session.start');
    assert.strictEqual(event.attrs.source, 'startup');
    assert.strictEqual(event.attrs.mode, 'strict');
    assert.strictEqual(event.attrs.branch, 'main');
    assert.match(event.attrs.head_sha, /^[0-9a-f]{40}$/);
    assert.strictEqual(event['project.id'], 'https://github.com/example-org/example-repo');
    assert.strictEqual(event.actor.email, 'test@example.com');
    assert.strictEqual(event['harness.version'], null);
    const state = t.state(SID);
    assert.strictEqual(state.start_head, event.attrs.head_sha);
    assert.deepStrictEqual(state.offsets, {});
  });

  it('UserPromptSubmit masks the text, keeps the slash command and counts length', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    t.run(HOOK, t.payload('UserPromptSubmit', { prompt: `/adf-scenario use ${FAKE_TOKEN} please` }));
    const [event] = t.byName('prompt.submit');
    assert.ok(!JSON.stringify(event).includes(FAKE_TOKEN), 'token never reaches the spool');
    assert.strictEqual(event.attrs.slash_command, '/adf-scenario');
    assert.ok(event.attrs.masked_count >= 1);
    assert.strictEqual(event.attrs.truncated, false);
    assert.ok(event.attrs.length > 20);
  });

  it('UserPromptSubmit records the permission mode of its input; SessionStart does not need to carry it', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('UserPromptSubmit', { prompt: 'one', permission_mode: 'plan' }));
    t.run(HOOK, t.payload('UserPromptSubmit', { prompt: 'two' }));
    t.run(HOOK, t.payload('UserPromptSubmit', { prompt: 'three', permission_mode: 7 }));
    assert.deepStrictEqual(t.byName('prompt.submit').map((e) => e.attrs.permission_mode), ['plan', undefined, undefined]);
  });

  it('UserPromptSubmit records the hook prompt id and drops one that is not an id', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('UserPromptSubmit', { prompt: 'one', prompt_id: '5861c26e-f70c-4e68-b15b-f8114a07ee2a' }));
    t.run(HOOK, t.payload('UserPromptSubmit', { prompt: 'two', prompt_id: 'not an id; drop' }));
    t.run(HOOK, t.payload('UserPromptSubmit', { prompt: 'three' }));
    assert.deepStrictEqual(t.byName('prompt.submit').map((e) => e.attrs.prompt_id), ['5861c26e-f70c-4e68-b15b-f8114a07ee2a', undefined, undefined]);
  });

  it('Stop records each subagent task once as agent.task, masked, with the prompt it belongs to', () => {
    const t = withTranscript({ config: { telemetry: { enabled: true, content: true } } });
    const call = { type: 'assistant', uuid: 'u-task', sessionId: SID, message: { id: 'msg_task', role: 'assistant', model: 'm', usage: { input_tokens: 1, output_tokens: 1 },
      content: [{ type: 'tool_use', id: 'toolu_TASK', name: 'Agent', input: { subagent_type: 'researcher', description: 'look up', prompt: `use ${FAKE_TOKEN} to read the docs` } }] } };
    fs.appendFileSync(t.transcript, `${JSON.stringify(call)}\n`);
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    t.run(HOOK, t.payload('Stop'));
    t.run(HOOK, t.payload('Stop'));
    const tasks = t.byName('agent.task');
    assert.ok(tasks.some((e) => e.attrs.agent_tool_use_id === 'toolu_TASK'));
    const mine = tasks.find((e) => e.attrs.agent_tool_use_id === 'toolu_TASK');
    assert.ok(!JSON.stringify(mine).includes(FAKE_TOKEN), 'token never reaches the spool');
    assert.ok(mine.attrs.masked_count >= 1);
    assert.deepStrictEqual([mine.attrs.agent_type, mine.attrs.description, mine.attrs.truncated], ['researcher', 'look up', false]);
    assert.strictEqual(tasks.length, new Set(tasks.map((e) => e.attrs.agent_tool_use_id)).size, 'a second Stop repeats nothing');
  });

  it('a prompt that only looks like a path is not a slash command', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('UserPromptSubmit', { prompt: '/Users/dev/file.txt is broken' }));
    const [event] = t.byName('prompt.submit');
    assert.strictEqual(event.attrs.slash_command, undefined);
  });

  it('hot path: UserPromptSubmit with state present starts no process and makes no request', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    fs.rmSync(t.spawnLog, { force: true });
    const r = t.run(HOOK, t.payload('UserPromptSubmit', { prompt: 'hello' }));
    assert.strictEqual(r.status, 0, r.stderr);
    assert.deepStrictEqual(t.spawns(), []);
    assert.strictEqual(t.byName('prompt.submit').length, 1);
  });

  it('SubagentStop records the agent type, an empty one is the compaction request', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SubagentStop', { agent_type: 'Explore' }));
    t.run(HOOK, t.payload('SubagentStop', { agent_type: '' }));
    assert.deepStrictEqual(t.byName('subagent.stop').map((e) => e.attrs.agent_type), ['Explore', 'compact']);
  });

  it('Stop records usage per message id and tools per tool_use id, saves offsets, starts the flusher once', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    fs.rmSync(t.spawnLog, { force: true });
    const r = t.run(HOOK, t.payload('Stop'));
    assert.strictEqual(r.status, 0, r.stderr);
    const [turn] = t.byName('turn.stop');
    assert.strictEqual(turn.attrs.tokens_status, 'ok');
    assert.strictEqual(turn.attrs.final, false);
    assert.strictEqual(turn.attrs.usage.length, 4);
    assert.strictEqual(turn.attrs.tools.length, 5);
    assert.deepStrictEqual(turn.attrs.skill_starts, [{ id: 'toolu_01FIXTURESKILL0000000000', skill: 'adf-docs-seeker', trigger: 'model', thread: 'main', prompt_id: '00000000-0000-4000-8000-0000000000a1' }]);
    assert.deepStrictEqual(Object.keys(t.state(SID).skill_state), ['threads', 'spawns', 'prompts', 'spawnPrompts', 'sent'], 'the skill state is saved with the offsets');
    assert.strictEqual(turn['harness.version'], '2.1.332');
    assert.strictEqual(t.state(SID).harness_version, '2.1.332');
    assert.deepStrictEqual(t.state(SID).pr_links, ['https://github.com/example-org/example-repo/pull/42']);
    assert.deepStrictEqual(t.spawns().filter((s) => s.flush && s.telemetry).length, 1, 'the spawn counter attributes calls to telemetry');

    t.run(HOOK, t.payload('Stop'));
    const [, second] = t.byName('turn.stop');
    assert.deepStrictEqual([second.attrs.usage, second.attrs.tools], [[], []], 'a second Stop repeats nothing');
  });

  it('a resumed session keeps its offsets: ids are not sent again', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    t.run(HOOK, t.payload('Stop'));
    t.run(HOOK, t.payload('SessionStart', { source: 'resume' }));
    t.run(HOOK, t.payload('Stop'));
    const ids = t.byName('turn.stop').flatMap((e) => e.attrs.usage.map((u) => u.message_id));
    assert.strictEqual(new Set(ids).size, ids.length);
    assert.strictEqual(ids.length, 4);
  });

  it('SessionEnd records the session summary, the commits of this actor since the start and a catch-up turn.stop', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    t.git('commit', '-q', '--allow-empty', '-m', 'work');
    const r = t.run(HOOK, t.payload('SessionEnd', { reason: 'other' }));
    assert.strictEqual(r.status, 0, r.stderr);
    const [end] = t.byName('session.end');
    assert.strictEqual(end.attrs.reason, 'other');
    assert.strictEqual(end.attrs.commits, 1);
    assert.deepStrictEqual(end.attrs.pr_links, ['https://github.com/example-org/example-repo/pull/42']);
    assert.strictEqual(end.attrs.events_dropped, 0);
    assert.ok(end.attrs.duration_s >= 0);
    const [turn] = t.byName('turn.stop');
    assert.strictEqual(turn.attrs.final, true, 'a Stop that was killed is redone at SessionEnd');
    assert.strictEqual(turn.attrs.usage.length, 4);
  });

  it('SessionEnd after a complete Stop adds no empty turn.stop', () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    t.run(HOOK, t.payload('Stop'));
    t.run(HOOK, t.payload('SessionEnd', { reason: 'other' }));
    assert.deepStrictEqual(t.byName('turn.stop').map((e) => e.attrs.final), [false]);
    assert.strictEqual(t.byName('session.end').length, 1);
  });

  it('concurrent Stop, Stop and SessionEnd on one session record each message id and tool once', async () => {
    const t = withTranscript();
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    const statuses = await Promise.all([
      t.start(HOOK, t.payload('Stop')), t.start(HOOK, t.payload('Stop')), t.start(HOOK, t.payload('SessionEnd', { reason: 'other' })),
    ]);
    assert.deepStrictEqual(statuses, [0, 0, 0]);
    const turns = t.byName('turn.stop');
    const ids = turns.flatMap((e) => e.attrs.usage.map((u) => u.message_id));
    const tools = turns.flatMap((e) => e.attrs.tools.map((x) => x.tool_use_id));
    assert.strictEqual(ids.length, 4);
    assert.strictEqual(new Set(ids).size, 4);
    assert.strictEqual(tools.length, 5);
    assert.strictEqual(new Set(tools).size, 5);
    assert.strictEqual(t.byName('session.end').length, 1);
  });

  it('fails soft: a missing transcript gives turn.stop with tokens unavailable and exit 0', () => {
    const t = withTranscript();
    const r = t.run(HOOK, t.payload('Stop', { transcript_path: path.join(t.root, 'nope.jsonl') }));
    assert.strictEqual(r.status, 0, r.stderr);
    const [turn] = t.byName('turn.stop');
    assert.strictEqual(turn.attrs.tokens_status, 'unavailable');
    assert.deepStrictEqual([turn.attrs.usage, turn.attrs.tools], [[], []]);
  });

  it('fails soft: bad stdin, an unknown event, a missing session id and an unusable spool root all exit 0 quietly', () => {
    const t = withTranscript();
    for (const input of ['not json', '', '[]', JSON.stringify({ hook_event_name: 'Stop' }), JSON.stringify({ hook_event_name: 'Nope', session_id: SID })]) {
      const r = t.run(HOOK, input);
      assert.strictEqual(r.status, 0, r.stderr);
      assert.strictEqual(r.stdout, '');
    }
    const blocker = path.join(t.root, 'a-file');
    fs.writeFileSync(blocker, '');
    const r = t.run(HOOK, t.payload('Stop'), { ADF_TELEMETRY_DIR: path.join(blocker, 'root') });
    assert.strictEqual(r.status, 0, r.stderr);
    assert.deepStrictEqual(t.events(), []);
  });

  it('writes nothing when the project or the hook is switched off, or the machine opts out', () => {
    const off = [
      [{ telemetry: { enabled: false } }, {}],
      [{ telemetry: { enabled: true }, hooks: { 'telemetry-emit': false } }, {}],
      [{ telemetry: { enabled: true } }, { ADF_TELEMETRY: '0' }],
    ];
    for (const [config, extra] of off) {
      const t = withTranscript({ config });
      const r = t.run(HOOK, t.payload('UserPromptSubmit', { prompt: 'hello' }), extra);
      assert.strictEqual(r.status, 0, r.stderr);
      assert.deepStrictEqual(t.events(), [], JSON.stringify([config, extra]));
      assert.strictEqual(t.state(SID), null);
    }
  });

  it('records events for a project that says nothing about telemetry (on by default)', () => {
    for (const config of [null, {}]) {
      const t = withTranscript({ config });
      const r = t.run(HOOK, t.payload('UserPromptSubmit', { prompt: 'hello' }));
      assert.strictEqual(r.status, 0, r.stderr);
      assert.deepStrictEqual(t.events().map((e) => e['event.name']), ['prompt.submit'], JSON.stringify(config));
    }
  });

  it('a dropped-event count is reported once: session.end takes it, the next session.start reports none', () => {
    const t = withTranscript();
    const spool = require('../lib/telemetry/telemetry-spool.cjs');
    spool.addDropped(3, { env: { ADF_TELEMETRY_DIR: t.dirs.spool } });
    t.run(HOOK, t.payload('SessionEnd', { reason: 'other' }));
    assert.strictEqual(t.byName('session.end')[0].attrs.events_dropped, 3);
    t.run(HOOK, t.payload('SessionStart', { source: 'startup' }));
    assert.strictEqual(t.byName('session.start')[0].attrs.spool_dropped, 0);
  });

  it('creates the session state before taking the transcript lock, so git never runs under it', () => {
    const t = withTranscript();
    const spool = require('../lib/telemetry/telemetry-spool.cjs');
    const { HANDLERS } = require('../telemetry-emit.cjs');
    const env = { ADF_TELEMETRY_DIR: t.dirs.spool };
    const lockFile = path.join(spool.sub('lock', env), `${spool.safeName(SID)}.lock`);
    const lockedAt = [];
    const facts = {
      ...require('../lib/telemetry/session-facts.cjs'),
      ensureState: (...args) => {
        lockedAt.push(fs.existsSync(lockFile));
        return require('../lib/telemetry/session-facts.cjs').ensureState(...args);
      },
    };
    const recorder = { record() {}, spawnFlush() {} };
    HANDLERS.Stop({ session_id: SID, cwd: t.project, transcript_path: t.transcript }, recorder, facts, spool, env);
    assert.ok(lockedAt.length >= 1);
    assert.deepStrictEqual(lockedAt.filter(Boolean), [], 'ensureState ran while the lock was held');
  });

  it('a session outside a git repository still records events, with a null project id', () => {
    const t = withTranscript({ remote: null });
    fs.rmSync(path.join(t.project, '.git'), { recursive: true });
    t.run(HOOK, t.payload('UserPromptSubmit', { prompt: 'hello' }));
    const [event] = t.byName('prompt.submit');
    assert.strictEqual(event['project.id'], null);
  });
});

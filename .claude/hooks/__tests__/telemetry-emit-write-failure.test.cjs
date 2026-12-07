'use strict';

// A Stop whose events were not written must not move the transcript offsets: the next Stop reads the same lines again.

const { describe, it } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { setup } = require('../lib/__tests__/fixtures/telemetry-transcripts/hook-harness.cjs');
const { transcriptStep } = require('../lib/telemetry/transcript-step.cjs');
const facts = require('../lib/telemetry/session-facts.cjs');
const spool = require('../lib/telemetry/telemetry-spool.cjs');

const FIXTURES = path.join(__dirname, '..', 'lib', '__tests__', 'fixtures', 'telemetry-transcripts');
const SID = '22222222-2222-4222-8222-222222222222';

function session() {
  const t = setup();
  const dir = path.join(t.root, 'claude-projects');
  fs.cpSync(FIXTURES, dir, { recursive: true });
  const transcript = path.join(dir, 'main.jsonl');
  const call = { type: 'assistant', uuid: 'u-task', sessionId: SID, message: { id: 'msg_task', role: 'assistant', model: 'm', usage: { input_tokens: 1, output_tokens: 1 },
    content: [{ type: 'tool_use', id: 'toolu_RETRY', name: 'Agent', input: { subagent_type: 'researcher', prompt: 'read the docs' } }] } };
  fs.appendFileSync(transcript, `${JSON.stringify(call)}\n`);
  const env = { ADF_TELEMETRY_DIR: t.dirs.spool };
  const p = { session_id: SID, cwd: t.project, transcript_path: transcript };
  const step = (recorder) => transcriptStep(p, recorder, facts, spool, env, { final: false });
  return { env, p, step, state: () => spool.readState(SID, env) };
}

/** A recorder that answers per event name: 'ok' writes, 'held' is a project block, anything else fails. */
function recorder(answers) {
  const written = [];
  return {
    written,
    record(name, attrs, ctx) {
      const answer = answers[name] || 'ok';
      if (answer === 'ok') { written.push({ name, attrs }); return true; }
      if (answer === 'held') ctx.outcome.held = true;
      return false;
    },
  };
}

describe('transcript step when an event is not written', () => {
  it('a failed append keeps the offsets, so the next Stop records the same usage', () => {
    const s = session();
    s.step(recorder({ 'turn.stop': 'fail', 'agent.task': 'fail' }));
    assert.deepStrictEqual(s.state().offsets, {}, 'offsets stay where they were');
    const retry = recorder({});
    s.step(retry);
    const turn = retry.written.find((e) => e.name === 'turn.stop');
    assert.ok(turn && turn.attrs.usage.length > 0, 'the usage of the failed Stop is sent by the next one');
    assert.ok(Object.keys(s.state().offsets).length > 0, 'offsets move once the write worked');
  });

  it('a task written before the failing turn.stop is remembered and not sent again', () => {
    const s = session();
    s.step(recorder({ 'turn.stop': 'fail' }));
    assert.ok(s.state().skill_state.sent.includes('toolu_RETRY'));
    const retry = recorder({});
    s.step(retry);
    assert.deepStrictEqual(retry.written.filter((e) => e.name === 'agent.task'), []);
    assert.ok(retry.written.some((e) => e.name === 'turn.stop'));
  });

  it('a task whose write failed is sent again', () => {
    const s = session();
    s.step(recorder({ 'agent.task': 'fail' }));
    assert.deepStrictEqual((s.state().skill_state || {}).sent || [], []);
    const retry = recorder({});
    s.step(retry);
    assert.strictEqual(retry.written.filter((e) => e.name === 'agent.task').length, 2, 'both tasks of the fixture');
  });

  it('events held by a project block are an intended drop: offsets move and each is counted', () => {
    // two tasks and one turn.stop
    const s = session();
    s.step(recorder({ 'agent.task': 'held', 'turn.stop': 'held' }));
    assert.ok(Object.keys(s.state().offsets).length > 0);
    assert.strictEqual(spool.takeDropped(s.env), 3);
    const next = recorder({});
    s.step(next);
    assert.deepStrictEqual(next.written.map((e) => e.name).filter((n) => n === 'agent.task'), [], 'a held task is not retried');
  });

  it('a failed task keeps its turn.stop back, so the retry sends the usage rows once', () => {
    const s = session();
    const first = recorder({ 'agent.task': 'fail' });
    s.step(first);
    assert.deepStrictEqual(first.written.filter((e) => e.name === 'turn.stop'), [], 'the turn.stop waits for the step that moves the offsets');
    const retry = recorder({});
    s.step(retry);
    assert.strictEqual(retry.written.filter((e) => e.name === 'turn.stop').length, 1);
    const again = recorder({});
    s.step(again);
    assert.deepStrictEqual(again.written.filter((e) => e.name === 'turn.stop').flatMap((e) => e.attrs.usage), [], 'the usage is not read a third time');
  });

  it('SessionEnd still records the turn.stop after a failed task: no later step would', () => {
    const t = session();
    const rec = recorder({ 'agent.task': 'fail' });
    const p = { session_id: SID, cwd: t.p.cwd, transcript_path: t.p.transcript_path };
    transcriptStep(p, rec, facts, spool, t.env, { final: true });
    assert.strictEqual(rec.written.filter((e) => e.name === 'turn.stop').length, 1);
  });

  it('held events of one step are counted in one counter file', () => {
    const s = session();
    s.step(recorder({ 'agent.task': 'held', 'turn.stop': 'held' }));
    const files = fs.readdirSync(path.join(s.env.ADF_TELEMETRY_DIR, 'state')).filter((n) => n.startsWith('dropped.'));
    assert.strictEqual(files.length, 1);
    assert.strictEqual(spool.takeDropped(s.env), 3);
  });
});

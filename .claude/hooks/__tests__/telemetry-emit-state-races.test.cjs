'use strict';

// The session state under concurrent hooks: which write may replace what, and what a pending segment survives.
// Handlers run in this process with the real spool and facts; a race is made by running a second hook (or a write) at the
// exact point where the first one is between its read and its write.

const { describe, it, mock } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { setup } = require('../lib/__tests__/fixtures/telemetry-transcripts/hook-harness.cjs');
const { HANDLERS } = require('../telemetry-emit.cjs');
const spool = require('../lib/telemetry/telemetry-spool.cjs');
const facts = require('../lib/telemetry/session-facts.cjs');
const segment = require('../lib/telemetry/session-segment.cjs');
const { nextState } = require('../lib/telemetry/session-start.cjs');

const FIXTURES = path.join(__dirname, '..', 'lib', '__tests__', 'fixtures', 'telemetry-transcripts');
const SID = '22222222-2222-4222-8222-222222222222';
const NO_WAIT = { ADF_TELEMETRY_LOCK_TIMEOUT_MS: '0' };

function world() {
  const t = setup();
  const dir = path.join(t.root, 'claude-projects');
  fs.cpSync(FIXTURES, dir, { recursive: true });
  const env = { ADF_TELEMETRY_DIR: t.dirs.spool, ADF_HOOK_LOG_DIR: t.dirs.log };
  const rec = [];
  const emitter = { record: (name, attrs) => { rec.push([name, attrs]); return true; }, spawnFlush: () => false };
  const payload = (extra = {}) => ({ session_id: SID, cwd: t.project, transcript_path: path.join(dir, 'main.jsonl'), ...extra });
  const run = (event, extra, opts = {}) => HANDLERS[event](payload(extra), emitter, opts.facts || facts, opts.spool || spool, opts.env || env);
  const stateFile = path.join(t.dirs.spool, 'state', `${SID}.json`);
  const pendingFile = path.join(t.dirs.spool, 'state', `${SID}.segment.json`);
  const lockFile = path.join(t.dirs.spool, 'lock', `${SID}.lock`);
  const read = () => JSON.parse(fs.readFileSync(stateFile, 'utf8'));
  const turnRows = () => rec.filter(([n]) => n === 'turn.stop').flatMap(([, a]) => a.usage);
  return { t, env, rec, run, payload, stateFile, pendingFile, lockFile, read, turnRows, noWait: { ...env, ...NO_WAIT } };
}

/** The spool with a hook running just before `writeState` writes (the holder is between its read and its write). */
const spoolWithRaceBeforeWrite = (race) => ({ ...spool, writeState: (...args) => { race(); return spool.writeState(...args); } });

describe('SessionStart never replaces a state that is newer than its own start', () => {
  it('a Stop that created the state and saved offsets while SessionStart was in git: the transcript is not sent again', () => {
    const w = world();
    const racing = { ...facts, newState: (...args) => { const own = facts.newState(...args); w.run('Stop'); return own; } };
    w.run('SessionStart', { source: 'startup' }, { facts: racing });
    const afterStop = w.read();
    assert.ok(Object.keys(afterStop.offsets).length > 0, 'the Stop saved offsets');
    assert.ok(w.turnRows().length > 0);
    const sent = w.turnRows().length;
    w.run('Stop');
    assert.strictEqual(w.turnRows().length, sent, 'nothing is sent a second time');
    assert.deepStrictEqual(w.read().offsets, afterStop.offsets);
  });

  it('a state a later hook created, without offsets yet, stays', () => {
    const w = world();
    let later;
    const racing = { ...facts, newState: (...args) => {
      const own = facts.newState(...args);
      later = { ...own, started_at: own.started_at + 5000, pr_links: ['https://github.com/o/r/pull/9'] };
      spool.writeState(SID, later, { env: w.env });
      return own;
    } };
    w.run('SessionStart', { source: 'clear' }, { facts: racing });
    assert.deepStrictEqual(w.read(), later);
  });

  it('nextState: every source against a stored state older, newer, with and without offsets', () => {
    const fresh = { started_at: 5000, start_head: 'f', cwd: '/new', offsets: {}, pr_links: [] };
    const old = { started_at: 1000, start_head: 'o', cwd: '/old', offsets: {}, pr_links: ['l'] };
    const used = { ...old, offsets: { main: 10 }, skill_state: { sent: ['x'] }, tool_state: { t: 'Bash' } };
    const newer = { ...old, started_at: 9000 };
    for (const source of ['startup', 'clear', 'unknown']) {
      assert.strictEqual(nextState(source, old, fresh), fresh, `${source}: an old state without progress is replaced`);
      assert.strictEqual(nextState(source, used, fresh), null, `${source}: offsets mean a running session`);
      assert.strictEqual(nextState(source, newer, fresh), null, `${source}: a state newer than the start stays`);
    }
    const resumed = nextState('resume', used, fresh);
    assert.deepStrictEqual([resumed.started_at, resumed.start_head, resumed.cwd, resumed.offsets, resumed.skill_state, resumed.tool_state, resumed.pr_links],
      [5000, 'f', '/new', { main: 10 }, { sent: ['x'] }, { t: 'Bash' }, []]);
    assert.strictEqual(nextState('resume', newer, fresh), null, 'resume: a newer state stays');
    const compact = nextState('compact', used, fresh);
    assert.deepStrictEqual([compact.started_at, compact.start_head, compact.cwd, compact.offsets, compact.pr_links], [1000, 'o', '/new', { main: 10 }, ['l']]);
    assert.strictEqual(nextState('compact', newer, fresh).started_at, 9000, 'compact keeps the stored segment, however new');
  });

  it('with the lock: startup and clear replace an old state, keep one with offsets; resume and compact keep the offsets', () => {
    const w = world();
    const old = { ...facts.newState(w.t.project), started_at: 1000 };
    for (const source of ['startup', 'clear']) {
      spool.writeState(SID, old, { env: w.env });
      w.run('SessionStart', { source });
      assert.ok(w.read().started_at > 1000, `${source} replaced the old state`);
      spool.writeState(SID, { ...old, offsets: { main: 7 } }, { env: w.env });
      w.run('SessionStart', { source });
      assert.deepStrictEqual(w.read().offsets, { main: 7 }, `${source} kept the state with offsets`);
    }
    spool.writeState(SID, { ...old, offsets: { main: 7 } }, { env: w.env });
    w.run('SessionStart', { source: 'resume' });
    assert.deepStrictEqual([w.read().offsets, w.read().started_at > 1000], [{ main: 7 }, true]);
    spool.writeState(SID, { ...old, started_at: Date.now() + 60000, offsets: { main: 9 } }, { env: w.env });
    const before = fs.readFileSync(w.stateFile, 'utf8');
    w.run('SessionStart', { source: 'resume' });
    assert.strictEqual(fs.readFileSync(w.stateFile, 'utf8'), before, 'a resume does not replace a state newer than its start');
  });
});

describe('a missing state is created, never overwritten', () => {
  it('ensureState creates it without the lock: no lock file, owner-only mode, no temp file left', () => {
    const w = world();
    const state = facts.ensureState(SID, w.t.project, w.env);
    assert.deepStrictEqual(w.read(), state);
    assert.strictEqual(fs.existsSync(w.lockFile), false);
    assert.deepStrictEqual(fs.readdirSync(path.dirname(w.stateFile)), [`${SID}.json`]);
    if (process.platform !== 'win32') assert.strictEqual(fs.statSync(w.stateFile).mode & 0o777, 0o600);
  });

  it('a state a lock holder saved between ensureState\'s read and its create is returned and kept', () => {
    const w = world();
    const holder = { ...facts.newState(w.t.project), offsets: { main: 99 } };
    let reads = 0;
    const real = spool.readState;
    const spy = mock.method(spool, 'readState', (...args) => {
      reads += 1;
      if (reads === 1) { const miss = real(...args); spool.writeState(SID, holder, { env: w.env }); return miss; }
      return real(...args);
    });
    let got;
    try { got = facts.ensureState(SID, w.t.project, w.env); } finally { spy.mock.restore(); }
    assert.deepStrictEqual(got, holder);
    assert.deepStrictEqual(w.read(), holder);
  });

  it('SessionStart that finds no state creates it with or without the lock, for every source', () => {
    for (const source of ['startup', 'clear', 'resume', 'compact']) {
      for (const locked of [true, false]) {
        const w = world();
        fs.mkdirSync(path.dirname(w.lockFile), { recursive: true });
        if (!locked) fs.writeFileSync(w.lockFile, String(process.pid));
        w.run('SessionStart', { source }, { env: locked ? w.env : w.noWait });
        assert.ok(w.read().started_at > 0, `${source} ${locked ? 'with' : 'without'} the lock`);
        assert.strictEqual(fs.existsSync(w.pendingFile), false);
      }
    }
  });
});

describe('a pending segment is removed only when the holder merged it and saved the state', () => {
  const startSegment = (w) => { spool.writeState(SID, { ...facts.newState(w.t.project), started_at: 1000 }, { env: w.env }); };

  it('clearPending keeps a segment its caller never read, and one it did not merge', () => {
    const w = world();
    spool.ensureRoot({ env: w.env });
    segment.writePending(SID, { started_at: 7000, start_head: null }, w.env);
    segment.clearPending(SID, w.env, null);
    assert.ok(fs.existsSync(w.pendingFile), 'never read');
    segment.clearPending(SID, w.env, { started_at: 6000, start_head: null });
    assert.ok(fs.existsSync(w.pendingFile), 'a newer one than the one merged');
    segment.clearPending(SID, w.env, { started_at: 7000, start_head: null });
    assert.strictEqual(fs.existsSync(w.pendingFile), false, 'the merged one goes');
  });

  /** Runs `race` once, before or after the first call clearPending makes on the pending file (its read, claim or removal). */
  const withRaceAtFirstTouch = (when, race, fn) => {
    let fired = false;
    const spies = ['readFileSync', 'renameSync', 'unlinkSync'].map((key) => {
      const real = fs[key];
      return mock.method(fs, key, (file, ...rest) => {
        const mine = !fired && typeof file === 'string' && file.includes(`${SID}.segment.json`);
        if (mine) fired = true;
        if (mine && when === 'before') race();
        const out = real.call(fs, file, ...rest);
        if (mine && when === 'after') race();
        return out;
      });
    });
    try { fn(); } finally { for (const spy of spies) spy.mock.restore(); }
  };

  for (const when of ['before', 'after']) {
    it(`a lock-less resume that writes a segment ${when} the holder first touches the pending file keeps it`, () => {
      const w = world();
      spool.ensureRoot({ env: w.env });
      segment.writePending(SID, { started_at: 6000, start_head: null }, w.env);
      withRaceAtFirstTouch(when, () => segment.writePending(SID, { started_at: 8000, start_head: 'abc' }, w.env),
        () => segment.clearPending(SID, w.env, { started_at: 6000, start_head: null }));
      assert.deepStrictEqual(segment.readPending(SID, w.env), { started_at: 8000, start_head: 'abc' }, 'the later resume wins and is not lost');
      assert.deepStrictEqual(fs.readdirSync(path.dirname(w.pendingFile)).filter((n) => n.includes('.claim-')), [], 'no claim file is left');
    });
  }

  it('a lock-less resume that writes its segment while a SessionStart holder saves the state is not lost', () => {
    const w = world();
    startSegment(w);
    const racing = spoolWithRaceBeforeWrite(() => w.run('SessionStart', { source: 'resume' }, { env: w.noWait }));
    w.run('SessionStart', { source: 'compact' }, { spool: racing });
    assert.ok(fs.existsSync(w.pendingFile), 'the resume\'s segment waits for the next holder');
    const waiting = JSON.parse(fs.readFileSync(w.pendingFile, 'utf8'));
    w.run('Stop');
    assert.strictEqual(w.read().started_at, waiting.started_at, 'the next holder merges it');
    assert.strictEqual(fs.existsSync(w.pendingFile), false);
  });

  it('a lock-less resume that writes its segment while a Stop holder saves offsets is not lost', () => {
    const w = world();
    startSegment(w);
    const racing = spoolWithRaceBeforeWrite(() => w.run('SessionStart', { source: 'resume' }, { env: w.noWait }));
    w.run('Stop', {}, { spool: racing });
    assert.ok(fs.existsSync(w.pendingFile));
    assert.ok(Object.keys(w.read().offsets).length > 0, 'the Stop saved its offsets');
    const waiting = JSON.parse(fs.readFileSync(w.pendingFile, 'utf8'));
    w.run('Stop');
    assert.strictEqual(w.read().started_at, waiting.started_at);
    assert.strictEqual(fs.existsSync(w.pendingFile), false, 'the next holder merged and removed it');
  });

  it('a state write that fails leaves the pending segment for the next holder', () => {
    for (const [event, extra] of [['SessionStart', { source: 'compact' }], ['Stop', {}]]) {
      const w = world();
      startSegment(w);
      spool.ensureRoot({ env: w.env });
      segment.writePending(SID, { started_at: 5000, start_head: null }, w.env);
      const failing = { ...spool, writeState: () => false };
      w.run(event, extra, { spool: failing });
      assert.ok(fs.existsSync(w.pendingFile), `${event}: the segment is not in a saved state yet`);
    }
  });
});

describe('one config verdict and one state read per run', () => {
  it('a Stop on an existing state reads the state file once', () => {
    const w = world();
    w.run('SessionStart', { source: 'startup' });
    const read = fs.readFileSync;
    const reads = [];
    const spy = mock.method(fs, 'readFileSync', (file, ...rest) => {
      if (typeof file === 'string' && file.endsWith(`${SID}.json`)) reads.push(file);
      return read.call(fs, file, ...rest);
    });
    try { w.run('Stop'); } finally { spy.mock.restore(); }
    assert.strictEqual(reads.length, 1);
  });

  it('isEnabled runs once for a Stop and for a SessionEnd', () => {
    const w = world();
    const log = path.join(w.t.root, 'enabled-calls.log');
    const preload = path.join(w.t.root, 'count-enabled.cjs');
    const config = path.join(__dirname, '..', 'lib', 'telemetry', 'telemetry-config.cjs');
    fs.writeFileSync(preload, `const c = require(${JSON.stringify(config)}); const f = c.isEnabled; c.isEnabled = (...a) => { require('fs').appendFileSync(${JSON.stringify(log)}, 'x'); return f(...a); };\n`);
    const extra = { NODE_OPTIONS: `${w.t.env.NODE_OPTIONS} --require ${preload}` };
    const payload = w.payload({ hook_event_name: 'SessionStart', source: 'startup' });
    w.t.run('telemetry-emit.cjs', payload, extra);
    for (const event of ['Stop', 'SessionEnd']) {
      fs.rmSync(log, { force: true });
      w.t.run('telemetry-emit.cjs', { ...payload, hook_event_name: event, source: undefined }, extra);
      assert.strictEqual(fs.readFileSync(log, 'utf8'), 'x', `${event}: one verdict`);
    }
  });
});

describe('the dropped-event count goes back when the event that carries it is not written', () => {
  // the counter is a set of increment files (`dropped.*.json`): sum them without taking them
  const count = (w) => spool.listFiles(spool.sub('state', w.env)).filter((f) => /^dropped(\.[\w-]+)?\.json$/.test(f.name))
    .reduce((n, f) => n + (Number((spool.readJson(f.file) || {}).count) || 0), 0);
  const failingAppend = () => mock.method(spool, 'append', () => false);

  it('session.start: a failed append restores the counter; a written one consumes it', () => {
    const w = world();
    spool.ensureRoot({ env: w.env });
    spool.addDropped(4, { env: w.env });
    const state = { ...facts.newState(w.t.project) };
    const index = require('../lib/telemetry/index.cjs');
    const spy = failingAppend();
    try { assert.strictEqual(index.write('session.start', {}, { sessionId: SID, cwd: w.t.project, state, env: w.env }), false); } finally { spy.mock.restore(); }
    assert.strictEqual(count(w), 4);
    assert.strictEqual(index.write('session.start', {}, { sessionId: SID, cwd: w.t.project, state, env: w.env }), true);
    assert.strictEqual(count(w), 0);
  });

  it('session.end: a failed write restores the counter', () => {
    const w = world();
    spool.ensureRoot({ env: w.env });
    spool.addDropped(3, { env: w.env });
    const failing = { record: () => false, spawnFlush: () => false };
    HANDLERS.SessionEnd(w.payload(), failing, facts, spool, w.env);
    assert.strictEqual(count(w), 3);
    assert.throws(() => HANDLERS.SessionEnd(w.payload(), { record: () => { throw new Error('boom'); }, spawnFlush: () => false }, facts, spool, w.env), /boom/);
    assert.strictEqual(count(w), 3, 'a throwing write restores it too');
  });

  it('session.end held by a project block is counted once, with the count it gives back', () => {
    const w = world();
    spool.ensureRoot({ env: w.env });
    spool.addDropped(3, { env: w.env });
    const held = { record: (name, attrs, ctx) => { if (name !== 'session.end') return true; ctx.outcome.held = true; return false; }, spawnFlush: () => false };
    HANDLERS.SessionEnd(w.payload(), held, facts, spool, w.env);
    assert.strictEqual(count(w), 4);
    assert.strictEqual(fs.readdirSync(path.join(w.t.dirs.spool, 'state')).filter((n) => n.startsWith('dropped.')).length, 1, 'one counter file');
  });
});

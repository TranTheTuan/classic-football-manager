'use strict';

const { describe, it, mock } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const spool = require('../telemetry/telemetry-spool.cjs');

const posix = process.platform !== 'win32';
const tmp = () => fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'adf-tel-spool-')));
const mode = (p) => fs.statSync(p).mode & 0o777;
const setAge = (file, now, ageMs) => fs.utimesSync(file, (now - ageMs) / 1000, (now - ageMs) / 1000);
const DAY = 24 * 3600 * 1000;

function fresh() {
  const dir = path.join(tmp(), 'root');
  const env = { ADF_TELEMETRY_DIR: dir };
  assert.ok(spool.ensureRoot({ env }));
  return { dir, env };
}

describe('telemetry-spool permissions and root', () => {
  it('prepares the root once per process: a second ensureRoot makes no mkdir or chmod, and a removed folder is made again', () => {
    const env = { ADF_TELEMETRY_DIR: path.join(tmp(), 'once') };
    assert.ok(spool.ensureRoot({ env }));
    const mk = mock.method(fs, 'mkdirSync');
    const ch = mock.method(fs, 'chmodSync');
    try {
      assert.ok(spool.ensureRoot({ env }));
      assert.deepStrictEqual([mk.mock.callCount(), ch.mock.callCount()], [0, 0]);
      fs.rmSync(spool.sub('lock', env), { recursive: true });
      assert.ok(spool.ensureRoot({ env }));
      assert.ok(fs.existsSync(spool.sub('lock', env)));
    } finally { mk.mock.restore(); ch.mock.restore(); }
  });

  it('tightens a 0755 root to 0700 and writes 0600 files under umask 022', { skip: !posix }, () => {
    const dir = path.join(tmp(), 'root');
    fs.mkdirSync(dir, { mode: 0o755 });
    fs.chmodSync(dir, 0o755);
    const env = { ADF_TELEMETRY_DIR: dir };
    const prev = process.umask(0o022);
    try {
      assert.ok(spool.append('s1', { a: 1 }, { env }));
      assert.ok(spool.writeState('s1', { b: 2 }, { env }));
    } finally { process.umask(prev); }
    assert.strictEqual(mode(dir), 0o700);
    for (const sub of ['spool', 'state', 'lock', 'rejected']) assert.strictEqual(mode(path.join(dir, sub)), 0o700, sub);
    assert.strictEqual(mode(path.join(dir, 'spool', 's1.jsonl')), 0o600);
    assert.strictEqual(mode(path.join(dir, 'state', 's1.json')), 0o600);
    assert.deepStrictEqual(spool.readState('s1', env), { b: 2 });
  });

  it('refuses a symlinked root', { skip: !posix }, () => {
    const base = tmp();
    fs.mkdirSync(path.join(base, 'real'));
    fs.symlinkSync(path.join(base, 'real'), path.join(base, 'link'));
    const env = { ADF_TELEMETRY_DIR: path.join(base, 'link') };
    assert.strictEqual(spool.append('s', { a: 1 }, { env }), false);
    assert.deepStrictEqual(fs.readdirSync(path.join(base, 'real')), []);
  });

  it('refuses a root owned by someone else (injected lstat)', () => {
    const { env } = fresh();
    const foreign = () => ({ isSymbolicLink: () => false, isDirectory: () => true, uid: (process.getuid ? process.getuid() : 0) + 1 });
    if (process.getuid) assert.strictEqual(spool.ensureRoot({ env, lstat: foreign }), null);
  });

  it('gitignores a root inside a work tree so status shows nothing', () => {
    const repo = tmp();
    execFileSync('git', ['init', '-q'], { cwd: repo });
    const env = { ADF_TELEMETRY_DIR: path.join(repo, 'adf-telemetry') };
    assert.ok(spool.append('s1', { a: 1 }, { env }));
    assert.strictEqual(fs.readFileSync(path.join(env.ADF_TELEMETRY_DIR, '.gitignore'), 'utf8'), '*\n');
    assert.strictEqual(execFileSync('git', ['status', '--porcelain', '-uall'], { cwd: repo, encoding: 'utf8' }).trim(), '');
  });

  it('one event per line, safe session file names', () => {
    const { dir, env } = fresh();
    spool.append('../evil/s', { n: 1 }, { env });
    spool.append('../evil/s', { n: 2 }, { env });
    const files = fs.readdirSync(path.join(dir, 'spool'));
    assert.strictEqual(files.length, 1);
    assert.ok(!files[0].includes('/') && !files[0].startsWith('.'));
    assert.strictEqual(fs.readFileSync(path.join(dir, 'spool', files[0]), 'utf8').split('\n').filter(Boolean).length, 2);
  });
});

describe('telemetry-spool sweep and purge', () => {
  it('drops files older than 7 days (counting events) and expires state', () => {
    const { dir, env } = fresh();
    const now = Date.now();
    spool.append('old', { n: 1 }, { env }); spool.append('old', { n: 2 }, { env });
    spool.append('new', { n: 3 }, { env });
    spool.writeState('old', { x: 1 }, { env }); spool.writeState('new', { x: 1 }, { env });
    setAge(path.join(dir, 'spool', 'old.jsonl'), now, 8 * DAY);
    setAge(path.join(dir, 'state', 'old.json'), now, 8 * DAY);
    spool.sweep({ now, env });
    assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'spool')), ['new.jsonl']);
    assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'state')).filter((n) => n.endsWith('.json') && !n.startsWith('dropped.')), ['new.json']);
    assert.strictEqual(spool.takeDropped(env), 2);
    assert.strictEqual(spool.takeDropped(env), 0);
  });

  it('keeps every increment of the drop counter: each writer has its own file, a reader takes each once, and a given-back count can be taken again', () => {
    const { dir, env } = fresh();
    spool.addDropped(2, { env }); spool.addDropped(3, { env });
    assert.strictEqual(fs.readdirSync(path.join(dir, 'state')).filter((n) => n.startsWith('dropped.')).length, 2, 'no shared read-modify-write');
    const real = fs.renameSync;
    const lost = mock.method(fs, 'renameSync', (from, ...rest) => {
      if (String(from).includes('dropped.')) throw Object.assign(new Error('taken'), { code: 'ENOENT' });
      return real.call(fs, from, ...rest);
    });
    try { assert.strictEqual(spool.takeDropped(env), 0, 'a reader that lost the claim does not count it'); } finally { lost.mock.restore(); }
    assert.strictEqual(spool.takeDropped(env), 5);
    assert.strictEqual(spool.takeDropped(env), 0);
    spool.addDropped(5, { env }); // the caller gives the count back when the report event could not be written
    assert.strictEqual(spool.takeDropped(env), 5);
  });

  it('enforces the size cap by removing the oldest files first', () => {
    const { dir, env } = fresh();
    const now = Date.now();
    for (const [name, age] of [['a', 3000], ['b', 2000], ['c', 1000]]) {
      spool.append(name, { pad: 'x'.repeat(100) }, { env });
      setAge(path.join(dir, 'spool', `${name}.jsonl`), now, age);
    }
    const one = fs.statSync(path.join(dir, 'spool', 'a.jsonl')).size;
    spool.sweep({ now, env, maxBytes: one * 2 });
    assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'spool')).sort(), ['b.jsonl', 'c.jsonl']);
    assert.strictEqual(spool.takeDropped(env), 1);
  });

  it('counts the events of .batch and .sending files the age and size caps remove: an outage leaves only those', () => {
    const { dir, env } = fresh();
    const now = Date.now();
    const sending = path.join(dir, 'spool', 's1.99-abc.sending');
    fs.writeFileSync(sending, '{"n":1}\n{"n":2}\n{"n":3}\n');
    const oldBatch = path.join(dir, 'spool', 'old.batch');
    spool.writeJson(oldBatch, { project: 'p', events: [{ n: 1 }, { n: 2 }] });
    setAge(sending, now, 8 * DAY);
    setAge(oldBatch, now, 8 * DAY);
    spool.sweep({ now, env });
    assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'spool')), []);
    assert.strictEqual(spool.takeDropped(env), 5);
    const big = path.join(dir, 'spool', 'big.batch');
    spool.writeJson(big, { project: 'p', events: [{ pad: 'x'.repeat(200) }, { pad: 'y' }, { pad: 'z' }, { pad: 'w' }] });
    setAge(big, now, 1000);
    spool.writeJson(path.join(dir, 'spool', 'new.batch'), { project: 'p', events: [{ n: 1 }] });
    spool.sweep({ now: now + 2 * 3600 * 1000, env, maxBytes: 60 });
    assert.ok(!fs.existsSync(big));
    assert.strictEqual(spool.takeDropped(env), 4);
  });

  it('keeps own-expiry state files (blocked projects, backoff)', () => {
    const { dir, env } = fresh();
    const now = Date.now();
    spool.writeStateFile('blocked-projects.json', { p: now + DAY }, { env });
    setAge(path.join(dir, 'state', 'blocked-projects.json'), now, 20 * DAY);
    spool.sweep({ now, env });
    assert.ok(fs.existsSync(path.join(dir, 'state', 'blocked-projects.json')));
  });

  it('ages out a claim file left by a reader that died, while a counter increment stays', () => {
    const { dir, env } = fresh();
    const now = Date.now();
    const state = path.join(dir, 'state');
    const claim = path.join(state, 'dropped.12-abcd.json.claim-34-efgh');
    fs.writeFileSync(claim, '{"count":3}');
    spool.writeStateFile('dropped.12-wxyz.json', { count: 2 }, { env });
    setAge(claim, now, 20 * DAY);
    setAge(path.join(state, 'dropped.12-wxyz.json'), now, 20 * DAY);
    spool.sweep({ now, env });
    assert.ok(!fs.existsSync(claim));
    assert.ok(fs.existsSync(path.join(state, 'dropped.12-wxyz.json')));
  });

  it('purges spool and rejected when disabled', () => {
    const { dir, env } = fresh();
    spool.append('s', { n: 1 }, { env });
    fs.writeFileSync(path.join(dir, 'rejected', 'x.batch'), '{}');
    spool.writeState('s', { keep: 1 }, { env });
    const res = spool.sweep({ enabled: false, env });
    assert.strictEqual(res.purged, true);
    assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'spool')), []);
    assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'rejected')), []);
  });

  it('does not create the root when nothing exists', () => {
    const env = { ADF_TELEMETRY_DIR: path.join(tmp(), 'never') };
    spool.sweep({ env });
    assert.ok(!fs.existsSync(env.ADF_TELEMETRY_DIR));
  });

  it('the throttle marker makes a second sweep within an hour do one stat only', () => {
    const { env } = fresh();
    const now = Date.now();
    spool.sweep({ now, env });
    const stat = mock.method(fs, 'statSync');
    const lstat = mock.method(fs, 'lstatSync');
    const readdir = mock.method(fs, 'readdirSync');
    try {
      assert.deepStrictEqual(spool.sweep({ now: now + 60 * 1000, env }), { skipped: true });
      assert.strictEqual(stat.mock.callCount(), 1);
      assert.strictEqual(lstat.mock.callCount(), 0);
      assert.strictEqual(readdir.mock.callCount(), 0);
      assert.notDeepStrictEqual(spool.sweep({ now: now + 2 * 3600 * 1000, env }), { skipped: true });
    } finally { [stat, lstat, readdir].forEach((m) => m.mock.restore()); }
  });
});

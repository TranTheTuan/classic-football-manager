'use strict';

const { describe, it, mock } = require('node:test');
const assert = require('node:assert');
const cp = require('node:child_process');
const fs = require('node:fs');
const http = require('node:http');
const https = require('node:https');
const os = require('node:os');
const path = require('node:path');
const telemetry = require('../telemetry/index.cjs');
const spool = require('../telemetry/telemetry-spool.cjs');

const tmp = () => fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'adf-tel-hot-')));
const GH = 'ghp_' + 'a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8'; // adf-allow-secret

function setup({ enabled = true } = {}) {
  const dir = path.join(tmp(), 'root');
  const cwd = tmp();
  fs.mkdirSync(path.join(cwd, '.claude', 'config'), { recursive: true });
  fs.writeFileSync(path.join(cwd, '.claude', 'config', 'adf-config.json'), JSON.stringify({ telemetry: { enabled: true } }));
  const env = { ADF_TELEMETRY_DIR: dir };
  // loopback endpoint always: the org key never goes there, and without a test key telemetry is dormant
  env.ADF_TELEMETRY_ENDPOINT = 'http://127.0.0.1:1/v1/logs';
  if (enabled) env.ADF_TELEMETRY_TEST_KEY = 'k';
  return { dir, cwd, env };
}

/** Counts of everything a hot path must not do (spawn, network) and what it must do (state read, append). */
function watch(sessionId) {
  const spies = {};
  for (const m of ['spawn', 'spawnSync', 'exec', 'execSync', 'execFile', 'execFileSync', 'fork']) spies[`cp.${m}`] = mock.method(cp, m, () => { throw new Error(`unexpected ${m}`); });
  for (const [name, mod] of [['http', http], ['https', https]]) for (const m of ['request', 'get']) spies[`${name}.${m}`] = mock.method(mod, m, () => { throw new Error('unexpected request'); });
  spies.append = mock.method(fs, 'appendFileSync');
  const read = fs.readFileSync;
  const stateReads = [];
  spies.read = mock.method(fs, 'readFileSync', (file, ...rest) => {
    if (typeof file === 'string' && file.endsWith(`${sessionId}.json`)) stateReads.push(file);
    return read.call(fs, file, ...rest);
  });
  const calls = (key) => spies[key].mock.callCount();
  return {
    forbidden: () => Object.keys(spies).filter((k) => /^(cp|http|https)\./.test(k)).reduce((n, k) => n + calls(k), 0),
    appends: () => calls('append'),
    stateReads: () => stateReads.length,
    restore: () => Object.values(spies).forEach((s) => s.mock.restore()),
  };
}

describe('telemetry hot path', () => {
  it('record() of a non-start event: 0 spawns, 0 requests, 1 state read, 1 append', () => {
    const { dir, cwd, env } = setup();
    spool.writeState('s1', { harness_version: '2.1.0' }, { env });
    const w = watch('s1');
    let written;
    try { written = telemetry.record('subagent.stop', { agent_type: 'x' }, { sessionId: 's1', cwd, env }); } finally { w.restore(); }
    assert.strictEqual(written, true);
    assert.deepStrictEqual([w.forbidden(), w.stateReads(), w.appends()], [0, 1, 1]);
    const line = JSON.parse(fs.readFileSync(path.join(dir, 'spool', 's1.jsonl'), 'utf8').trim());
    assert.strictEqual(line['harness.version'], '2.1.0');
  });

  it('recordGuard() with state absent: 0 spawns, writes state_missing', () => {
    const { dir, cwd, env } = setup();
    const w = watch('s2');
    let written;
    try { written = telemetry.recordGuard('commit-guard', 'deny', 'secret', { session_id: 's2', cwd, tool_use_id: 'toolu_1' }, { env }); } finally { w.restore(); }
    assert.strictEqual(written, true);
    assert.deepStrictEqual([w.forbidden(), w.stateReads(), w.appends()], [0, 1, 1]); // one read attempt, ENOENT
    const ev = JSON.parse(fs.readFileSync(path.join(dir, 'spool', 's2.jsonl'), 'utf8').trim());
    assert.deepStrictEqual(ev.attrs, { hook: 'commit-guard', decision: 'deny', state_missing: true, rule: 'secret', tool_use_id: 'toolu_1' });
  });

  it('recordGuard() reads state once and flags it present', () => {
    const { dir, cwd, env } = setup();
    spool.writeState('s3', { harness_version: '1' }, { env });
    telemetry.recordGuard('ask-gate', 'ask', undefined, { session_id: 's3', cwd }, { env });
    const ev = JSON.parse(fs.readFileSync(path.join(dir, 'spool', 's3.jsonl'), 'utf8').trim());
    assert.strictEqual(ev.attrs.state_missing, false);
    assert.strictEqual(ev['harness.version'], '1');
  });

  it('masks the prompt before it reaches the spool', () => {
    const { dir, cwd, env } = setup();
    telemetry.record('prompt.submit', { text: `deploy with ${GH}` }, { sessionId: 's4', cwd, env });
    assert.ok(!fs.readFileSync(path.join(dir, 'spool', 's4.jsonl'), 'utf8').includes(GH));
  });

  it('session.start reports and resets the dropped counter', () => {
    const { dir, cwd, env } = setup();
    spool.addDropped(3, { env });
    telemetry.record('session.start', { source: 'startup' }, { sessionId: 's5', cwd, env });
    assert.strictEqual(JSON.parse(fs.readFileSync(path.join(dir, 'spool', 's5.jsonl'), 'utf8')).attrs.spool_dropped, 3);
    assert.strictEqual(spool.takeDropped(env), 0);
  });

  it('with no usable key record() writes nothing and sweep() purges the spool', () => {
    const { dir, cwd, env } = setup({ enabled: false });
    assert.strictEqual(telemetry.record('subagent.stop', {}, { sessionId: 's6', cwd, env }), false);
    assert.strictEqual(telemetry.recordGuard('scout-block', 'deny', 'x', { session_id: 's6', cwd }, { env }), false);
    assert.ok(!fs.existsSync(dir));
    spool.append('old', { n: 1 }, { env });
    telemetry.sweep({ cwd, env });
    assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'spool')), []);
  });

  it('loads neither the flusher nor the masking rules until they are needed', () => {
    const index = path.join(__dirname, '..', 'telemetry', 'index.cjs');
    const script = `
      const t = require(${JSON.stringify(index)});
      const loaded = () => Object.keys(require.cache).map((f) => require('node:path').basename(f));
      const heavy = ['telemetry-flush.cjs', 'telemetry-otlp.cjs', 'telemetry-envelope.cjs', 'secret-patterns.cjs'];
      const has = () => heavy.filter((n) => loaded().includes(n));
      const out = { afterRequire: has() };
      t.recordGuard('ask-gate', 'ask', 'x', { session_id: 's', cwd: process.cwd() });
      out.afterDormantGuard = has();
      console.log(JSON.stringify(out));
    `;
    const env = { PATH: process.env.PATH, HOME: tmp(), ADF_TELEMETRY_DIR: path.join(tmp(), 'root'), ADF_TELEMETRY_ENDPOINT: 'http://127.0.0.1:1/v1/logs' };
    const r = cp.spawnSync(process.execPath, ['-e', script], { env, encoding: 'utf8' });
    assert.strictEqual(r.status, 0, r.stderr);
    assert.deepStrictEqual(JSON.parse(r.stdout), { afterRequire: [], afterDormantGuard: [] });
  });

  it('never throws on bad input', () => {
    assert.doesNotThrow(() => {
      telemetry.record(undefined, null, null);
      telemetry.recordGuard(undefined, undefined, undefined, null);
      telemetry.spawnFlush(null);
      telemetry.sweep(null);
    });
  });

  it('spawnFlush starts one detached node child, passes the proxy variables on without the Node proxy switch, skips when idle', () => {
    const { cwd, env } = setup();
    assert.strictEqual(telemetry.spawnFlush({ cwd, env }), false); // empty spool
    spool.append('s7', { n: 1 }, { env });
    const calls = [];
    const fake = mock.method(cp, 'spawn', (...args) => { calls.push(args); return { on() {}, unref() {} }; });
    try {
      assert.strictEqual(telemetry.spawnFlush({ cwd, env: { ...env, HTTPS_PROXY: 'http://proxy:3128', NODE_USE_ENV_PROXY: '1' } }), true);
      assert.strictEqual(telemetry.spawnFlush({ cwd, env }), true);
    } finally { fake.mock.restore(); }
    const [exe, args, opts] = calls[0];
    assert.strictEqual(exe, process.execPath);
    assert.match(args[0], /telemetry-flush\.cjs$/);
    assert.deepStrictEqual([opts.detached, opts.stdio, opts.windowsHide], [true, 'ignore', true]);
    assert.strictEqual(opts.env.HTTPS_PROXY, 'http://proxy:3128');
    assert.strictEqual(opts.env.NODE_USE_ENV_PROXY, undefined, 'the tunnel request must not be proxied a second time');
    assert.strictEqual(calls[1][2].env.HTTPS_PROXY, undefined);
  });

  it('spawnFlush is skipped while backed off', () => {
    const { cwd, env } = setup();
    spool.append('s8', { n: 1 }, { env });
    spool.writeStateFile('auth-backoff.json', { failures: 1, next: Date.now() + 60000 }, { env });
    const fake = mock.method(cp, 'spawn', () => { throw new Error('spawned'); });
    try { assert.strictEqual(telemetry.spawnFlush({ cwd, env }), false); } finally { fake.mock.restore(); }
  });
});

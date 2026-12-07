'use strict';

const { describe, it, beforeEach, afterEach, mock } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const http = require('node:http');
const https = require('node:https');
const os = require('node:os');
const path = require('node:path');
const spool = require('../telemetry/telemetry-spool.cjs');
const telemetry = require('../telemetry/index.cjs');
const { takeFlushLock } = require('../telemetry/telemetry-flush-lock.cjs');
const { run, main } = require('../telemetry/telemetry-flush.cjs');
const { acquireFileLock, releaseFileLock } = require('../adf-config-utils.cjs');

const tmp = () => fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'adf-tel-flush-')));
const noSettle = async () => {};
let server; let env; let dir; let requests; let respond;

const ev = (project, n) => ({ schema: 'adf.telemetry/v1', 'event.name': 'subagent.stop', 'event.id': `e-${project}-${n}`, ts: '2026-11-26T00:00:00.000Z', 'project.id': project, 'session.id': 's', attrs: {} });
const seed = (project, count = 1, session = 's') => { for (let i = 0; i < count; i += 1) spool.append(session, ev(project, i), { env }); };
const files = (sub, ext) => fs.readdirSync(path.join(dir, sub)).filter((n) => n.endsWith(ext));
const sentEvents = () => requests.flatMap((r) => r.records.map((x) => JSON.parse(x.body.stringValue)));

beforeEach(async () => {
  dir = path.join(tmp(), 'root');
  requests = [];
  respond = () => 200;
  server = http.createServer((req, res) => {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => {
      const json = JSON.parse(Buffer.concat(chunks).toString());
      const entry = { headers: req.headers, records: json.resourceLogs[0].scopeLogs[0].logRecords, res };
      requests.push(entry);
      const status = respond(entry, requests.length);
      if (status === 'hang') return;
      res.statusCode = status;
      res.end('{}');
    });
  });
  await new Promise((resolve) => { server.listen(0, '127.0.0.1', resolve); });
  env = { ADF_TELEMETRY_DIR: dir, ADF_TELEMETRY_ENDPOINT: `http://127.0.0.1:${server.address().port}/v1/logs`, ADF_TELEMETRY_TEST_KEY: 'test-key' };
});
afterEach(async () => {
  server.closeAllConnections();
  await new Promise((resolve) => { server.close(resolve); });
});

describe('telemetry-flush', () => {
  it('sends with the key and project header, then deletes the batch and the claimed file', async () => {
    seed('p1', 2);
    const out = await run({ env, settle: noSettle });
    assert.deepStrictEqual([out.sent, out.kept, out.rejected], [1, 0, 0]);
    assert.strictEqual(requests[0].headers.authorization, 'Bearer test-key');
    assert.strictEqual(requests[0].headers['x-adf-project'], 'p1');
    assert.strictEqual(sentEvents().length, 2);
    assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'spool')), []);
  });

  it('deletes only the batch that got a 2xx; a 503 batch is kept', async () => {
    seed('p1', 501);
    respond = (_e, n) => (n === 1 ? 200 : 503);
    const out = await run({ env, settle: noSettle });
    assert.deepStrictEqual([out.sent, out.kept], [1, 1]);
    assert.strictEqual(files('spool', '.batch').length, 1);
    respond = () => 200;
    const again = await run({ env, settle: noSettle });
    assert.strictEqual(again.sent, 1);
    assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'spool')), []);
    assert.strictEqual(new Set(sentEvents().map((e) => e['event.id'])).size, 501);
  });

  it('batches never mix projects and stay within 500 events', async () => {
    seed('p1', 3); seed('p2', 2, 's2'); seed('p3', 501, 's3');
    await run({ env, settle: noSettle });
    for (const r of requests) {
      const projects = new Set(r.records.map((x) => JSON.parse(x.body.stringValue)['project.id']));
      assert.deepStrictEqual([...projects], [r.headers['x-adf-project']]);
      assert.ok(r.records.length <= 500);
    }
    assert.strictEqual(requests.length, 4);
  });

  it('401 keeps the batch, writes a backoff and skips the next run', async () => {
    seed('p1');
    respond = () => 401;
    let clock = 1_000_000;
    const now = () => clock;
    const out = await run({ env, settle: noSettle, now });
    assert.strictEqual(out.kept, 1);
    const backoff = spool.readStateFile('auth-backoff.json', env);
    assert.strictEqual(backoff.next, clock + 3600 * 1000);
    const skipped = await run({ env, settle: noSettle, now });
    assert.strictEqual(skipped.skipped, 'backoff');
    assert.strictEqual(requests.length, 1);
    clock += 3600 * 1000 + 1;
    respond = () => 200;
    assert.strictEqual((await run({ env, settle: noSettle, now })).sent, 1);
    assert.strictEqual(spool.readStateFile('auth-backoff.json', env), null);
  });

  it('410 purges that project and blocks new events for it', async () => {
    seed('p1', 2); seed('p2', 1, 's2');
    respond = (e) => (e.headers['x-adf-project'] === 'p1' ? 410 : 200);
    await run({ env, settle: noSettle });
    assert.deepStrictEqual(files('spool', '.batch'), []);
    const blocked = spool.readStateFile('blocked-projects.json', env);
    assert.ok(blocked.p1 > Date.now());
    assert.ok(!blocked.p2);
    const before = requests.length;
    seed('p1', 1, 's3');
    await run({ env, settle: noSettle });
    assert.strictEqual(requests.length, before);
  });

  it('410 for events without a project drops them and blocks further no-project events', async () => {
    seed(null, 2);
    respond = () => 410;
    await run({ env, settle: noSettle });
    assert.deepStrictEqual(files('spool', '.batch'), []);
    assert.ok(spool.readStateFile('blocked-projects.json', env)[spool.blockKey(null)] > Date.now());
    const before = requests.length;
    seed(null, 1, 's3');
    await run({ env, settle: noSettle });
    assert.strictEqual(requests.length, before, 'blocked events are not sent again');
    assert.deepStrictEqual(files('spool', '.batch'), []);
    assert.strictEqual(telemetry.write('subagent.stop', {}, { sessionId: 's4', cwd: os.tmpdir(), state: null, env }), false, 'and not queued by the emitter either');
  });

  describe('a project that opted out after queueing', () => {
    const folder = (enabled) => {
      const cwd = tmp();
      fs.mkdirSync(path.join(cwd, '.claude', 'config'), { recursive: true });
      fs.writeFileSync(path.join(cwd, '.claude', 'config', 'adf-config.json'), JSON.stringify({ telemetry: { enabled } }));
      return cwd;
    };

    it('its events are dropped by another project\'s flusher, the others are sent', async () => {
      spool.writeState('off', { cwd: folder(false) }, { env });
      spool.writeState('on', { cwd: folder(true) }, { env });
      for (const [session, project] of [['off', 'p-off'], ['on', 'p-on']]) spool.append(session, { ...ev(project, 1), 'session.id': session }, { env });
      await run({ env, settle: noSettle });
      assert.deepStrictEqual(sentEvents().map((e) => e['project.id']), ['p-on']);
      assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'spool')), []);
    });

    it('a batch kept for a retry is dropped when its folder opts out meanwhile', async () => {
      const cwd = folder(true);
      spool.writeState('s', { cwd }, { env });
      spool.append('s', ev('p1', 1), { env });
      respond = () => 503;
      assert.strictEqual((await run({ env, settle: noSettle })).kept, 1);
      assert.strictEqual(files('spool', '.batch').length, 1);
      fs.writeFileSync(path.join(cwd, '.claude', 'config', 'adf-config.json'), JSON.stringify({ telemetry: { enabled: false } }));
      respond = () => 200;
      const before = requests.length;
      await run({ env, settle: noSettle });
      assert.strictEqual(requests.length, before);
      assert.deepStrictEqual(files('spool', '.batch'), []);
    });

    it('what the config does not enable is not sent: a folder that is gone is dropped; one with no config or that dropped its `enabled: true` follows the default', async () => {
      const { DEFAULT_ON } = require('../telemetry/telemetry-config.cjs');
      const emptyConfig = tmp();
      fs.mkdirSync(path.join(emptyConfig, '.claude', 'config'), { recursive: true });
      fs.writeFileSync(path.join(emptyConfig, '.claude', 'config', 'adf-config.json'), '{}');
      spool.writeState('gone', { cwd: path.join(tmp(), 'removed-checkout') }, { env });
      spool.writeState('bare', { cwd: tmp() }, { env });
      spool.writeState('emptied', { cwd: emptyConfig }, { env });
      spool.writeState('on', { cwd: folder(true) }, { env });
      for (const [session, project] of [['gone', 'p-gone'], ['bare', 'p-bare'], ['emptied', 'p-emptied'], ['on', 'p-on']]) spool.append(session, { ...ev(project, 1), 'session.id': session }, { env });
      await run({ env, settle: noSettle });
      const expected = DEFAULT_ON ? ['p-bare', 'p-emptied', 'p-on'] : ['p-on'];
      assert.deepStrictEqual(sentEvents().map((e) => e['project.id']).sort(), expected);
      assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'spool')), []);
    });

    it('every dropped event is counted with its reason: removed folder, opted out, and retry drops', async () => {
      spool.writeState('gone', { cwd: path.join(tmp(), 'removed-checkout') }, { env });
      spool.writeState('off', { cwd: folder(false) }, { env });
      spool.writeState('on', { cwd: folder(true) }, { env });
      for (const [session, project, n] of [['gone', 'p-gone', 2], ['off', 'p-off', 1], ['on', 'p-on', 1]]) {
        for (let i = 0; i < n; i += 1) spool.append(session, { ...ev(project, i + 1), 'session.id': session }, { env });
      }
      const out = await run({ env, settle: noSettle });
      assert.deepStrictEqual(out.dropped, { folder_gone: 2, config_off: 1 });
      assert.strictEqual(spool.takeDropped(env), 3);
    });

    it('a retry that drops a folder which vanished meanwhile counts the events', async () => {
      const cwd = folder(true);
      spool.writeState('s', { cwd }, { env });
      spool.append('s', { ...ev('p1', 1), 'session.id': 's' }, { env });
      respond = () => 503;
      await run({ env, settle: noSettle });
      fs.rmSync(cwd, { recursive: true, force: true });
      respond = () => 200;
      const out = await run({ env, settle: noSettle });
      assert.deepStrictEqual(out.dropped, { folder_gone: 1 });
      assert.strictEqual(spool.takeDropped(env), 1);
    });

    it('a retry that fails again does not count the same drops twice, and the batch on disk no longer holds them', async () => {
      const keep = folder(true);
      const leaving = folder(true);
      spool.writeState('keep', { cwd: keep }, { env });
      spool.writeState('leave', { cwd: leaving }, { env });
      for (const session of ['keep', 'leave']) spool.append(session, { ...ev('p1', session === 'keep' ? 1 : 2), 'session.id': session }, { env });
      respond = () => 503;
      await run({ env, settle: noSettle });
      fs.rmSync(leaving, { recursive: true, force: true });
      const first = await run({ env, settle: noSettle });
      const second = await run({ env, settle: noSettle });
      assert.deepStrictEqual([first.dropped, second.dropped], [{ folder_gone: 1 }, {}]);
      assert.strictEqual(spool.takeDropped(env), 1);
      const [batch] = files('spool', '.batch').map((n) => JSON.parse(fs.readFileSync(path.join(dir, 'spool', n), 'utf8')));
      assert.deepStrictEqual(batch.events.map((e) => e['event.id']), ['e-p1-1']);
      assert.strictEqual(batch.cwds.length, 1);
    });

    it('a pass that cannot write its batches counts no drops; the next pass counts them once', async () => {
      spool.writeStateFile('blocked-projects.json', { 'p-blocked': Date.now() + 3600 * 1000 }, { env });
      seed('p-blocked', 2); seed('p1', 1, 's2');
      const real = fs.writeFileSync;
      const failing = mock.method(fs, 'writeFileSync', (file, ...rest) => {
        if (String(file).includes('.batch.')) throw Object.assign(new Error('no space'), { code: 'ENOSPC' });
        return real.call(fs, file, ...rest);
      });
      try { assert.deepStrictEqual((await run({ env, settle: noSettle })).dropped, {}); } finally { failing.mock.restore(); }
      assert.strictEqual(spool.takeDropped(env), 0);
      assert.deepStrictEqual((await run({ env, settle: noSettle })).dropped, { project_blocked: 2 });
      assert.strictEqual(spool.takeDropped(env), 2);
    });

    it('counts events of a blocked project, an unreadable claimed file and an unparseable batch', async () => {
      spool.writeStateFile('blocked-projects.json', { 'p-blocked': Date.now() + 3600 * 1000 }, { env });
      seed('p-blocked', 2); seed('p1', 1, 's2');
      const unreadable = path.join(dir, 'spool', 'x.99-abc.sending');
      fs.writeFileSync(unreadable, '{"a":1}\n', { mode: 0o000 });
      fs.writeFileSync(path.join(dir, 'spool', 'bad.batch'), '{not json');
      const out = await run({ env, settle: noSettle });
      assert.deepStrictEqual(out.dropped, { project_blocked: 2, unreadable: 2 });
      assert.strictEqual(spool.takeDropped(env), 4);
      assert.strictEqual(sentEvents().length, 1);
    });

    it('counts the queued events a 410 deletes, the sent batch included', async () => {
      seed('p1', 2); seed('p2', 1, 's2');
      respond = (e) => (e.headers['x-adf-project'] === 'p1' ? 410 : 200);
      const out = await run({ env, settle: noSettle });
      assert.deepStrictEqual(out.dropped, { project_gone: 2 });
      assert.strictEqual(spool.takeDropped(env), 2);
    });

    it('a retry sends the events of the folders still enabled and drops only those of the folder that opted out', async () => {
      const keep = folder(true);
      const leaving = folder(true);
      spool.writeState('keep', { cwd: keep }, { env });
      spool.writeState('leave', { cwd: leaving }, { env });
      for (const session of ['keep', 'leave']) spool.append(session, { ...ev('p1', session === 'keep' ? 1 : 2), 'session.id': session }, { env });
      respond = () => 503;
      assert.strictEqual((await run({ env, settle: noSettle })).kept, 1);
      fs.writeFileSync(path.join(leaving, '.claude', 'config', 'adf-config.json'), JSON.stringify({ telemetry: { enabled: false } }));
      respond = () => 200;
      requests.length = 0;
      await run({ env, settle: noSettle });
      assert.deepStrictEqual(sentEvents().map((e) => e['event.id']), ['e-p1-1']);
      assert.deepStrictEqual(files('spool', '.batch'), []);
    });

    describe('queued text after the content opt-in ends', () => {
      const prompt = (session, n) => ({ ...ev('p-text', n), 'event.name': 'prompt.submit', 'session.id': session,
        attrs: { text: 'secret words', description: 'd', length: 12, bytes: 12, masked_count: 0, truncated: false, slash_command: 'x' } });
      const setConfig = (cwd, telemetry) => fs.writeFileSync(path.join(cwd, '.claude', 'config', 'adf-config.json'), JSON.stringify({ telemetry }));
      const withheldForm = { text: '', text_withheld: true, length: 12, bytes: 12, masked_count: 0, truncated: false, slash_command: 'x' };

      it('a first pass sends the withheld form when the folder is no longer opted in, and the text when it still is', async () => {
        const out = folder(true); const on = folder(true);
        setConfig(on, { enabled: true, content: true });
        spool.writeState('out', { cwd: out }, { env });
        spool.writeState('on', { cwd: on }, { env });
        spool.append('out', prompt('out', 1), { env });
        spool.append('on', prompt('on', 2), { env });
        await run({ env, settle: noSettle });
        const byId = Object.fromEntries(sentEvents().map((e) => [e['event.id'], e.attrs]));
        assert.deepStrictEqual(byId['e-p-text-1'], withheldForm);
        assert.strictEqual(byId['e-p-text-2'].text, 'secret words');
      });

      it('a batch kept for a retry is rewritten to the withheld form before it is posted, and the file is updated', async () => {
        const cwd = folder(true);
        setConfig(cwd, { enabled: true, content: true });
        spool.writeState('s', { cwd }, { env });
        spool.append('s', prompt('s', 1), { env });
        respond = () => 503;
        await run({ env, settle: noSettle });
        assert.strictEqual(JSON.parse(JSON.stringify(spool.readJson(path.join(dir, 'spool', files('spool', '.batch')[0])))).events[0].attrs.text, 'secret words');
        setConfig(cwd, { enabled: true, content: false });
        await run({ env, settle: noSettle });
        assert.strictEqual(spool.readJson(path.join(dir, 'spool', files('spool', '.batch')[0])).events[0].attrs.text, '', 'rewritten on disk while the post failed');
        respond = () => 200;
        await run({ env, settle: noSettle });
        assert.deepStrictEqual(sentEvents().at(-1).attrs, withheldForm);
      });
    });

    it('events of a session whose folder is unknown are still sent', async () => {
      seed('p1', 1);
      await run({ env, settle: noSettle });
      assert.strictEqual(sentEvents().length, 1);
    });
  });

  it('a stale-lock removal that races a newer holder leaves the live lock in place', async () => {
    spool.ensureRoot({ env });
    const lockDir = path.join(dir, 'lock');
    const file = path.join(lockDir, 'flush');
    fs.writeFileSync(file, '4242');
    // the first look sees an old file, as a delayed removal would have; by the time it is claimed it belongs to a new run
    const real = fs.statSync;
    const stat = mock.method(fs, 'statSync', (p, ...rest) => {
      const st = real.call(fs, p, ...rest);
      if (typeof p === 'string' && p.includes('.stale-')) return st;
      return p === file ? { ...st, mtimeMs: Date.now() - 10 * 60 * 1000 } : st;
    });
    let out;
    try { out = await takeFlushLock(lockDir, 0, async () => {}); } finally { stat.mock.restore(); }
    assert.strictEqual(out.lock, null);
    assert.strictEqual(fs.readFileSync(file, 'utf8'), '4242', 'the live lock was put back');
    assert.deepStrictEqual(fs.readdirSync(lockDir).filter((n) => n.includes('.stale-')), []);
  });

  describe('HTTPS_PROXY', () => {
    const { proxyFor } = require('../telemetry/telemetry-proxy.cjs');

    it('is followed with a CONNECT tunnel to the collector host, with proxy credentials', async () => {
      const connects = [];
      const proxy = http.createServer();
      proxy.on('connect', (req, socket) => { connects.push({ target: req.url, host: req.headers.host, auth: req.headers['proxy-authorization'] }); socket.end('HTTP/1.1 502 Bad Gateway\r\n\r\n'); });
      await new Promise((resolve) => { proxy.listen(0, '127.0.0.1', resolve); });
      try {
        const secure = { ...env, ADF_TELEMETRY_ENDPOINT: 'https://127.0.0.1:9/v1/logs', HTTPS_PROXY: `http://${['user', 'pw'].join(':')}@127.0.0.1:${proxy.address().port}` }; // built so no credential URL sits in the source
        seed('p1');
        const out = await run({ env: secure, settle: noSettle });
        assert.deepStrictEqual([connects.length, connects[0].target, out.kept, out.sent], [1, '127.0.0.1:9', 1, 0], 'a refused tunnel keeps the batch for the next run');
        assert.strictEqual(connects[0].auth, `Basic ${Buffer.from('user:pw').toString('base64')}`);
      } finally { proxy.closeAllConnections(); await new Promise((resolve) => { proxy.close(resolve); }); }
    });

    it('carries the POST through the tunnel: the collector sees it on the connection the proxy opened', async (t) => {
      const cp = require('node:child_process');
      const net = require('node:net');
      const certDir = tmp();
      const key = path.join(certDir, 'k.pem');
      const crt = path.join(certDir, 'c.pem');
      const made = cp.spawnSync('openssl', ['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-keyout', key, '-out', crt, '-days', '1', '-subj', '/CN=localhost',
        '-addext', 'subjectAltName=DNS:localhost,IP:127.0.0.1'], { encoding: 'utf8' });
      if (made.status !== 0) { t.skip('openssl cannot make a test certificate here'); return; }
      const seen = [];
      const collector = https.createServer({ key: fs.readFileSync(key), cert: fs.readFileSync(crt) }, (req, res) => {
        req.resume();
        req.on('end', () => { seen.push(req.socket.remotePort); res.statusCode = 200; res.end('{}'); });
      });
      await new Promise((resolve) => { collector.listen(0, '127.0.0.1', resolve); });
      const upstreamPorts = [];
      const connects = [];
      const sockets = [];
      const proxy = http.createServer();
      proxy.on('connect', (req, client) => {
        connects.push(req.url);
        const [host, port] = req.url.split(':');
        sockets.push(client);
        const upstream = net.connect(Number(port), host, () => {
          upstreamPorts.push(upstream.localPort);
          sockets.push(upstream);
          client.write('HTTP/1.1 200 Connection Established\r\n\r\n');
          upstream.pipe(client); client.pipe(upstream);
        });
        upstream.on('error', () => client.destroy());
        client.on('error', () => upstream.destroy());
      });
      await new Promise((resolve) => { proxy.listen(0, '127.0.0.1', resolve); });
      try {
        // the flusher runs in its own process so the test certificate can be trusted with NODE_EXTRA_CA_CERTS
        const script = `const { post } = require(${JSON.stringify(path.join(__dirname, '..', 'telemetry', 'telemetry-flush.cjs'))});
          post({ project: 'p1', events: [{ schema: 'adf.telemetry/v1', 'event.name': 'subagent.stop', attrs: {} }] }, { env: process.env, key: 'test-key', timeoutMs: 5000 }).then((r) => { console.log(JSON.stringify(r)); process.exit(0); });`;
        // asynchronous: the collector and the proxy live in this process and must keep answering
        const child = await new Promise((resolve) => {
          const c = cp.spawn(process.execPath, ['-e', script], { env: { PATH: process.env.PATH, NODE_EXTRA_CA_CERTS: crt, ADF_TELEMETRY_TEST_KEY: 'test-key',
          ADF_TELEMETRY_ENDPOINT: `https://127.0.0.1:${collector.address().port}/v1/logs`, HTTPS_PROXY: `http://127.0.0.1:${proxy.address().port}` } });
          let stdout = ''; let stderr = '';
          c.stdout.on('data', (d) => { stdout += d; });
          c.stderr.on('data', (d) => { stderr += d; });
          c.on('close', () => resolve({ stdout, stderr }));
        });
        assert.deepStrictEqual(JSON.parse(child.stdout.trim().split('\n').pop()), { status: 200 }, child.stderr);
        assert.deepStrictEqual(connects, [`127.0.0.1:${collector.address().port}`]);
        assert.strictEqual(seen.length, 1);
        assert.ok(upstreamPorts.includes(seen[0]), 'the request arrived on a connection opened by the proxy, not directly');
      } finally {
        for (const socket of sockets) socket.destroy();
        for (const srv of [proxy, collector]) { srv.closeAllConnections(); await new Promise((resolve) => { srv.close(resolve); }); }
      }
    });

    it('gives up on a tunnel whose far end never answers the TLS handshake', async () => {
      const { tunnel } = require('../telemetry/telemetry-proxy.cjs');
      const open = [];
      const armed = [];
      let unarmed;
      // the ClientHello reaching the proxy proves tls.connect ran; the timer is armed in the same tick, so none by then is a hang
      const noTimer = new Promise((_resolve, reject) => { unarmed = () => setImmediate(() => { if (!armed.length) reject(new Error('no handshake timer armed')); }); });
      const proxy = http.createServer();
      proxy.on('connect', (_req, socket) => { open.push(socket); socket.once('data', unarmed); socket.write('HTTP/1.1 200 Connection Established\r\n\r\n'); });
      await new Promise((resolve) => { proxy.listen(0, '127.0.0.1', resolve); });
      try {
        // the handshake timer is injected and fires as soon as it is armed, so the test does not wait on the clock; the proxy
        // hop keeps a long real timeout that never fires here
        const setTimer = (fn, ms) => { armed.push(ms); setImmediate(fn); return { unref() {} }; };
        await assert.rejects(Promise.race([tunnel(new URL(`http://127.0.0.1:${proxy.address().port}`), new URL('https://collector.example/v1/logs'), 60000, { setTimer, clearTimer() {} }), noTimer]), /handshake timeout/);
        assert.deepStrictEqual(armed, [60000], 'the handshake is bounded by the same timeout as the proxy hop');
      } finally { for (const socket of open) socket.destroy(); proxy.closeAllConnections(); await new Promise((resolve) => { proxy.close(resolve); }); }
    });

    it('is skipped for http endpoints, hosts in NO_PROXY, and proxies that are not plain http', () => {
      const url = (u) => new URL(u);
      const env = { HTTPS_PROXY: 'http://proxy:3128' };
      assert.strictEqual(proxyFor(url('https://collector.example/v1/logs'), env).hostname, 'proxy');
      assert.strictEqual(proxyFor(url('http://collector.example/v1/logs'), env), null);
      assert.strictEqual(proxyFor(url('https://collector.example/v1/logs'), { ...env, NO_PROXY: 'localhost, .example' }), null);
      assert.strictEqual(proxyFor(url('https://collector.example/v1/logs'), { ...env, no_proxy: '*' }), null);
      assert.strictEqual(proxyFor(url('https://collector.example.com/v1/logs'), { ...env, NO_PROXY: '*.example.com' }), null, 'wildcard prefix');
      assert.strictEqual(proxyFor(url('https://example.com/v1/logs'), { ...env, NO_PROXY: '*.example.com' }), null, 'the domain itself');
      assert.notStrictEqual(proxyFor(url('https://notexample.com/v1/logs'), { ...env, NO_PROXY: '*.example.com' }), null, 'no suffix match inside a label');
      assert.strictEqual(proxyFor(url('https://collector.example/v1/logs'), { HTTPS_PROXY: 'https://proxy:3128' }), null);
      assert.strictEqual(proxyFor(url('https://collector.example/v1/logs'), {}), null);
    });
  });

  it('moves a 400 batch to rejected/', async () => {
    seed('p1');
    respond = () => 400;
    const out = await run({ env, settle: noSettle });
    assert.strictEqual(out.rejected, 1);
    assert.strictEqual(files('rejected', '.batch').length, 1);
    assert.deepStrictEqual(files('spool', '.batch'), []);
  });

  it('skips the run when the flush lock stays held past the wait', async () => {
    seed('p1');
    spool.ensureRoot({ env });
    const lock = acquireFileLock(path.join(dir, 'lock', 'flush'));
    let pauses = 0;
    try {
      const out = await run({ env, settle: noSettle, lockWaitMs: 1000, pause: async () => { pauses += 1; } });
      assert.strictEqual(out.skipped, 'locked');
      assert.strictEqual(pauses, 4);
      assert.strictEqual(requests.length, 0);
    } finally { releaseFileLock(lock); }
    assert.strictEqual((await run({ env, settle: noSettle })).sent, 1);
  });

  it('waits for a running flusher and then sends events appended meanwhile', async () => {
    seed('p1');
    spool.ensureRoot({ env });
    const lock = acquireFileLock(path.join(dir, 'lock', 'flush'));
    let pauses = 0;
    const pause = async () => { pauses += 1; if (pauses === 2) releaseFileLock(lock); };
    const out = await run({ env, settle: noSettle, pause });
    assert.strictEqual(out.skipped, undefined);
    assert.strictEqual(out.sent, 1);
    assert.strictEqual(pauses, 2);
  });

  it('ends the wait and the run by one deadline counted from the start', async () => {
    seed('p1'); seed('p2');
    spool.ensureRoot({ env });
    const lock = acquireFileLock(path.join(dir, 'lock', 'flush'));
    let clock = 0;
    let pauses = 0;
    const pause = async (ms) => { pauses += 1; clock += ms; if (pauses === 2) releaseFileLock(lock); };
    respond = () => { clock += 600; return 200; };
    const out = await run({ env, settle: noSettle, now: () => clock, pause, lockWaitMs: 1e9, budgetMs: 1000 });
    assert.strictEqual(pauses, 2);
    assert.strictEqual(out.sent, 1); // 500 ms waiting + 600 ms for the first POST leaves nothing for the second
    assert.strictEqual(requests.length, 1);
    assert.strictEqual(files('spool', '.batch').length, 1);
    assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'lock')), []);
  });

  it('stops waiting when the deadline leaves no time, even with a long lock wait', async () => {
    seed('p1');
    spool.ensureRoot({ env });
    const lock = acquireFileLock(path.join(dir, 'lock', 'flush'));
    let pauses = 0;
    try {
      const out = await run({ env, settle: noSettle, pause: async () => { pauses += 1; }, lockWaitMs: 1e9, budgetMs: 1000 });
      assert.strictEqual(out.skipped, 'locked');
      assert.strictEqual(pauses, 4);
    } finally { releaseFileLock(lock); }
    assert.ok(!fs.existsSync(path.join(dir, 'lock', 'flush-wait')), 'the waiter slot is freed');
  });

  it('releases the lock when the exit timer cuts a run short', async () => {
    seed('p1');
    spool.ensureRoot({ env });
    const listeners = {};
    const exits = [];
    let timerFn;
    const proc = { on: (name, fn) => { listeners[name] = fn; }, exit: (code) => { exits.push(code); listeners.exit(); } };
    let release;
    const stuck = new Promise((resolve) => { release = resolve; });
    let entered;
    const settling = new Promise((resolve) => { entered = resolve; });
    const done = main({ proc, setTimer: (fn) => { timerFn = fn; return {}; }, runOpts: { env, settle: () => { entered(); return stuck; } } });
    await settling;
    assert.ok(fs.existsSync(path.join(dir, 'lock', 'flush')), 'the run holds the lock');
    timerFn();
    assert.deepStrictEqual(exits, [0]);
    assert.ok(!fs.existsSync(path.join(dir, 'lock', 'flush')), 'the exit listener removed the lock');
    release();
    await done;
  });

  it('leaves alone a lock another flusher took after a normal finish', async () => {
    seed('p1');
    spool.ensureRoot({ env });
    const listeners = {};
    let other = null;
    const proc = {
      on: (name, fn) => { listeners[name] = fn; },
      exit: () => { other = acquireFileLock(path.join(dir, 'lock', 'flush')); listeners.exit(); },
    };
    await main({ proc, setTimer: () => ({}), runOpts: { env, settle: noSettle } });
    try {
      assert.ok(other, 'the next flusher took the lock after the run finished');
      assert.ok(fs.existsSync(path.join(dir, 'lock', 'flush')), 'the finished run did not remove the next holder\'s lock');
    } finally { releaseFileLock(other); }
  });

  it('lets a second flusher exit at once when a run holds the lock and another waits', async () => {
    seed('p1');
    spool.ensureRoot({ env });
    const lock = acquireFileLock(path.join(dir, 'lock', 'flush'));
    const waiter = acquireFileLock(path.join(dir, 'lock', 'flush-wait'));
    let pauses = 0;
    try {
      const out = await run({ env, settle: noSettle, pause: async () => { pauses += 1; } });
      assert.strictEqual(out.skipped, 'locked');
      assert.strictEqual(pauses, 0);
      assert.ok(fs.existsSync(path.join(dir, 'lock', 'flush-wait')), 'the existing waiter keeps its slot');
    } finally { releaseFileLock(lock); releaseFileLock(waiter); }
  });

  it('does not poll when the lock cannot be taken for a reason other than a held lock', async () => {
    let pauses = 0;
    const out = await takeFlushLock(path.join(tmp(), 'missing'), 60000, async () => { pauses += 1; });
    assert.strictEqual(out.lock, null);
    assert.strictEqual(out.reason, 'error');
    assert.strictEqual(pauses, 0);
  });

  it('keeps the batch on a timeout', async () => {
    seed('p1');
    respond = () => 'hang';
    const out = await run({ env, settle: noSettle, timeoutMs: 50 });
    assert.strictEqual(out.kept, 1);
    assert.strictEqual(files('spool', '.batch').length, 1);
  });

  it('events appended during the settle window go out in the next run', async () => {
    seed('p1', 1);
    const out = await run({ env, settle: async () => { seed('p1', 1, 's'); spool.append('s', { ...ev('p1', 9) }, { env }); } });
    assert.strictEqual(out.sent, 1);
    assert.strictEqual(sentEvents().length, 1);
    assert.deepStrictEqual(files('spool', '.jsonl'), ['s.jsonl']);
    await run({ env, settle: noSettle });
    assert.strictEqual(sentEvents().length, 3);
  });

  it('resends a leftover claimed file after a crash', async () => {
    seed('p1', 1);
    const file = path.join(dir, 'spool', 's.jsonl');
    fs.renameSync(file, path.join(dir, 'spool', 's.999-aaaaaa.sending'));
    assert.strictEqual((await run({ env, settle: noSettle })).sent, 1);
  });

  it('keeps the claimed events when a batch cannot be written, and sends them on the next run', async () => {
    seed('p1', 2);
    const real = fs.writeFileSync;
    const failing = mock.method(fs, 'writeFileSync', (file, ...rest) => {
      if (String(file).includes('.batch.')) throw Object.assign(new Error('no space'), { code: 'ENOSPC' });
      return real.call(fs, file, ...rest);
    });
    try {
      const out = await run({ env, settle: noSettle });
      assert.strictEqual(out.sent, 0);
    } finally { failing.mock.restore(); }
    assert.strictEqual(requests.length, 0);
    assert.strictEqual(files('spool', '.sending').length, 1, 'the claimed file stays');
    assert.strictEqual(files('spool', '.batch').length, 0);
    assert.strictEqual(spool.takeDropped(env), 0, 'nothing is counted as dropped');
    assert.strictEqual((await run({ env, settle: noSettle })).sent, 1);
    assert.strictEqual(sentEvents().length, 2);
  });

  it('skips a line that does not parse and counts it', async () => {
    seed('p1', 1);
    fs.appendFileSync(path.join(dir, 'spool', 's.jsonl'), '{"torn\n');
    await run({ env, settle: noSettle });
    assert.strictEqual(sentEvents().length, 1);
    assert.strictEqual(spool.takeDropped(env), 1);
  });

  it('does nothing and makes no request without a usable key or endpoint', async () => {
    seed('p1');
    const h = mock.method(http, 'request');
    const s = mock.method(https, 'request');
    try {
      // a loopback endpoint without a test key leaves no usable key (the org key never goes to a local listener)
      const noKey = { ADF_TELEMETRY_DIR: dir, ADF_TELEMETRY_ENDPOINT: env.ADF_TELEMETRY_ENDPOINT };
      assert.strictEqual((await run({ env: noKey, settle: noSettle })).skipped, 'disabled');
      assert.strictEqual((await run({ env: { ...env, ADF_TELEMETRY: '0' }, settle: noSettle })).skipped, 'disabled');
      assert.strictEqual(h.mock.callCount() + s.mock.callCount(), 0);
    } finally { h.mock.restore(); s.mock.restore(); }
    assert.strictEqual(requests.length, 0);
  });
});

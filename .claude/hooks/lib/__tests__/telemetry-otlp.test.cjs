'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert');
const { toOtlpLogs, buildRequest } = require('../telemetry/telemetry-otlp.cjs');

const ev = (name, extra = {}) => ({ schema: 'adf.telemetry/v1', 'event.name': name, 'event.id': `id-${name}`, ts: '2026-11-26T01:02:03.456Z', attrs: {}, ...extra });

describe('telemetry-otlp', () => {
  it('one log record per event with the event JSON as body', () => {
    const events = [ev('prompt.submit', { attrs: { text: 'hi "there"\n' } }), ev('turn.stop')];
    const body = toOtlpLogs(events);
    const resource = body.resourceLogs[0];
    assert.deepStrictEqual(resource.resource.attributes, [{ key: 'service.name', value: { stringValue: 'adf' } }]);
    const records = resource.scopeLogs[0].logRecords;
    assert.strictEqual(records.length, 2);
    assert.deepStrictEqual(JSON.parse(records[0].body.stringValue), events[0]);
    assert.deepStrictEqual(records[0].attributes, [
      { key: 'event.name', value: { stringValue: 'prompt.submit' } },
      { key: 'adf.schema', value: { stringValue: 'adf.telemetry/v1' } },
    ]);
    assert.strictEqual(records[0].timeUnixNano, String(Date.UTC(2026, 10, 26, 1, 2, 3, 456) * 1e6));
  });

  it('survives an unparsable timestamp', () => {
    assert.match(toOtlpLogs([ev('x', { ts: 'nope' })]).resourceLogs[0].scopeLogs[0].logRecords[0].timeUnixNano, /^\d+$/);
  });

  it('header and event body carry the same ASCII project id when the id is not ASCII', () => {
    const id = 'https://git.example.com/team/dự-án';
    const events = [ev('turn.stop', { 'project.id': id })];
    const body = toOtlpLogs(events);
    const sent = JSON.parse(body.resourceLogs[0].scopeLogs[0].logRecords[0].body.stringValue);
    const header = buildRequest('http://127.0.0.1:4318/v1/logs', 'k', id, Buffer.from('{}')).options.headers['X-ADF-Project'];
    assert.strictEqual(sent['project.id'], header);
    assert.match(header, /^[\x20-\x7e]+$/);
    assert.strictEqual(decodeURIComponent(header), id);
    assert.strictEqual(events[0]['project.id'], id, 'the spooled event is not modified');
  });

  it('an ASCII or missing project id is left alone in the body', () => {
    const ascii = ev('turn.stop', { 'project.id': 'https://github.com/o/r%20x' });
    const none = ev('turn.stop', { 'project.id': null });
    const records = toOtlpLogs([ascii, none]).resourceLogs[0].scopeLogs[0].logRecords;
    assert.strictEqual(JSON.parse(records[0].body.stringValue)['project.id'], 'https://github.com/o/r%20x');
    assert.strictEqual(JSON.parse(records[1].body.stringValue)['project.id'], null);
  });

  it('buildRequest sets headers and encodes a non-ASCII project id', () => {
    const body = Buffer.from('{}');
    const r = buildRequest('http://127.0.0.1:4318/v1/logs', 'k', 'proj/é', body);
    assert.strictEqual(r.options.headers['X-ADF-Project'], encodeURIComponent('proj/é'));
    assert.strictEqual(r.options.headers['Content-Type'], 'application/json');
    assert.strictEqual(r.options.headers['Content-Length'], 2);
    assert.strictEqual(r.options.port, '4318');
    assert.strictEqual(buildRequest('http://127.0.0.1/v1/logs', 'k', null, body).options.headers['X-ADF-Project'], 'unknown');
  });
});

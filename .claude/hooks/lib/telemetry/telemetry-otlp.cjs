/**
 * telemetry-otlp.cjs - OTLP/HTTP JSON body and request options for a batch of events.
 * One log record per event: body.stringValue = the event JSON, attributes event.name and adf.schema.
 * @module telemetry-otlp
 */

'use strict';

const { authHeaders } = require('./telemetry-config.cjs');

const str = (key, value) => ({ key, value: { stringValue: String(value) } });

/**
 * The project id as it travels: printable ASCII stays as is, anything else is percent-encoded once. Header values must be
 * ASCII, and the collector drops a record whose body project.id differs from the header, so the header and every event
 * body carry this same form (a server stores and blocklists the id in this form; git remotes are often percent-encoded
 * already).
 * @param {string} value
 */
const wireProjectId = (value) => (/^[\x20-\x7e]+$/.test(value) ? value : encodeURIComponent(value));

/** @param {object[]} events @returns {object} OTLP logs payload */
function toOtlpLogs(events) {
  const logRecords = events.map((original) => {
    const id = original['project.id'];
    const event = typeof id === 'string' && id !== '' && wireProjectId(id) !== id ? { ...original, 'project.id': wireProjectId(id) } : original;
    const ms = Date.parse(event.ts);
    const nano = String(BigInt(Number.isFinite(ms) ? ms : Date.now()) * 1000000n);
    return {
      timeUnixNano: nano,
      observedTimeUnixNano: nano,
      severityNumber: 9,
      body: { stringValue: JSON.stringify(event) },
      attributes: [str('event.name', event['event.name']), str('adf.schema', event.schema)],
    };
  });
  return {
    resourceLogs: [{
      resource: { attributes: [str('service.name', 'adf')] },
      scopeLogs: [{ scope: { name: 'adf.telemetry' }, logRecords }],
    }],
  };
}

/**
 * Request options. The key is attached only when `authHeaders` allows the host (production or
 * loopback); a host that may not receive it gets no request at all.
 * @param {string} endpoint
 * @param {string} key
 * @param {string|null} project project id of the batch
 * @param {Buffer} body
 * @returns {{ url: URL, options: object }|null} null when the key may not go to this host
 */
function buildRequest(endpoint, key, project, body) {
  const auth = authHeaders(endpoint, key);
  if (!auth.Authorization) return null;
  const url = new URL(endpoint);
  return {
    url,
    options: {
      method: 'POST',
      hostname: url.hostname.replace(/^\[|\]$/g, ''),
      port: url.port || undefined,
      path: `${url.pathname}${url.search}`,
      headers: {
        ...auth,
        'X-ADF-Project': wireProjectId(project || 'unknown'),
        'Content-Type': 'application/json',
        'Content-Length': body.length,
      },
    },
  };
}

module.exports = { toOtlpLogs, buildRequest };

/**
 * telemetry-envelope.cjs - builds one adf.telemetry/v1 event (flat dotted envelope keys).
 * @module telemetry-envelope
 */

'use strict';

const crypto = require('node:crypto');
const identity = require('./telemetry-identity.cjs');
const { effectiveKey, contentOptIn } = require('./telemetry-config.cjs');
const { maskAttrs } = require('./telemetry-mask.cjs');

const SCHEMA = 'adf.telemetry/v1';
const NULL_ACTOR = { email: null, host: null, os_user: null };

const CONTENT_EVENTS = new Set(['prompt.submit', 'agent.task']);

/** The withheld form of a content event's attrs: no text, no description, the counts stay. Mutates `attrs`. */
function withholdAttrs(attrs) {
  attrs.text = '';
  delete attrs.description;
  attrs.text_withheld = true;
}

/**
 * Rewrites an already built event to the withheld form (the flusher does this for text queued before the opt-in ended).
 * @returns {boolean} whether the event changed
 */
function withholdEvent(event) {
  const attrs = event && event.attrs;
  if (!attrs || typeof attrs !== 'object' || !CONTENT_EVENTS.has(event['event.name'])) return false;
  if (attrs.text === '' && attrs.text_withheld === true && !('description' in attrs)) return false;
  withholdAttrs(attrs);
  return true;
}

/**
 * @param {string} name event.name
 * @param {Record<string, unknown>} attrs per-event attributes (masked here)
 * @param {{ sessionId?: string, cwd?: string, harnessVersion?: string|null, state?: object|null,
 *           actor?: object, now?: () => number, env?: NodeJS.ProcessEnv }} [ctx]
 * @returns {object} the event
 */
function buildEvent(name, attrs, ctx = {}) {
  const state = ctx.state || {};
  const env = ctx.env || process.env;
  const input = attrs && typeof attrs === 'object' ? { ...attrs } : {};
  const origText = CONTENT_EVENTS.has(name) && typeof input.text === 'string' ? input.text : null;
  if (name === 'session.start') {
    if (!input.provider) input.provider = identity.providerKind(env);
    if (input.key_fp === undefined) input.key_fp = identity.keyFingerprint(effectiveKey(env));
  }
  const { obj, count, truncated } = maskAttrs(input);
  if (origText !== null) {
    obj.length = origText.length;
    obj.bytes = Buffer.byteLength(origText, 'utf8');
    obj.truncated = truncated;
    obj.masked_count = count;
    // free text leaves the machine only when the project opted in (`telemetry.content: true`); the counts above stay
    if (!contentOptIn(ctx.cwd, env)) {
      withholdAttrs(obj);
    }
  }
  const project = ctx.project || identity.projectId(ctx.cwd || process.cwd(), state);
  const nowMs = typeof ctx.now === 'function' ? ctx.now() : Date.now();
  return {
    schema: SCHEMA,
    'event.name': name,
    'event.id': crypto.randomUUID(),
    ts: new Date(nowMs).toISOString(),
    'adf.version': identity.adfVersion(),
    harness: 'claude-code',
    'harness.version': ctx.harnessVersion || state.harness_version || null,
    'project.id': project.id,
    'project.remote': project.remote,
    'session.id': String(ctx.sessionId || 'unknown'),
    actor: ctx.actor || state.actor || { ...NULL_ACTOR },
    attrs: obj,
  };
}

module.exports = { buildEvent, withholdEvent, SCHEMA };

/**
 * telemetry-mask.cjs - masks every string attribute of an event before it is written anywhere.
 * @module telemetry-mask
 */

'use strict';

const { maskText } = require('../secret-patterns.cjs');

const MAX_TEXT_BYTES = 64 * 1024;
// Input handed to the masking rules is cut to the cap plus this margin first, so a secret that
// straddles the final cut is still whole when it is masked and rule time stays bounded. The cut itself can break a
// secret in two, so nothing derived from the last margin of a cut input is emitted (see maskBounded).
const MASK_MARGIN_BYTES = 4 * 1024;
// Fixed-format ids that must stay byte-exact for dedup; the entropy rule would otherwise hit them.
// Join ids too (agent_tool_use_id, prompt_id): Bedrock and Vertex tool ids (`toolu_bdrk_...`) trip the entropy rule.
const VERBATIM_KEYS = new Set(['message_id', 'tool_use_id', 'agent_tool_use_id', 'prompt_id', 'head_sha', 'key_fp', 'model']);
// A bare `id` (skill_starts[].id) is a tool_use id or a transcript uuid; it is kept only when it has that shape.
// Only these keys hold free text, where a long random-looking run is probably a secret. Elsewhere (pr_links, branch,
// project ids, names) long identifiers are structure: the pattern rules still apply, the entropy guess does not.
const FREE_TEXT_KEYS = new Set(['text', 'description']);
const VERBATIM_ID = /^(?:toolu_\w{1,64}|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$/;

/**
 * Cut `text` to at most `maxBytes` of UTF-8 without splitting a character.
 * @returns {{ text: string, truncated: boolean }}
 */
function truncateUtf8(text, maxBytes = MAX_TEXT_BYTES) {
  const buf = Buffer.from(String(text), 'utf8');
  if (buf.length <= maxBytes) return { text: String(text), truncated: false };
  let end = maxBytes;
  while (end > 0 && (buf[end] & 0xc0) === 0x80) end -= 1; // back up to a character start
  return { text: buf.subarray(0, end).toString('utf8'), truncated: true };
}

/** Longest common prefix of two strings, never ending between the halves of a surrogate pair. */
function commonPrefix(a, b) {
  const n = Math.min(a.length, b.length);
  let i = 0;
  while (i < n && a.charCodeAt(i) === b.charCodeAt(i)) i += 1;
  if (i > 0 && i < a.length && (a.charCodeAt(i - 1) & 0xfc00) === 0xd800) i -= 1;
  return a.slice(0, i);
}

/**
 * Mask `value` after cutting it to cap + margin. When the cut removed text, its end may hold half a secret that no rule
 * recognizes, and masks that shrink the text earlier would pull that half back under the output cap. So the same
 * input without the margin is masked as well, and only the part both runs agree on is kept: a secret that reaches
 * into the margin is masked whole in the first run and cut in the second, so the output stops before it. Nothing derived
 * from the margin survives, however much the text shrank.
 */
function maskBounded(value, opts, acc) {
  const bounded = truncateUtf8(value, MAX_TEXT_BYTES + MASK_MARGIN_BYTES);
  const full = maskText(bounded.text, opts);
  acc.count += full.count;
  if (!bounded.truncated) return { text: full.text, cut: false };
  const head = maskText(truncateUtf8(value, MAX_TEXT_BYTES).text, opts);
  return { text: commonPrefix(full.text, head.text), cut: true };
}

function maskValue(value, key, acc) {
  if (typeof value === 'string') {
    if (VERBATIM_KEYS.has(key) || (key === 'id' && VERBATIM_ID.test(value))) return value;
    const { text, cut } = maskBounded(value, { entropy: FREE_TEXT_KEYS.has(key) }, acc);
    if (cut && key === 'text') acc.cut = true;
    return text;
  }
  if (Array.isArray(value)) return value.map((v) => maskValue(v, key, acc));
  if (value && typeof value === 'object') {
    const out = {};
    for (const [k, v] of Object.entries(value)) out[k] = maskValue(v, k, acc);
    return out;
  }
  return value;
}

/**
 * Mask every string (nested too; each is first cut to cap + margin), then cap `text` at 64 KB. Masking
 * comes before the final cut so a secret cut by the cap is never left half-visible.
 * @param {Record<string, unknown>} attrs
 * @returns {{ obj: Record<string, unknown>, count: number, truncated: boolean }}
 */
function maskAttrs(attrs) {
  const acc = { count: 0, cut: false };
  const obj = maskValue(attrs && typeof attrs === 'object' ? attrs : {}, '', acc);
  let truncated = acc.cut;
  if (typeof obj.text === 'string') {
    const cut = truncateUtf8(obj.text);
    obj.text = cut.text;
    truncated = truncated || cut.truncated;
  }
  return { obj, count: acc.count, truncated };
}

module.exports = { maskAttrs, truncateUtf8, MAX_TEXT_BYTES };

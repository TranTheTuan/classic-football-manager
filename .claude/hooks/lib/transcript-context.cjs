'use strict';

/**
 * transcript-context.cjs - what the context of each prompt was made of, read from the transcript Claude Code writes.
 * Used by transcript-delta.cjs for the main thread; sync, fail soft, never throws. Sizes and counts only: no text,
 * path, tool, skill or server name leaves this module.
 *
 * Record types relied on (internal to Claude Code, may be renamed by a release; a missing one lowers `context_status`):
 * - `api-request-shape` {shapeHash, shape:{system:[{text}], tools:[]}}: once per distinct request shape
 * - `api-request` {shapeHash}: one per model request, written before the assistant line it produced
 * - `attachment` of type instructions (files[{type, content}]), skill_listing, agent_listing_delta,
 *   mcp_instructions_delta, deferred_tools_delta, hook_additional_context, hook_success, and any other type
 * - `system` subtype compact_boundary: the compacted context re-sends its attachments, so the sums start over
 * An entry is made once per prompt, at the first assistant message that answers it: `total_tokens` is the real input
 * size of that request; the listing sizes (instruction files, skills, agents, MCP, deferred tools) are what is in context
 * now (transcript-context-lists.cjs: re-sent entries replace, removals subtract), hook and other attachment text is
 * summed since the session start or the last compaction.
 * Characters are sent as they are: turning them into tokens is the server's job.
 * `context_status`: ok (request shape and attachments seen), partial (no attachment seen), unavailable (no shape).
 * @module transcript-context
 */

const { emptyLists, loadLists, applyListing, summarize } = require('./transcript-context-lists.cjs');

const MAX_SHAPES = 8;
const { PROMPT_ID } = require('./telemetry-values.cjs');
const { promptLine, isSyntheticLine } = require('./transcript-prompt-line.cjs');
// Attachments that duplicate what the request shape or another attachment already counts
const NOT_COUNTED = new Set(['prompt_snapshot', 'deferred_tools_record']);
const SUMS = ['hook_context_chars', 'other_attachment_chars'];

const promptId = (v) => (typeof v === 'string' && PROMPT_ID.test(v) ? v : null);
const count = (v) => (Number.isInteger(v) && v >= 0 ? v : 0);
const len = (v) => (typeof v === 'string' ? v.length : 0);
const sumLen = (list) => (Array.isArray(list) ? list.reduce((n, s) => n + len(s) + 1, 0) : 0);
const object = (v) => (v && typeof v === 'object' && !Array.isArray(v) ? v : {});

/**
 * The promptId of a user line that starts a prompt of the developer (transcript-prompt-line.cjs: typed commands of any
 * kind included, built-ins too); else null.
 */
function genuinePromptId(entry) {
  return promptLine(entry) ? promptId(entry.promptId) : null;
}

function fresh() {
  return { sums: Object.fromEntries(SUMS.map((k) => [k, 0])), lists: emptyLists(), seen: 0 };
}

/** @param {object} [saved] `state()` of the previous read */
function createContextTracker(saved) {
  const s = object(saved);
  const state = { shapes: {}, shape_hash: typeof s.shape_hash === 'string' ? s.shape_hash : null, ...fresh(),
    pending: promptId(s.pending), done: promptId(s.done) };
  for (const [hash, shape] of Object.entries(object(s.shapes)).slice(-MAX_SHAPES)) {
    state.shapes[hash] = { system_chars: count(object(shape).system_chars), tools_count: count(object(shape).tools_count), tools_chars: count(object(shape).tools_chars) };
  }
  for (const k of SUMS) state.sums[k] = count(object(s.sums)[k]);
  state.lists = loadLists(s.lists);
  state.seen = count(s.seen);
  const prompts = [];

  function addShape(entry) {
    const shape = object(entry.shape);
    if (typeof entry.shapeHash !== 'string' || !entry.shapeHash) return;
    const system = Array.isArray(shape.system) ? shape.system : [];
    const tools = Array.isArray(shape.tools) ? shape.tools : [];
    delete state.shapes[entry.shapeHash];
    state.shapes[entry.shapeHash] = {
      system_chars: system.reduce((n, b) => n + (typeof b === 'string' ? b.length : len(object(b).text)), 0),
      tools_count: tools.length,
      tools_chars: tools.length ? JSON.stringify(tools).length : 0,
    };
    for (const old of Object.keys(state.shapes).slice(0, -MAX_SHAPES)) delete state.shapes[old];
  }

  /** Fold one attachment: listings into the "in context now" maps, hook text and other attachments into running sums. */
  function addAttachment(a) {
    const sums = state.sums;
    state.seen += 1;
    if (applyListing(state.lists, a)) return;
    switch (a.type) {
      case 'hook_additional_context': sums.hook_context_chars += Array.isArray(a.content) ? sumLen(a.content) : len(a.content); break;
      // hook_success holds model-visible text only in `content` (empty for PreToolUse and PostToolUse, whose `stdout` is not shown);
      // a Stop hook that blocks shows its reason to the model
      case 'hook_success': sums.hook_context_chars += len(a.content); break;
      case 'hook_blocking_error': sums.hook_context_chars += len(object(a.blockingError).blockingError); break;
      default: if (!NOT_COUNTED.has(a.type)) sums.other_attachment_chars += JSON.stringify(a).length;
    }
  }

  function promptEntry(usage) {
    const shape = state.shapes[state.shape_hash];
    const read = count(usage.cache_read_input_tokens);
    const created = count(usage.cache_creation_input_tokens);
    const status = !shape ? 'unavailable' : state.seen > 0 ? 'ok' : 'partial';
    return { prompt_id: state.pending, total_tokens: count(usage.input_tokens) + read + created, cache_read_tokens: read, cache_creation_tokens: created,
      ...(shape || {}), ...summarize(state.lists), ...state.sums, context_status: status };
  }

  /** @param {object} entry parsed transcript line of the main thread (fork copies already skipped by the caller) */
  function observe(entry) {
    if (!entry || typeof entry !== 'object' || entry.isSidechain === true || isSyntheticLine(entry)) return;
    const message = object(entry.message);
    switch (entry.type) {
      case 'api-request-shape': addShape(entry); break;
      case 'api-request': if (typeof entry.shapeHash === 'string' && entry.shapeHash) state.shape_hash = entry.shapeHash; break;
      case 'attachment': addAttachment(object(entry.attachment)); break;
      case 'system': if (entry.subtype === 'compact_boundary') Object.assign(state, fresh()); break;
      case 'user': {
        const id = genuinePromptId(entry);
        if (id && id !== state.done) state.pending = id;
        break;
      }
      case 'assistant':
        if (state.pending && typeof message.id === 'string' && message.id && message.usage && typeof message.usage === 'object') {
          prompts.push(promptEntry(message.usage));
          state.done = state.pending;
          state.pending = null;
        }
        break;
      default:
    }
  }

  return { observe, prompts: () => prompts, state: () => state };
}

module.exports = { createContextTracker, genuinePromptId };

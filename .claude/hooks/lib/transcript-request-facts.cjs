'use strict';

/**
 * transcript-request-facts.cjs - per model request facts for a usage row, read from the transcript lines.
 * Used by transcript-delta.cjs; sync, fail soft, never throws. No content: ids, short enums and counts only.
 *
 * One usage row is one model request: each assistant line carries `requestRef`, the `id` of the `api-request` line
 * written for it, and the same file holds both (main and subagent files each have their own). Facts, all optional:
 * - `prompt_id`: latest genuine prompt line of the thread (built-in commands such as /init included, so it agrees with
 *   transcript-context.cjs), else the prompt current at the call that spawned a subagent
 * - `thread`: main | subagent
 * - `query_source`: `api-request.querySource` of the request
 * - `effort`, `attribution_skill` (Claude Code's own attribution of the request to a skill), `thinking_ms`
 * @module transcript-request-facts
 */

const { genuinePromptId } = require('./transcript-context.cjs');

const MAX_REQUESTS = 50; // api-request ids kept per thread: enough for the requests in flight across a read boundary
const MAX_THREADS = 64;
const { PROMPT_ID } = require('./telemetry-values.cjs');

const text = (v, max) => (typeof v === 'string' && v ? v.slice(0, max) : null);

/**
 * @param {{ prompts?: Record<string, string>, sources?: Record<string, Record<string, string>> }} [saved] `state()` of the previous read
 */
function createRequestFacts(saved) {
  // request id -> query source, per thread (ids mean something only inside the file that wrote them); saved with the offsets so
  // a read that ends between an api-request line and the assistant line it produced still finds the source
  const sources = {};
  const savedSources = saved && typeof saved.sources === 'object' && saved.sources ? saved.sources : {};
  for (const [key, ids] of Object.entries(savedSources)) {
    if (!ids || typeof ids !== 'object') continue;
    sources[key] = Object.fromEntries(Object.entries(ids).filter(([, v]) => typeof v === 'string' && v.length <= 64).slice(-MAX_REQUESTS));
  }
  const sourcesOf = (key) => sources[key] || (sources[key] = {});
  // latest prompt per thread, kept apart from the skill tracker: a built-in command such as /init is a prompt here
  // (as in transcript-context.cjs) although it never starts or ends a skill
  const prompts = {};
  const savedPrompts = Object.entries(saved && typeof saved.prompts === 'object' && saved.prompts ? saved.prompts : {}).filter(([, id]) => typeof id === 'string' && PROMPT_ID.test(id));
  for (const [thread, id] of [...savedPrompts.filter(([t]) => t !== 'main').slice(-(MAX_THREADS - 1)), ...savedPrompts.filter(([t]) => t === 'main')]) prompts[thread] = id;

  // ids a usage row of this read has used: not saved again, so the state holds only requests still waiting for their assistant line
  const matched = new Map();

  return {
    /** Local state to save with the offsets: the latest prompt and the request sources per thread that no usage row has used yet. */
    state() {
      for (const [key, ids] of matched) for (const id of ids) if (sources[key]) delete sources[key][id];
      matched.clear();
      for (const key of Object.keys(sources)) if (Object.keys(sources[key]).length === 0) delete sources[key];
      const keys = Object.keys(sources);
      for (const old of keys.filter((k) => k !== 'main').slice(0, Math.max(0, keys.length - MAX_THREADS))) delete sources[old];
      return { prompts, sources };
    },

    /** Remember the query source of an `api-request` line (bounded, oldest dropped). */
    onEntry(entry, thread) {
      let prompt = thread && genuinePromptId(entry);
      // the first line of a subagent file names the prompt that spawned it, even when it is a meta line (forked skills)
      if (!prompt && thread && thread.subagent && !prompts[thread.key] && entry && entry.type === 'user' && typeof entry.promptId === 'string' && PROMPT_ID.test(entry.promptId)) prompt = entry.promptId;
      if (prompt && prompts[thread.key] !== prompt) {
        delete prompts[thread.key];
        prompts[thread.key] = prompt;
        // oldest first, never the main thread
        const others = Object.keys(prompts).filter((k) => k !== 'main');
        for (const old of others.slice(0, Math.max(0, others.length - (MAX_THREADS - 1)))) delete prompts[old];
      }
      if (!entry || entry.type !== 'api-request' || typeof entry.id !== 'string') return;
      const source = text(entry.querySource, 64);
      if (!source) return;
      const own = sourcesOf(thread ? thread.key : 'main');
      delete own[entry.id];
      own[entry.id] = source;
      for (const old of Object.keys(own).slice(0, -MAX_REQUESTS)) delete own[old];
    },

    /** The prompt a request of this thread belongs to (built-in commands included); null when none is known. */
    promptOf(thread) {
      const prompt = prompts[thread.key] || (thread.subagent && thread.inheritedPrompt ? thread.inheritedPrompt() : null);
      return typeof prompt === 'string' && PROMPT_ID.test(prompt) ? prompt : null;
    },

    /**
     * @param {object} entry assistant line
     * @param {{ subagent: boolean, key: string, inheritedPrompt?: () => string|null }} thread
     */
    facts(entry, thread) {
      const out = { thread: thread.subagent ? 'subagent' : 'main' };
      const prompt = this.promptOf(thread);
      if (prompt) out.prompt_id = prompt;
      const source = typeof entry.requestRef === 'string' ? (sources[thread.key] || {})[entry.requestRef] : null;
      if (source) {
        out.query_source = source;
        if (!matched.has(thread.key)) matched.set(thread.key, new Set());
        matched.get(thread.key).add(entry.requestRef);
      }
      const effort = text(entry.effort, 16);
      if (effort) out.effort = effort;
      const skill = text(entry.attributionSkill, 64);
      if (skill) out.attribution_skill = skill;
      if (Number.isInteger(entry.thinkingDurationMs) && entry.thinkingDurationMs >= 0) out.thinking_ms = entry.thinkingDurationMs;
      return out;
    },
  };
}

module.exports = { createRequestFacts };

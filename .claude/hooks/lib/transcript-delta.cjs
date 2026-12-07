'use strict';

/**
 * transcript-delta.cjs - incremental read of a Claude Code session transcript for usage telemetry.
 * Re-exported by transcript-parser.cjs as `readTranscriptDelta`. Sync, fail soft, never throws.
 *
 * Rules:
 * - one assistant line per content block, all lines of a message share `message.id` and `usage`:
 *   one usage entry per id
 * - lines copied by `--fork-session` carry `requestSessionId` != `sessionId`: skipped
 * - subagent turns and tools live only in `<transcript minus .jsonl>/subagents/agent-*.jsonl`
 * - the offset of each file advances only to the end of the last complete line
 * - the task text of each Agent/Task call (`agentTasks`, once per call id): transcript-agent-tasks.cjs
 * - skill starts and their trigger (slash, model, skill, subagent): transcript-skill-starts.cjs; its per-thread state
 *   is returned as `skillState` and goes back in with the offsets
 * - the context structure of each prompt (`promptContexts`, main thread only): transcript-context.cjs; its state is
 *   returned as `contextState`. Large `api-request-blob` lines are skipped unparsed.
 * - request facts of each usage row (prompt, thread, query source, effort, skill, thinking time): transcript-request-facts.cjs
 * @module transcript-delta
 */

const fs = require('fs');
const path = require('path');
const { createSkillTracker, subagentThread } = require('./transcript-skill-starts.cjs');
const { createContextTracker } = require('./transcript-context.cjs');
const { createRequestFacts } = require('./transcript-request-facts.cjs');
const { isSyntheticLine } = require('./transcript-prompt-line.cjs');
const { readLines, MAX_READ_BYTES } = require('./transcript-read-lines.cjs');

const MAIN = 'main';
const MAX_PR_LINKS = 20;
// Tool calls whose result has not been read yet are kept in session state (id -> tool name) so a later step can still match them
const MAX_PENDING_TOOLS = 200;
const BLOB_LINE = '{"type":"api-request-blob"';
// A GitHub pull request lives under owner/repo; a GitLab merge request under group[/subgroup...]/project (up to 5 levels), with an optional `-/`
const PR_URL = /https:\/\/([A-Za-z0-9.-]+)\/(?:([\w.-]+\/[\w.-]+)\/(?:-\/)?(pull)|((?:(?!-\/)[\w.-]+\/){1,5}(?!-\/)[\w.-]+)\/(?:-\/)?(merge_requests))\/(\d+)(?![\w])/g;

/** Saved pending tool calls (id -> name) as a Map, bounded and checked. */
function loadPendingTools(saved) {
  const map = new Map();
  const entries = saved && typeof saved === 'object' && !Array.isArray(saved) ? Object.entries(saved) : [];
  for (const [id, name] of entries.slice(-MAX_PENDING_TOOLS)) if (typeof name === 'string' && name && id.length <= 128) map.set(id, name.slice(0, 64));
  return map;
}

/** Pending tool calls to save: the newest MAX_PENDING_TOOLS, oldest dropped. */
const pendingToolState = (map) => Object.fromEntries([...map].slice(-MAX_PENDING_TOOLS));

const count = (value) => (Number.isInteger(value) && value >= 0 ? value : 0);

function resultText(content) {
  if (typeof content === 'string') return content;
  if (!Array.isArray(content)) return '';
  return content.map((c) => (c && typeof c.text === 'string' ? c.text : '')).join('\n');
}

/** `thinking_tokens` only when Claude Code writes it, so an absent value is not read as zero. */
function thinking(u) {
  const t = u.output_tokens_details && u.output_tokens_details.thinking_tokens;
  return Number.isInteger(t) && t >= 0 ? { thinking_tokens: t } : {};
}

/** Per-request facts (prompt, thread, query source, effort, skill, thinking time); never throws. */
function requestFacts(entry, acc) {
  try { return acc.requests.facts(entry, acc.thread); } catch { return {}; }
}

/** Fold one parsed line into the accumulator. */
function applyEntry(entry, acc) {
  if (!entry || typeof entry !== 'object') return;
  if (entry.requestSessionId && entry.sessionId && entry.requestSessionId !== entry.sessionId) return;
  if (typeof entry.version === 'string' && entry.version) acc.version = entry.version;
  // an error line Claude Code wrote itself is not a model request: no usage row, request fact, answer or tool call
  if (isSyntheticLine(entry)) return;
  try { acc.skills.onEntry(entry, acc.thread); } catch { /* skill starts are best effort */ }
  try { acc.requests.onEntry(entry, acc.thread); } catch { /* request facts are best effort */ }
  if (!acc.thread.subagent) try { acc.context.observe(entry); } catch { /* context structure is best effort */ }
  const message = entry.message;
  const content = message && Array.isArray(message.content) ? message.content : [];
  if (entry.type === 'assistant' && message && typeof message.id === 'string' && message.id) {
    const u = message.usage;
    if (u && typeof u === 'object') {
      acc.usage.set(message.id, {
        message_id: message.id,
        model: typeof message.model === 'string' ? message.model : '',
        input_tokens: count(u.input_tokens),
        output_tokens: count(u.output_tokens),
        cache_creation_input_tokens: count(u.cache_creation_input_tokens),
        cache_read_input_tokens: count(u.cache_read_input_tokens),
        ...thinking(u),
        ...requestFacts(entry, acc),
      });
    } else if (!acc.usage.has(message.id)) {
      acc.partial = true;
    }
  }
  for (const block of content) {
    if (!block || typeof block !== 'object') continue;
    if (entry.type === 'assistant' && block.type === 'tool_use' && block.id && typeof block.name === 'string' && block.name) {
      const tool = { tool_use_id: String(block.id), tool: block.name, is_error: false };
      const input = block.input && typeof block.input === 'object' ? block.input : {};
      if (block.name === 'Skill' && typeof input.skill === 'string' && input.skill) tool.skill = input.skill;
      if ((block.name === 'Agent' || block.name === 'Task') && typeof input.subagent_type === 'string' && input.subagent_type) tool.subagent_type = input.subagent_type;
      if (!acc.tools.has(tool.tool_use_id)) {
        acc.tools.set(tool.tool_use_id, tool);
        acc.pendingTools.set(tool.tool_use_id, tool.tool);
      }
    } else if (entry.type === 'user' && block.type === 'tool_result' && block.tool_use_id) {
      const id = String(block.tool_use_id);
      let tool = acc.tools.get(id);
      // the call was read in an earlier step: its row is out already, and one more row with the error is merged by id (any error wins)
      if (!tool && acc.pendingTools.has(id)) tool = { tool_use_id: id, tool: acc.pendingTools.get(id), is_error: false, late: true };
      if (!tool) continue;
      acc.pendingTools.delete(id);
      if (block.is_error === true) tool.is_error = true;
      if (tool.late && tool.is_error) acc.tools.set(id, { tool_use_id: id, tool: tool.tool, is_error: true });
      if (tool.tool === 'Bash') collectPrLinks(resultText(block.content), acc);
    }
  }
}

/** Only URLs rebuilt from a parsed match are kept. */
function collectPrLinks(text, acc) {
  for (const m of text.matchAll(PR_URL)) {
    if (acc.prLinks.size >= MAX_PR_LINKS) return;
    acc.prLinks.add(`https://${m[1].toLowerCase()}/${m[2] || m[4]}/${m[3] || m[5]}/${m[6]}`);
  }
}

/** Parse one file's new lines into `acc`; returns the new offset or null when unreadable. */
function readFile(file, offset, acc) {
  // every file of one step draws on the same byte budget; what does not fit is read by a later step
  const got = readLines(file, offset, Math.max(1, Math.min(acc.maxBytes, acc.budget)));
  if (!got) return null;
  acc.budget -= got.bytes;
  if (got.more) acc.more = true;
  let valid = 0;
  let invalid = 0;
  for (const line of got.lines) {
    if (line.startsWith(BLOB_LINE)) { valid += 1; continue; }
    let entry;
    try { entry = JSON.parse(line); } catch { invalid += 1; continue; }
    valid += 1;
    applyEntry(entry, acc);
  }
  acc.valid += valid;
  acc.invalid += invalid;
  return got.offset;
}

/** A file that exists but could not be opened leaves its bytes unread: the next step reads on (`more`). */
function unreadBytes(file, offset, acc) {
  try { if (fs.statSync(file).size > offset) acc.more = true; } catch { /* no such file: nothing to read */ }
}

/** @returns {Array<{ key: string, file: string }>|null} null when the folder cannot be listed */
function subagentFiles(transcriptPath) {
  const dir = path.join(transcriptPath.replace(/\.jsonl$/, ''), 'subagents');
  try {
    return fs.readdirSync(dir).filter((n) => /^agent-.+\.jsonl$/.test(n)).sort().map((n) => ({ key: n, file: path.join(dir, n) }));
  } catch {
    return null;
  }
}

/**
 * Read what was appended to a transcript and its subagent files since `offsets`.
 * @param {string} transcriptPath main transcript (`.jsonl`)
 * @param {Record<string, number>} [offsets] per file: `main` and one entry per `agent-*.jsonl`
 * @param {{ skillState?: object, contextState?: object, requestState?: object, toolState?: object, projectDir?: string, maxReadBytes?: number, maxTotalBytes?: number }} [opts] `skillState` as returned by the previous read;
 *   `projectDir` locates `.claude/skills` to tell a skill from a built-in slash command
 * @returns {{ usage: object[], tools: object[], skillStarts: object[], agentTasks: object[], skillState: object, promptContexts: object[], contextState: object, requestState: object, toolState: object, prLinks: string[], version: string|null,
 *   status: 'ok'|'partial'|'unavailable', offsets: Record<string, number>, tail: boolean, more: boolean }}
 *   usage: one entry per message id; tools: one per tool_use id; skillStarts: one per start id; `tail` true when a partial line is left;
 *   `more` true when the byte caps left part of a file unread (the next call reads on; status stays 'ok', since nothing is lost); `maxTotalBytes` caps all files of one step together
 */
function readTranscriptDelta(transcriptPath, offsets = {}, opts = {}) {
  const next = { ...(offsets && typeof offsets === 'object' ? offsets : {}) };
  const requests = createRequestFacts(opts && opts.requestState);
  const skills = createSkillTracker(opts && opts.skillState, { projectDir: opts && opts.projectDir, requestPrompt: requests.promptOf });
  const context = createContextTracker(opts && opts.contextState);
  const acc = { more: false, budget: opts && Number.isInteger(opts.maxTotalBytes) && opts.maxTotalBytes > 0 ? opts.maxTotalBytes : Infinity, usage: new Map(), tools: new Map(), pendingTools: loadPendingTools(opts && opts.toolState), prLinks: new Set(), version: null, partial: false, valid: 0, invalid: 0,
    maxBytes: opts && Number.isInteger(opts.maxReadBytes) && opts.maxReadBytes > 0 ? opts.maxReadBytes : MAX_READ_BYTES, skills, context, requests, thread: { key: MAIN, subagent: false } };
  const out = (status, tail = false) => (skills.settle(acc.more), {
    usage: [...acc.usage.values()], tools: [...acc.tools.values()], skillStarts: skills.starts(), agentTasks: skills.tasks(), skillState: skills.state(),
    promptContexts: context.prompts(), contextState: context.state(), requestState: acc.requests.state(), toolState: pendingToolState(acc.pendingTools),
    prLinks: [...acc.prLinks], version: acc.version, status, offsets: next, tail, more: acc.more,
  });
  try {
    if (typeof transcriptPath !== 'string' || !transcriptPath) return out('unavailable');
    const mainOffset = readFile(transcriptPath, count(next[MAIN]), acc);
    if (mainOffset === null) { unreadBytes(transcriptPath, count(next[MAIN]), acc); return out('unavailable'); }
    next[MAIN] = mainOffset;
    // A main slice that stopped before the end leaves Agent and Skill spawn lines unread: the subagent files wait until main
    // has caught up, or their starts would lose the prompt and parent skill the spawn line gives them
    const waitForMain = acc.more;
    let tail = false;
    try { tail = fs.statSync(transcriptPath).size > mainOffset; } catch { /* gone */ }
    const agents = subagentFiles(transcriptPath);
    // Offsets of agent files that are gone do not stay in the saved state forever (only when the folder could be listed)
    if (agents) for (const key of Object.keys(next)) if (key !== MAIN && !agents.some((a) => a.key === key)) delete next[key];
    for (const { key, file } of waitForMain ? [] : agents || []) {
      // a finished agent file whose size equals the saved offset has nothing new: one stat instead of open, fstat and read
      try { if (next[key] !== undefined && fs.statSync(file).size === next[key]) continue; } catch { /* read it below */ }
      if (acc.budget <= 0) { acc.more = true; break; }
      acc.thread = subagentThread(key, file, skills.spawns, skills.spawnPrompts);
      const sub = readFile(file, count(next[key]), acc);
      if (sub === null) { acc.partial = true; unreadBytes(file, count(next[key]), acc); }
      else next[key] = sub;
    }
    if (acc.invalid > 0 && acc.valid === 0) return out('unavailable', tail);
    return out(acc.partial || acc.invalid > 0 ? 'partial' : 'ok', tail);
  } catch {
    return out('unavailable');
  }
}

module.exports = { readTranscriptDelta };

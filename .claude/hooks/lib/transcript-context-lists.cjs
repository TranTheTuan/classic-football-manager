'use strict';

/**
 * transcript-context-lists.cjs - what the listings of a session context hold right now, for transcript-context.cjs.
 * Instruction files, the skill and agent listings, MCP server instructions and deferred tool lines are kept as
 * key -> length, so a re-sent listing replaces what it repeats and a removal takes its entry out: the figures mean
 * "in context now", as `/context` shows it. Keys are short hashes of names and paths, lengths are the only values;
 * the maps live in local session state and nothing in them is ever sent. Each map is bounded.
 * @module transcript-context-lists
 */

const crypto = require('node:crypto');

const KINDS = ['files', 'skills', 'agents', 'mcp', 'deferred'];
const MAX_ENTRIES = 600;
const FILE_TYPES = new Set(['Project', 'User', 'Local', 'Managed', 'AutoMem']);

const key = (...parts) => `k${crypto.createHash('sha1').update(parts.join('\0')).digest('hex').slice(0, 12)}`;
const len = (v) => (typeof v === 'string' ? v.length : 0);
const array = (v) => (Array.isArray(v) ? v : []);
const object = (v) => (v && typeof v === 'object' && !Array.isArray(v) ? v : {});
const natural = (v) => (Number.isInteger(v) && v >= 0 ? v : 0);

function emptyLists() {
  return Object.fromEntries(KINDS.map((k) => [k, {}]));
}

/** Rebuild saved lists, dropping anything that is not a bounded length. */
function loadLists(saved) {
  const lists = emptyLists();
  for (const kind of KINDS) {
    for (const [k, v] of Object.entries(object(object(saved)[kind])).slice(-MAX_ENTRIES)) {
      if (kind === 'files') {
        if (Array.isArray(v) && (FILE_TYPES.has(v[0]) || v[0] === 'Other')) lists.files[k] = [v[0], natural(v[1])];
      } else {
        lists[kind][k] = natural(v);
      }
    }
  }
  return lists;
}

function put(map, k, value) {
  delete map[k];
  map[k] = value;
  for (const old of Object.keys(map).slice(0, -MAX_ENTRIES)) delete map[old];
}

const clear = (map) => { for (const k of Object.keys(map)) delete map[k]; };

/** key -> line length (+1 for the newline) for `names[i]` with its `lines[i]`, else the name itself. */
function putLines(map, names, lines) {
  array(names).forEach((name, i) => { if (typeof name === 'string') put(map, key(name), len(array(lines)[i] ?? name) + 1); });
}

const removeNames = (map, names) => { for (const n of array(names)) if (typeof n === 'string') delete map[key(n)]; };

/** @returns {boolean} true when `a` was a listing attachment and has been folded in */
function applyListing(lists, a) {
  const initial = a.isInitial !== false;
  switch (a.type) {
    case 'instructions':
      for (const f of array(a.files)) {
        const type = FILE_TYPES.has(object(f).type) ? f.type : 'Other';
        put(lists.files, key(object(f).path, object(f).type), [type, len(object(f).content)]);
      }
      return true;
    case 'skill_listing': {
      if (initial) clear(lists.skills);
      const names = array(a.names).filter((n) => typeof n === 'string');
      // the listing is one text: each skill takes an equal share of it
      const share = names.length ? Math.round(len(a.content) / names.length) : 0;
      for (const n of names) put(lists.skills, key(n), share);
      return true;
    }
    case 'agent_listing_delta':
      if (initial) clear(lists.agents);
      putLines(lists.agents, a.addedTypes, a.addedLines);
      removeNames(lists.agents, a.removedTypes);
      return true;
    case 'mcp_instructions_delta':
      putLines(lists.mcp, a.addedNames, a.addedBlocks);
      removeNames(lists.mcp, a.removedNames);
      return true;
    case 'deferred_tools_delta':
      putLines(lists.deferred, a.addedNames, a.addedLines);
      removeNames(lists.deferred, a.removedNames);
      return true;
    default:
      return false;
  }
}

const total = (map) => Object.values(map).reduce((n, v) => n + v, 0);

/** The listing figures of a prompt entry. */
function summarize(lists) {
  const instruction_files = {};
  let instructions_chars = 0;
  for (const [type, chars] of Object.values(lists.files)) {
    instruction_files[type] = (instruction_files[type] || 0) + 1;
    instructions_chars += chars;
  }
  return { instruction_files, instructions_chars, skills_count: Object.keys(lists.skills).length, skills_chars: total(lists.skills), agents_chars: total(lists.agents),
    mcp_chars: total(lists.mcp), deferred_tools_count: Object.keys(lists.deferred).length, deferred_tools_chars: total(lists.deferred) };
}

module.exports = { emptyLists, loadLists, applyListing, summarize };

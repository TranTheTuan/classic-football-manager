'use strict';

/**
 * transcript-skill-starts.cjs - which skills started in a session transcript, and what started them.
 * Used by transcript-delta.cjs; sync, fail soft, never throws.
 *
 * Trigger of a start:
 * - `slash`: a user line holding `<command-name>/x</command-name>` where x is a skill (an installed skill folder or
 *   a plugin skill `a:b` whose plugin has `skills/b/SKILL.md`; a plugin command `commands/b.md` is a command); built-in commands (/clear, /compact ...) and custom commands are not skills.
 *   The id is the transcript line `uuid`.
 * - `model`: a `Skill` tool call while no skill is active in that thread. The id is the tool_use id.
 * - `skill`: a `Skill` tool call while another skill is active in that thread (`parent_skill` = the active one).
 * Other typed commands: a custom command (a `.claude/commands/<name>.md` file) or an MCP prompt (`mcp__...`) is a real
 * prompt and ends the active skill; built-ins (/clear, /compact ...) do not. A compaction summary line is never a prompt.
 * Agent/Task calls also yield `tasks` (see transcript-agent-tasks.cjs), each once: ids already sent are kept in state.
 * A start in a subagent file has `thread: 'subagent'`, `agent_type` and `agent_tool_use_id` (the Agent/Skill call that
 * spawned it) from `agent-<id>.meta.json`, and `parent_skill` = the skill active in the main thread when that call was
 * made, when it was seen; `agent_parent_skill` is the same skill and, unlike `parent_skill`, stays set when the start
 * inside the subagent was itself called from another skill.
 * `prompt_id` of a start or task = the `promptId` of the latest genuine prompt line of its thread: a human prompt or a
 * typed skill/custom command (the lines that also end the active skill), the id the UserPromptSubmit hook gives as
 * `prompt_id`. Compaction summaries, task notifications, meta/wakeup lines, other sessions' messages and tool results
 * start turns of their own but never update it. A subagent thread takes the `promptId` of its first line (the spawning
 * prompt), else the main-thread prompt current at the Agent/Skill call that spawned it.
 * The active skill of a thread is set by a start and cleared by a genuine user prompt. It is kept in `state`
 * (saved with the file offsets) so a read that resumes mid-file keeps the right parent.
 * @module transcript-skill-starts
 */

const fs = require('fs');
const os = require('os');
const path = require('path');

const { buildAgentTask, markSent } = require('./transcript-agent-tasks.cjs');
const { realpathLoose, relativePosix, insideRoot } = require('./path-containment.cjs');

const MAX_SPAWNS = 50;
// A spawn whose subagent file has not been read yet (the step stopped on its byte budget) is kept past MAX_SPAWNS; this bounds the saved state
const MAX_PENDING_SPAWNS = 2000;
const MAX_THREADS = 64;
const SKILL_NAME = /^[A-Za-z0-9][\w.-]*(?::[\w.-]+)?$/;
const { promptLine } = require('./transcript-prompt-line.cjs');
const { PROMPT_ID, str } = require('./telemetry-values.cjs');
const MAX_AGENT_TYPE = 64;

/**
 * Classify a typed command name: 'skill' (`a:b` plugin, or a folder with SKILL.md in the project, an ancestor or the
 * home folder), 'command' (a custom command file or an MCP prompt) or 'other' (built-in or unknown).
 */
function createSkillLookup(projectDir) {
  const claudeHome = () => process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), '.claude');
  // `child` is strictly below `root` by real path: `..` segments, symlinks and a sibling like `plugins-evil` do not count
  const within = (root, child) => insideRoot(relativePosix(realpathLoose(path.resolve(root)), realpathLoose(path.resolve(child))));
  let installs; // undefined = not read yet, null = no readable registry
  // Install folders of one plugin: keys `plugin@marketplace` of plugins/installed_plugins.json, whose value is a list of
  // installs (v2) or one install (v1), each with an `installPath`
  const pluginDirs = (plugin) => {
    if (installs === undefined) {
      try { installs = JSON.parse(fs.readFileSync(path.join(claudeHome(), 'plugins', 'installed_plugins.json'), 'utf8')).plugins || {}; } catch { installs = null; }
    }
    return Object.entries(installs || {}).filter(([key]) => key.split('@')[0] === plugin)
      .flatMap(([, value]) => (Array.isArray(value) ? value : [value]).map((i) => i && i.installPath).filter((d) => typeof d === 'string' && d && path.isAbsolute(d) && within(path.join(claudeHome(), 'plugins'), d)));
  };
  // Skill folders of an install: `skills/` unless `.claude-plugin/plugin.json` names others in its `skills` field
  // (a path or a list of paths, kept inside the install folder)
  const skillRoots = (dir) => {
    let custom = [];
    try {
      const field = JSON.parse(fs.readFileSync(path.join(dir, '.claude-plugin', 'plugin.json'), 'utf8')).skills;
      custom = (Array.isArray(field) ? field : [field]).filter((v) => typeof v === 'string' && v);
    } catch { /* no manifest */ }
    const roots = [path.join(dir, 'skills'), ...custom.map((c) => path.resolve(dir, c))];
    return roots.filter((r) => path.resolve(r) === path.resolve(dir) || within(dir, r));
  };
  const pluginKind = (name) => {
    const [plugin, rest] = [name.slice(0, name.indexOf(':')), name.slice(name.indexOf(':') + 1)];
    if (!rest || /^\.+$/.test(rest) || rest.includes(':')) return 'other';
    const dirs = pluginDirs(plugin);
    // without a readable registry nothing can be checked, so a plugin command is not mistaken for a skill
    if (installs === null) return 'other';
    if (dirs.some((d) => skillRoots(d).some((r) => fs.existsSync(path.join(r, rest, 'SKILL.md'))))) return 'skill';
    if (dirs.some((d) => fs.existsSync(path.join(d, 'commands', `${rest}.md`)))) return 'command';
    return 'other';
  };
  const roots = [];
  let dir = typeof projectDir === 'string' && projectDir ? path.resolve(projectDir) : null;
  for (let i = 0; dir && i < 8; i += 1) {
    roots.push(path.join(dir, '.claude', 'skills'));
    const up = path.dirname(dir);
    dir = up === dir ? null : up;
  }
  try { roots.push(path.join(claudeHome(), 'skills')); } catch { /* no home */ }
  const cache = new Map();
  return (name) => {
    if (!SKILL_NAME.test(name)) return 'other';
    if (!cache.has(name)) {
      let kind = 'other';
      if (name.includes(':')) kind = pluginKind(name);
      else if (roots.some((r) => fs.existsSync(path.join(r, name, 'SKILL.md')))) kind = 'skill';
      else if (name.startsWith('mcp__') || roots.some((r) => fs.existsSync(path.join(path.dirname(r), 'commands', `${name}.md`)))) kind = 'command';
      cache.set(name, kind);
    }
    return cache.get(name);
  };
}

/**
 * @param {{ threads?: Record<string, string>, spawns?: Record<string, string>, prompts?: Record<string, string>, sent?: string[] }} [saved] state from the last read
 * @param {{ projectDir?: string, requestPrompt?: (thread: object) => string|null }} [opts] `requestPrompt`: the prompt of the request facts (agent calls and their subagents use it)
 */
function createSkillTracker(saved, opts = {}) {
  const state = {
    threads: { ...(saved && typeof saved.threads === 'object' && saved.threads ? saved.threads : {}) },
    spawns: { ...(saved && typeof saved.spawns === 'object' && saved.spawns ? saved.spawns : {}) },
    prompts: { ...(saved && typeof saved.prompts === 'object' && saved.prompts ? saved.prompts : {}) },
    spawnPrompts: { ...(saved && typeof saved.spawnPrompts === 'object' && saved.spawnPrompts ? saved.spawnPrompts : {}) },
    sent: saved && Array.isArray(saved.sent) ? saved.sent.filter((id) => typeof id === 'string') : [],
  };
  const tasks = new Map();
  const starts = new Map();
  const classify = createSkillLookup(opts.projectDir);

  // Oldest first, but never the main thread: many subagent files in one prompt must not make it forget its own prompt or skill
  const trim = (map, max) => { const keys = Object.keys(map).filter((k) => k !== 'main'); const room = max - (map.main === undefined ? 0 : 1); for (const old of keys.slice(0, Math.max(0, keys.length - room))) delete map[old]; };
  const setActive = (key, skill) => {
    delete state.threads[key];
    if (skill) { state.threads[key] = skill; trim(state.threads, MAX_THREADS); }
  };

  const setPrompt = (key, id) => {
    if (typeof id !== 'string' || !PROMPT_ID.test(id) || state.prompts[key] === id) return;
    delete state.prompts[key];
    state.prompts[key] = id;
    trim(state.prompts, MAX_THREADS);
  };

  const promptOf = (thread) => state.prompts[thread.key] || (thread.subagent && thread.inheritedPrompt ? thread.inheritedPrompt() : null);
  // The prompt an Agent call belongs to is the one its requests carry (built-in commands included), not the skill prompt
  const spawnPromptOf = (thread) => (opts.requestPrompt ? opts.requestPrompt(thread) : promptOf(thread));
  const rememberSpawn = (callId, thread) => {
    const id = spawnPromptOf(thread);
    if (id) { delete state.spawnPrompts[callId]; state.spawnPrompts[callId] = id; }
  };

  function add(thread, id, skill, trigger, parent) {
    if (!id || starts.has(id)) return;
    const start = { id, skill, trigger, thread: thread.subagent ? 'subagent' : 'main' };
    const promptId = promptOf(thread);
    if (promptId) start.prompt_id = promptId;
    const spawnParent = thread.subagent ? thread.parent() : null;
    const parentSkill = trigger === 'skill' ? parent : spawnParent;
    if (parentSkill) start.parent_skill = parentSkill;
    if (thread.subagent) {
      const agentType = thread.agentType();
      if (agentType) start.agent_type = agentType.slice(0, MAX_AGENT_TYPE);
      const spawnId = thread.spawnId();
      if (spawnId) start.agent_tool_use_id = spawnId;
      if (spawnParent) start.agent_parent_skill = spawnParent;
    }
    starts.set(id, start);
  }

  /**
   * @param {object} entry parsed transcript line (fork copies already skipped by the caller)
   * @param {{ key: string, subagent: boolean, agentType?: () => string|null, spawnId?: () => string|null, parent?: () => string|null }} thread
   */
  function onEntry(entry, thread) {
    const content = entry.message && entry.message.content;
    // first line of a subagent file: the prompt that spawned it
    if (entry.type === 'user' && thread.subagent && !state.prompts[thread.key]) setPrompt(thread.key, entry.promptId);
    const line = entry.type === 'user' ? promptLine(entry) : null;
    if (line) {
      // a typed command: only a skill or a custom command is a prompt here (built-ins such as /init and /clear are not);
      // a subagent file has no typed commands
      if (line.kind === 'command') {
        if (thread.subagent) return;
        const kind = classify(line.command);
        if (kind !== 'other') setPrompt(thread.key, entry.promptId);
        if (kind === 'skill') { setActive(thread.key, line.command); add(thread, typeof entry.uuid === 'string' ? entry.uuid : null, line.command, 'slash', null); }
        else if (kind === 'command') setActive(thread.key, null);
        return;
      }
      setActive(thread.key, null);
      setPrompt(thread.key, entry.promptId);
    } else if (entry.type === 'assistant' && Array.isArray(content)) {
      for (const block of content) {
        if (!block || block.type !== 'tool_use' || !block.id) continue;
        const input = block.input && typeof block.input === 'object' ? block.input : {};
        if (block.name === 'Skill' && typeof input.skill === 'string' && input.skill) {
          const active = state.threads[thread.key] || null;
          add(thread, String(block.id), input.skill, active ? 'skill' : 'model', active);
          setActive(thread.key, input.skill);
          // a forked skill runs as a subagent whose meta toolUseId is this call's id
          state.spawns[String(block.id)] = input.skill;
          rememberSpawn(String(block.id), thread);
        } else if (block.name === 'Agent' || block.name === 'Task') {
          const parentSkill = !thread.subagent ? state.threads[thread.key] || null : null;
          rememberSpawn(String(block.id), thread);
          if (parentSkill) state.spawns[String(block.id)] = parentSkill;
          const task = buildAgentTask(block, { promptId: spawnPromptOf(thread), parentSkill });
          if (task && !tasks.has(task.agent_tool_use_id) && !state.sent.includes(task.agent_tool_use_id)) {
            tasks.set(task.agent_tool_use_id, task);
            markSent(state.sent, task.agent_tool_use_id);
          }
        }
      }
    }
  }

  /**
   * End of a step: bound the spawn maps. They are trimmed here, not per spawn line, because the subagent files of the
   * step are read after main; when part of a file stayed unread (`pending`) the spawns waiting for it are kept, up to MAX_PENDING_SPAWNS.
   */
  function settle(pending) {
    const max = pending ? MAX_PENDING_SPAWNS : MAX_SPAWNS;
    trim(state.spawns, max);
    trim(state.spawnPrompts, max);
  }

  return { onEntry, settle, starts: () => [...starts.values()], tasks: () => [...tasks.values()], state: () => state, spawns: state.spawns, spawnPrompts: state.spawnPrompts };
}

/** Thread descriptor for a subagent file; reads `agent-<id>.meta.json` only when a start needs it. */
function subagentThread(key, file, spawns, prompts = {}) {
  let meta;
  const read = () => {
    if (meta === undefined) {
      try { meta = JSON.parse(fs.readFileSync(file.replace(/\.jsonl$/, '.meta.json'), 'utf8')) || {}; } catch { meta = {}; }
    }
    return meta;
  };
  return {
    key,
    subagent: true,
    agentType: () => str(read().agentType),
    spawnId: () => str(read().toolUseId),
    parent: () => spawns[str(read().toolUseId)] || null,
    inheritedPrompt: () => prompts[str(read().toolUseId)] || null,
  };
}

module.exports = { createSkillTracker, subagentThread };

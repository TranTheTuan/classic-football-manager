'use strict';

const { describe, it, after } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { readTranscriptDelta } = require('../transcript-parser.cjs');

const SID = '11111111-1111-4111-8111-111111111111';
let seq = 0;
const tempRoots = [];
after(() => { for (const d of tempRoots) fs.rmSync(d, { recursive: true, force: true }); });
const uuid = () => `00000000-0000-4000-8000-${String(++seq).padStart(12, '0')}`;

const slash = (name, extra = {}) => ({ type: 'user', uuid: uuid(), sessionId: SID, message: { role: 'user', content: `<command-message>${name}</command-message>\n<command-name>/${name}</command-name>\n<command-args></command-args>` }, ...extra });
const prompt = (text = 'neutral request', extra = {}) => ({ type: 'user', uuid: uuid(), sessionId: SID, origin: { kind: 'human' }, message: { role: 'user', content: text }, ...extra });
const toolUse = (name, input, id = `toolu_${uuid()}`) => ({ type: 'assistant', uuid: uuid(), sessionId: SID, message: { id: `msg_${id}`, role: 'assistant', content: [{ type: 'tool_use', id, name, input }], usage: { input_tokens: 1, output_tokens: 1 } } });
const skillCall = (skill, id) => toolUse('Skill', { skill }, id);
const result = (id) => ({ type: 'user', uuid: uuid(), sessionId: SID, message: { role: 'user', content: [{ type: 'tool_result', tool_use_id: id, content: 'ok' }] } });
const notification = () => ({ type: 'user', uuid: uuid(), sessionId: SID, origin: { kind: 'task-notification' }, message: { role: 'user', content: '<task-notification>\n<task-id>a1</task-id>\n</task-notification>' } });

const lines = (entries) => entries.map((e) => `${JSON.stringify(e)}\n`).join('');

/** A project with the given skills installed and a transcript with `entries`. */
function setup(entries, { skills = ['adf-cook', 'adf-plan', 'adf-docs'], commands = [], subagents = {} } = {}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-skill-starts-'));
  tempRoots.push(root);
  for (const name of skills) {
    fs.mkdirSync(path.join(root, '.claude', 'skills', name), { recursive: true });
    fs.writeFileSync(path.join(root, '.claude', 'skills', name, 'SKILL.md'), '---\nname: x\n---\n');
  }
  for (const name of commands) {
    fs.mkdirSync(path.join(root, '.claude', 'commands'), { recursive: true });
    fs.writeFileSync(path.join(root, '.claude', 'commands', `${name}.md`), 'do it\n');
  }
  const transcript = path.join(root, 'session.jsonl');
  fs.writeFileSync(transcript, lines(entries));
  for (const [id, { meta, entries: subEntries }] of Object.entries(subagents)) {
    const dir = path.join(root, 'session', 'subagents');
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, `agent-${id}.jsonl`), lines(subEntries));
    if (meta) fs.writeFileSync(path.join(dir, `agent-${id}.meta.json`), JSON.stringify(meta));
  }
  return { root, transcript, read: (offsets, skillState) => readTranscriptDelta(transcript, offsets, { skillState, projectDir: root }) };
}

describe('skill starts', () => {
  it('many subagent threads in one prompt never evict the main thread\'s prompt or active skill', () => {
    const { createSkillTracker } = require('../transcript-skill-starts.cjs');
    const tracker = createSkillTracker(null, {});
    const main = { key: 'main', subagent: false };
    tracker.onEntry(prompt('p', { promptId: '00000000-0000-4000-8000-0000000000a1' }), main);
    tracker.onEntry(skillCall('adf-plan', 'toolu_M'), main);
    for (let i = 0; i < 80; i += 1) {
      const thread = { key: `agent-${i}.jsonl`, subagent: true, agentType: () => null, spawnId: () => null, parent: () => null };
      tracker.onEntry({ type: 'user', uuid: `u${i}`, promptId: `sub-${i}`, message: { role: 'user', content: 'x' } }, thread);
    }
    const state = tracker.state();
    assert.strictEqual(state.prompts.main, '00000000-0000-4000-8000-0000000000a1');
    assert.strictEqual(state.threads.main, 'adf-plan');
    assert.ok(Object.keys(state.prompts).length <= 64);
  });

  it('a typed /skill is a slash start keyed by the line uuid; the skill is active for the next Skill call', () => {
    const line = slash('adf-cook');
    const t = setup([line]);
    assert.deepStrictEqual(t.read().skillStarts, [{ id: line.uuid, skill: 'adf-cook', trigger: 'slash', thread: 'main' }]);
  });

  it('built-in commands, custom commands and unknown names are not skills', () => {
    const t = setup([slash('clear'), slash('compact'), slash('my-custom-command'), prompt()]);
    assert.deepStrictEqual(t.read().skillStarts, []);
  });

  describe('plugin commands typed as plugin:name', () => {
    const configDirs = [];
    const savedConfigDir = process.env.CLAUDE_CONFIG_DIR;
    after(() => { if (savedConfigDir === undefined) delete process.env.CLAUDE_CONFIG_DIR; else process.env.CLAUDE_CONFIG_DIR = savedConfigDir; });

    /** A Claude config folder with one installed plugin that has the given skill and command files. */
    function installPlugin({ skills = [], commands = [] }) {
      const home = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-plugins-'));
      configDirs.push(home);
      tempRoots.push(home);
      const installPath = path.join(home, 'plugins', 'cache', 'market', 'vendor', '1.0.0');
      fs.mkdirSync(installPath, { recursive: true });
      for (const n of skills) { fs.mkdirSync(path.join(installPath, 'skills', n), { recursive: true }); fs.writeFileSync(path.join(installPath, 'skills', n, 'SKILL.md'), '---\nname: x\n---\n'); }
      for (const n of commands) { fs.mkdirSync(path.join(installPath, 'commands'), { recursive: true }); fs.writeFileSync(path.join(installPath, 'commands', `${n}.md`), 'do it\n'); }
      fs.writeFileSync(path.join(home, 'plugins', 'installed_plugins.json'), JSON.stringify({ version: 2, plugins: { 'vendor@market': [{ scope: 'user', installPath, version: '1.0.0' }] } }));
      process.env.CLAUDE_CONFIG_DIR = home;
    }

    it('a skill of an installed plugin counts, and is active for the next Skill call', () => {
      installPlugin({ skills: ['thing'] });
      const t = setup([slash('vendor:thing'), skillCall('adf-plan', 'toolu_P')]);
      assert.deepStrictEqual(t.read().skillStarts.map((s) => [s.skill, s.trigger, s.parent_skill]), [['vendor:thing', 'slash', undefined], ['adf-plan', 'skill', 'vendor:thing']]);
    });

    it('a plugin command, an unknown plugin or an unknown name is not a skill and never becomes a parent', () => {
      installPlugin({ skills: ['thing'], commands: ['cmd'] });
      const t = setup([slash('vendor:cmd'), slash('vendor:missing'), slash('other:thing'), slash('vendor:..'), skillCall('adf-plan', 'toolu_P')]);
      assert.deepStrictEqual(t.read().skillStarts.map((s) => [s.skill, s.trigger, s.parent_skill]), [['adf-plan', 'model', undefined]]);
    });

    it('user-level skills are looked up in the same Claude config folder the plugins are', () => {
      installPlugin({ skills: ['unrelated'] });
      fs.mkdirSync(path.join(process.env.CLAUDE_CONFIG_DIR, 'skills', 'my-user-skill'), { recursive: true });
      fs.writeFileSync(path.join(process.env.CLAUDE_CONFIG_DIR, 'skills', 'my-user-skill', 'SKILL.md'), '---\nname: x\n---\n');
      assert.deepStrictEqual(setup([slash('my-user-skill')], { skills: [] }).read().skillStarts.map((s) => [s.skill, s.trigger]), [['my-user-skill', 'slash']]);
    });

    it('a v1 registry (one install object per plugin) and a plugin.json `skills` path are understood', () => {
      installPlugin({ skills: [] });
      const home = process.env.CLAUDE_CONFIG_DIR;
      const reg = JSON.parse(fs.readFileSync(path.join(home, 'plugins', 'installed_plugins.json'), 'utf8'));
      const [install] = reg.plugins['vendor@market'];
      fs.mkdirSync(path.join(install.installPath, '.claude-plugin'), { recursive: true });
      fs.mkdirSync(path.join(install.installPath, 'custom', 'special'), { recursive: true });
      fs.writeFileSync(path.join(install.installPath, 'custom', 'special', 'SKILL.md'), '---\nname: x\n---\n');
      fs.writeFileSync(path.join(install.installPath, '.claude-plugin', 'plugin.json'), JSON.stringify({ name: 'vendor', skills: './custom/' }));
      fs.writeFileSync(path.join(home, 'plugins', 'installed_plugins.json'), JSON.stringify({ version: 1, plugins: { 'vendor@market': install } }));
      const starts = setup([slash('vendor:special'), slash('vendor:elsewhere')]).read().skillStarts;
      assert.deepStrictEqual(starts.map((s) => s.skill), ['vendor:special']);
    });

    it('a plugin.json skills path that leaves the install folder is ignored', () => {
      installPlugin({ skills: [] });
      const home = process.env.CLAUDE_CONFIG_DIR;
      const [install] = JSON.parse(fs.readFileSync(path.join(home, 'plugins', 'installed_plugins.json'), 'utf8')).plugins['vendor@market'];
      fs.mkdirSync(path.join(home, 'outside', 'sneaky'), { recursive: true });
      fs.writeFileSync(path.join(home, 'outside', 'sneaky', 'SKILL.md'), 'x');
      fs.mkdirSync(path.join(install.installPath, '.claude-plugin'), { recursive: true });
      fs.writeFileSync(path.join(install.installPath, '.claude-plugin', 'plugin.json'), JSON.stringify({ skills: '../../../../../outside' }));
      assert.deepStrictEqual(setup([slash('vendor:sneaky')]).read().skillStarts, []);
    });

    it('when the registry cannot be read (missing or corrupt), a:b is not a skill: plugin commands stay out', () => {
      process.env.CLAUDE_CONFIG_DIR = path.join(os.tmpdir(), 'adf-no-such-claude-home');
      assert.deepStrictEqual(setup([slash('vendor:thing')]).read().skillStarts, []);
      installPlugin({ skills: ['thing'] });
      fs.writeFileSync(path.join(process.env.CLAUDE_CONFIG_DIR, 'plugins', 'installed_plugins.json'), '{ not json');
      assert.deepStrictEqual(setup([slash('vendor:thing')]).read().skillStarts, []);
    });

    /** Point the registry at `installPath` (which gets a skills/thing/SKILL.md) for the plugin `vendor`. */
    function registerAt(installPath) {
      fs.mkdirSync(path.join(installPath, 'skills', 'thing'), { recursive: true });
      fs.writeFileSync(path.join(installPath, 'skills', 'thing', 'SKILL.md'), 'x');
      fs.writeFileSync(path.join(process.env.CLAUDE_CONFIG_DIR, 'plugins', 'installed_plugins.json'),
        JSON.stringify({ version: 2, plugins: { 'vendor@market': [{ installPath }] } }));
    }

    it('an installPath that reaches outside the plugins folder through `..` is ignored', () => {
      installPlugin({ skills: [] });
      const home = process.env.CLAUDE_CONFIG_DIR;
      registerAt(path.join(home, 'plugins', '..', 'outside', 'vendor'));
      assert.deepStrictEqual(setup([slash('vendor:thing')]).read().skillStarts, []);
    });

    it('an installPath in a sibling folder that only shares the plugins prefix is ignored', () => {
      installPlugin({ skills: [] });
      registerAt(path.join(process.env.CLAUDE_CONFIG_DIR, 'plugins-evil', 'vendor'));
      assert.deepStrictEqual(setup([slash('vendor:thing')]).read().skillStarts, []);
    });

    it('an installPath inside the plugins folder that is written with `..` segments still counts', () => {
      installPlugin({ skills: [] });
      registerAt(path.join(process.env.CLAUDE_CONFIG_DIR, 'plugins', 'cache', 'x', '..', 'vendor'));
      assert.deepStrictEqual(setup([slash('vendor:thing')]).read().skillStarts.map((s) => s.skill), ['vendor:thing']);
    });
  });

  it('a Skill tool call with no active skill is a model start keyed by the tool_use id', () => {
    const t = setup([prompt(), skillCall('adf-plan', 'toolu_A')]);
    assert.deepStrictEqual(t.read().skillStarts, [{ id: 'toolu_A', skill: 'adf-plan', trigger: 'model', thread: 'main' }]);
  });

  it('a Skill call while another skill is active is a skill start with that parent', () => {
    const t = setup([slash('adf-cook'), skillCall('adf-plan', 'toolu_A'), result('toolu_A'), skillCall('adf-docs', 'toolu_B')]);
    const starts = t.read().skillStarts;
    assert.deepStrictEqual(starts.map((s) => [s.skill, s.trigger, s.parent_skill]), [
      ['adf-cook', 'slash', undefined], ['adf-plan', 'skill', 'adf-cook'], ['adf-docs', 'skill', 'adf-plan'],
    ]);
  });

  it('a genuine user prompt ends the active skill; tool results, task notifications and meta lines do not', () => {
    const meta = { ...prompt('Base directory for this skill'), isMeta: true, origin: undefined };
    const t = setup([slash('adf-cook'), result('toolu_X'), notification(), meta, skillCall('adf-plan', 'toolu_A'), prompt(), skillCall('adf-docs', 'toolu_B')]);
    assert.deepStrictEqual(t.read().skillStarts.map((s) => [s.skill, s.trigger]), [['adf-cook', 'slash'], ['adf-plan', 'skill'], ['adf-docs', 'model']]);
  });

  it('a compaction summary line does not end the active skill', () => {
    const summary = { type: 'user', uuid: uuid(), sessionId: SID, isVisibleInTranscriptOnly: true, isCompactSummary: true, message: { role: 'user', content: 'This session is being continued from a previous conversation.' } };
    const t = setup([slash('adf-cook'), summary, skillCall('adf-plan', 'toolu_A')]);
    assert.deepStrictEqual(t.read().skillStarts.map((s) => [s.skill, s.trigger, s.parent_skill]), [['adf-cook', 'slash', undefined], ['adf-plan', 'skill', 'adf-cook']]);
  });

  it('a typed custom command or MCP prompt ends the active skill; a built-in command does not', () => {
    const custom = setup([slash('adf-cook'), slash('my-review'), skillCall('adf-plan', 'toolu_A')], { commands: ['my-review'] });
    assert.strictEqual(custom.read().skillStarts[1].trigger, 'model');
    const mcp = setup([slash('adf-cook'), slash('mcp__srv__ask'), skillCall('adf-plan', 'toolu_A')]);
    assert.strictEqual(mcp.read().skillStarts[1].trigger, 'model');
    const builtin = setup([slash('adf-cook'), slash('compact'), skillCall('adf-plan', 'toolu_A')]);
    assert.strictEqual(builtin.read().skillStarts[1].trigger, 'skill');
  });

  it('a command tag quoted inside a prompt is not a typed command', () => {
    const quoted = prompt('look at this line: <command-name>/adf-cook</command-name>');
    const t = setup([skillCall('adf-docs', 'toolu_A'), quoted, skillCall('adf-plan', 'toolu_B')]);
    assert.deepStrictEqual(t.read().skillStarts.map((s) => [s.skill, s.trigger]), [['adf-docs', 'model'], ['adf-plan', 'model']]);
  });

  it('a Skill call inside a forked skill subagent gets that skill as parent', () => {
    const t = setup(
      [prompt(), skillCall('adf-plan', 'toolu_FORK')],
      { subagents: { a1: { meta: { agentType: 'general-purpose', toolUseId: 'toolu_FORK' }, entries: [skillCall('adf-docs', 'toolu_S1')] } } },
    );
    const sub = t.read().skillStarts.find((s) => s.thread === 'subagent');
    assert.strictEqual(sub.parent_skill, 'adf-plan');
  });

  it('the per-thread state keeps only the newest threads', () => {
    const saved = { threads: {}, spawns: {} };
    for (let i = 0; i < 100; i += 1) saved.threads[`sub-${i}`] = 'adf-plan';
    const t = setup([skillCall('adf-docs', 'toolu_A')]);
    const out = t.read(undefined, saved);
    const keys = Object.keys(out.skillState.threads);
    assert.ok(keys.length <= 64);
    assert.ok(keys.includes('sub-99') && !keys.includes('sub-0'));
  });

  it('a subagent start is thread subagent with agent_type from the meta file and the parent skill of the Agent call', () => {
    const t = setup(
      [slash('adf-cook'), toolUse('Agent', { subagent_type: 'general-purpose', prompt: 'x' }, 'toolu_AGENT')],
      { subagents: { a1: { meta: { agentType: 'fullstack-developer', toolUseId: 'toolu_AGENT' }, entries: [prompt('delegated work'), skillCall('adf-plan', 'toolu_S1'), skillCall('adf-docs', 'toolu_S2')] } } },
    );
    const starts = t.read().skillStarts.filter((s) => s.thread === 'subagent');
    assert.deepStrictEqual(starts, [
      { id: 'toolu_S1', skill: 'adf-plan', trigger: 'model', thread: 'subagent', parent_skill: 'adf-cook', agent_type: 'fullstack-developer', agent_tool_use_id: 'toolu_AGENT', agent_parent_skill: 'adf-cook' },
      { id: 'toolu_S2', skill: 'adf-docs', trigger: 'skill', thread: 'subagent', parent_skill: 'adf-plan', agent_type: 'fullstack-developer', agent_tool_use_id: 'toolu_AGENT', agent_parent_skill: 'adf-cook' },
    ]);
  });

  it('a subagent without a meta file still reports its start, without agent_type', () => {
    const t = setup([prompt()], { subagents: { a1: { entries: [skillCall('adf-plan', 'toolu_S1')] } } });
    assert.deepStrictEqual(t.read().skillStarts, [{ id: 'toolu_S1', skill: 'adf-plan', trigger: 'model', thread: 'subagent' }]);
  });

  it('a read that resumes mid-file keeps the active skill as parent', () => {
    const t = setup([slash('adf-cook')]);
    const first = t.read();
    assert.strictEqual(first.skillStarts.length, 1);
    fs.appendFileSync(t.transcript, lines([skillCall('adf-plan', 'toolu_A')]));
    const second = t.read(first.offsets, first.skillState);
    assert.deepStrictEqual(second.skillStarts.map((s) => [s.skill, s.trigger, s.parent_skill]), [['adf-plan', 'skill', 'adf-cook']]);
    const lost = readTranscriptDelta(t.transcript, first.offsets, { projectDir: t.root });
    assert.strictEqual(lost.skillStarts[0].trigger, 'model', 'without the saved state the parent is unknown');
  });

  it('saved state survives a JSON round trip (it is stored in the session state file)', () => {
    const t = setup([slash('adf-cook')]);
    const first = t.read();
    fs.appendFileSync(t.transcript, lines([skillCall('adf-plan', 'toolu_A')]));
    const second = t.read(first.offsets, JSON.parse(JSON.stringify(first.skillState)));
    assert.strictEqual(second.skillStarts[0].parent_skill, 'adf-cook');
  });

  it('lines copied by a fork are skipped', () => {
    const copied = { ...slash('adf-cook'), sessionId: SID, requestSessionId: '22222222-2222-4222-8222-222222222222' };
    const copiedCall = { ...skillCall('adf-plan', 'toolu_A'), requestSessionId: '22222222-2222-4222-8222-222222222222' };
    const t = setup([copied, copiedCall, prompt(), skillCall('adf-docs', 'toolu_B')]);
    assert.deepStrictEqual(t.read().skillStarts.map((s) => s.skill), ['adf-docs']);
  });

  it('the same tool_use id repeated gives one start', () => {
    const t = setup([skillCall('adf-plan', 'toolu_A'), skillCall('adf-plan', 'toolu_A')]);
    assert.strictEqual(t.read().skillStarts.length, 1);
  });
});

'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { setup } = require('../lib/__tests__/fixtures/telemetry-transcripts/hook-harness.cjs');

const SID = '33333333-3333-4333-8333-333333333333';

/** Each guard with one input it blocks and one it allows (ADF_MODE is part of the child env for ask-gate). */
const GUARDS = [
  {
    name: 'privacy-block', script: 'privacy-block.cjs', decision: 'ask', rule: 'sensitive-file',
    block: (t) => ({ tool_name: 'Read', tool_input: { file_path: path.join(t.project, '.env') } }),
    allow: (t) => ({ tool_name: 'Read', tool_input: { file_path: path.join(t.project, 'README.md') } }),
  },
  {
    name: 'ask-gate', script: 'ask-gate.cjs', decision: 'deny', rule: 'auto-mode', env: { ADF_MODE: 'auto' },
    block: () => ({ tool_name: 'AskUserQuestion', tool_input: { questions: [] } }),
    allow: () => ({ tool_name: 'Read', tool_input: { file_path: 'x' } }),
  },
  {
    name: 'commit-guard', script: 'commit-guard.cjs', decision: 'ask', rule: 'secret',
    prepare: (t) => {
      fs.writeFileSync(path.join(t.project, '.env'), 'FAKE=1\n');
      t.git('add', '-f', '.env');
    },
    block: () => ({ tool_name: 'Bash', tool_input: { command: 'git commit -m "feat: add thing"' } }),
    allow: () => ({ tool_name: 'Bash', tool_input: { command: 'git status' } }),
  },
  {
    name: 'git-flow-guard', script: 'git-flow-guard.cjs', args: ['git'], decision: 'deny', rule: 'force-push',
    block: () => ({ tool_name: 'Bash', tool_input: { command: 'git push --force origin main' } }),
    allow: () => ({ tool_name: 'Bash', tool_input: { command: 'git status' } }),
  },
  {
    name: 'scout-block', script: 'scout-block.cjs', decision: 'block', rule: 'scout-dir',
    block: () => ({ tool_name: 'Bash', tool_input: { command: 'ls node_modules' } }),
    allow: () => ({ tool_name: 'Bash', tool_input: { command: 'ls src' } }),
  },
];

const guardEvents = (t) => t.events().filter((e) => e['event.name'] === 'guard.decision');

describe('guard decisions are recorded as guard.decision events', () => {
  for (const g of GUARDS) {
    describe(g.name, () => {
      const common = (t, hit, extra = {}) => ({ session_id: SID, tool_use_id: 'toolu_01GUARDFIXTURE0000000000', hook_event_name: 'PreToolUse', ...hit, ...extra });
      const run = (t, hit) => {
        const payload = JSON.stringify({ cwd: t.project, ...common(t, hit) });
        const { spawnSync } = require('node:child_process');
        return spawnSync(process.execPath, [path.join(__dirname, '..', g.script), ...(g.args || [])], {
          input: payload, encoding: 'utf8', cwd: t.project, env: { ...t.env, ...(g.env || {}) }, timeout: 20000,
        });
      };

      it('records exactly one event per block, none per allow, and starts no process for telemetry', () => {
        const t = setup();
        if (g.prepare) g.prepare(t);
        const allowed = run(t, g.allow(t));
        assert.ok([0].includes(allowed.status), allowed.stderr);
        assert.deepStrictEqual(guardEvents(t), [], 'an allow records nothing');

        const blocked = run(t, g.block(t));
        assert.ok([0, 2].includes(blocked.status), blocked.stderr);
        const events = guardEvents(t);
        assert.strictEqual(events.length, 1, `${blocked.stdout}${blocked.stderr}`);
        assert.deepStrictEqual(
          { hook: events[0].attrs.hook, decision: events[0].attrs.decision, rule: events[0].attrs.rule, tool_use_id: events[0].attrs.tool_use_id },
          { hook: g.name, decision: g.decision, rule: g.rule, tool_use_id: 'toolu_01GUARDFIXTURE0000000000' },
        );
        assert.strictEqual(events[0].attrs.state_missing, true, 'no session state: the guard never creates it');
        assert.strictEqual(t.state(SID), null);
        assert.deepStrictEqual(t.spawns().filter((s) => s.telemetry), [], 'telemetry started no child process on the guard path');
      });

      it('the decision itself does not change when telemetry is on', () => {
        const on = setup();
        const off = setup({ config: { telemetry: { enabled: false } } });
        for (const t of [on, off]) if (g.prepare) g.prepare(t);
        const a = run(on, g.block(on));
        const b = run(off, g.block(off));
        assert.strictEqual(a.status, b.status);
        const strip = (s) => s.split(on.project).join('<p>').split(off.project).join('<p>');
        assert.strictEqual(strip(a.stdout), strip(b.stdout));
        assert.deepStrictEqual(guardEvents(off), []);
      });
    });
  }

  it('a secret finding names the call even when a bulk add asks at the same level', () => {
    const t = setup();
    const { spawnSync } = require('node:child_process');
    fs.writeFileSync(path.join(t.project, '.env'), 'FAKE=1\n');
    t.git('add', '-f', '.env');
    const payload = { cwd: t.project, session_id: SID, tool_use_id: 'toolu_01GUARDFIXTURE0000000000', hook_event_name: 'PreToolUse', tool_name: 'Bash', tool_input: { command: 'git add -A && git commit -m "feat: add thing"' } };
    spawnSync(process.execPath, [path.join(__dirname, '..', 'commit-guard.cjs')], { input: JSON.stringify(payload), encoding: 'utf8', cwd: t.project, env: t.env, timeout: 20000 });
    assert.deepStrictEqual(guardEvents(t).map((e) => e.attrs.rule), ['secret']);
  });

  it('commit-guard reports a bulk add under the same rule code git-flow-guard uses', () => {
    const t = setup();
    const { spawnSync } = require('node:child_process');
    const payload = { cwd: t.project, session_id: SID, tool_use_id: 'toolu_01GUARDFIXTURE0000000000', hook_event_name: 'PreToolUse', tool_name: 'Bash', tool_input: { command: 'git add -A && git commit -m "feat: add thing"' } };
    spawnSync(process.execPath, [path.join(__dirname, '..', 'commit-guard.cjs')], { input: JSON.stringify(payload), encoding: 'utf8', cwd: t.project, env: t.env, timeout: 20000 });
    assert.deepStrictEqual(guardEvents(t).map((e) => [e.attrs.hook, e.attrs.rule]), [['commit-guard', 'bulk-add']]);
  });

  it('with the session state present the event says so and carries the project id', () => {
    const t = setup();
    t.run('telemetry-emit.cjs', { session_id: SID, hook_event_name: 'SessionStart', source: 'startup' });
    const g = GUARDS[0];
    const { spawnSync } = require('node:child_process');
    spawnSync(process.execPath, [path.join(__dirname, '..', g.script)], {
      input: JSON.stringify({ cwd: t.project, session_id: SID, hook_event_name: 'PreToolUse', ...g.block(t) }), encoding: 'utf8', env: t.env,
    });
    const [event] = guardEvents(t);
    assert.strictEqual(event.attrs.state_missing, false);
    assert.strictEqual(event['project.id'], 'https://github.com/example-org/example-repo');
    assert.strictEqual(event.actor.email, 'test@example.com');
  });

  it('a project that switched telemetry off records nothing, the guard still blocks', () => {
    const t = setup({ config: { hooks: { 'telemetry-emit': false }, telemetry: { enabled: true } } });
    const g = GUARDS[4];
    const { spawnSync } = require('node:child_process');
    const r = spawnSync(process.execPath, [path.join(__dirname, '..', g.script)], {
      input: JSON.stringify({ cwd: t.project, session_id: SID, ...g.block(t) }), encoding: 'utf8', env: t.env,
    });
    assert.strictEqual(r.status, 2);
    assert.deepStrictEqual(guardEvents(t), []);
  });
});

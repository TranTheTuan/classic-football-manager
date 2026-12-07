'use strict';

// set-active-plan writes to the state of the session it runs in: a `claude -p` child that inherits
// the parent's ADF_SESSION_ID must not overwrite the parent's active plan.
const { describe, it, afterEach } = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');
const { getSessionTempPath } = require('../lib/adf-config-utils.cjs');

const SCRIPT = path.resolve(__dirname, '../../scripts/set-active-plan.cjs');
const ids = [];
const newId = (tag) => { const id = `set-plan-${tag}-${process.pid}-${Date.now()}-${Math.random().toString(36).slice(2)}`; ids.push(id); return id; };
const readState = (id) => (fs.existsSync(getSessionTempPath(id)) ? JSON.parse(fs.readFileSync(getSessionTempPath(id), 'utf8')) : null);
const run = (env, plan) => execFileSync(process.execPath, [SCRIPT, plan], {
  env: { PATH: process.env.PATH, TMPDIR: os.tmpdir(), ...env }, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'],
});

describe('set-active-plan session id', () => {
  afterEach(() => { for (const id of ids.splice(0)) fs.rmSync(getSessionTempPath(id), { force: true }); });

  it("writes to Claude Code's own session, not an inherited ADF_SESSION_ID", () => {
    const parent = newId('parent');
    const child = newId('child');
    fs.writeFileSync(getSessionTempPath(parent), JSON.stringify({ activePlan: '/parent/plan' }));
    run({ ADF_SESSION_ID: parent, CLAUDE_CODE_SESSION_ID: child }, '/child/plan');
    assert.strictEqual(readState(parent).activePlan, '/parent/plan');
    assert.strictEqual(readState(child).activePlan, '/child/plan');
  });

  it('falls back to ADF_SESSION_ID when Claude Code sets no session id', () => {
    const only = newId('only');
    run({ ADF_SESSION_ID: only }, '/only/plan');
    assert.strictEqual(readState(only).activePlan, '/only/plan');
  });
});

'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { renderLines, planRefresh } = require('../git-settings-doc-refresh.cjs');
const block = require('../git-settings-doc-block.cjs');
const { memberGitWorkspace } = require('../../__tests__/fixtures/member-git-fixtures.cjs');

const { MARKERS } = block;
const FILE = (inner) => `# Git workflow\n\nintro\n\n${inner}\n\n## Branch model\n`;
const EMPTY = FILE(`${MARKERS.begin}\n${MARKERS.end}`);
const withBlock = (raw, opts) => block.withSettingsBlock(EMPTY, block.deriveLines(raw, opts));
const tmpProject = (t) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-refresh-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  return dir;
};

describe('git-settings-doc-refresh: planRefresh', () => {
  it('fills empty markers', (t) => {
    const plan = planRefresh(EMPTY, tmpProject(t), { flow: 'trunk' });
    assert.equal(plan.action, 'filled');
    assert.equal(block.blockState(plan.text, block.deriveLines({ flow: 'trunk' })), 'current');
  });

  it('is current when nothing changed', (t) => {
    assert.equal(planRefresh(withBlock({}), tmpProject(t), {}).action, 'current');
  });

  it('updates a stale block and keeps every byte outside the markers', (t) => {
    const before = withBlock({});
    const plan = planRefresh(before, tmpProject(t), { flow: 'trunk' });
    assert.equal(plan.action, 'updated');
    const outside = (s) => [s.slice(0, s.indexOf(MARKERS.begin)), s.slice(s.indexOf(MARKERS.end))];
    assert.deepEqual(outside(plan.text), outside(before));
    assert.match(plan.text, /- Flow: `trunk`/);
  });

  it('leaves an edited block alone', (t) => {
    const edited = withBlock({}).replace('- Main branch: `main`', '- Main branch: `main` (ours)');
    assert.equal(planRefresh(edited, tmpProject(t), { flow: 'trunk' }).action, 'edited');
  });

  it('reports broken markers', (t) => {
    assert.equal(planRefresh(FILE(MARKERS.begin), tmpProject(t), {}).action, 'malformed');
    assert.equal(planRefresh(FILE(`${MARKERS.end}\n${MARKERS.begin}`), tmpProject(t), {}).action, 'malformed');
  });

  it('reports a value that cannot be written without echoing it', (t) => {
    const plan = planRefresh(withBlock({}), tmpProject(t), { directPush: { paths: ['docs/`x`'] } });
    assert.equal(plan.action, 'error');
    assert.match(plan.reason, /git\.directPush\.paths/);
    assert.equal(plan.reason.includes('docs/`x`'), false);
  });
});

describe('git-settings-doc-refresh: workspace members', () => {
  it('lists the members of a workspace root', (t) => {
    const { lines, error } = renderLines(memberGitWorkspace(t).root, {});
    assert.equal(error, undefined);
    assert.ok(lines.includes('### Members'));
  });

  it('is an error when the manifest does not load, and no members section without one', (t) => {
    const dir = tmpProject(t);
    assert.equal(renderLines(dir, {}).lines.includes('### Members'), false);
    fs.writeFileSync(path.join(dir, 'adf-workspace.json'), '{ broken');
    assert.match(renderLines(dir, {}).error, /adf-workspace\.json does not load/);
    assert.equal(planRefresh(withBlock({}), dir, {}).action, 'error');
  });
});

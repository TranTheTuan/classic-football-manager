'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { deployDocsNudge, parseStrictDate } = require('../deploy-docs-nudge.cjs');

const NOW = Date.parse('2026-11-25T12:00:00Z');
const day = (n) => new Date(NOW - n * 86400000).toISOString().slice(0, 10);
const env = (date, extra = '') => `---\ndescription: d\nenvironment: x\nlast_verified: ${date}\n---\n# Env\n${extra}`;

function project(t, files) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-deploy-nudge-'));
  t.after(() => fs.rmSync(root, { recursive: true, force: true }));
  for (const [rel, content] of Object.entries(files)) {
    fs.mkdirSync(path.join(root, path.dirname(rel)), { recursive: true });
    fs.writeFileSync(path.join(root, rel), content);
  }
  return root;
}
const run = (root, opts = {}) => deployDocsNudge({ baseDir: root, docsDir: path.join(root, opts.docs || 'docs'), now: NOW, ...opts, docs: undefined });
const DEPLOY = { 'wrangler.toml': 'name = "x"\n' };

describe('deployDocsNudge deploy line', () => {
  it('is silent without deploy signals', (t) => {
    assert.deepEqual(run(project(t, { 'README.md': 'x' })), []);
  });

  it('names a signal file, the fix and the opt-out when the index is missing', (t) => {
    const lines = run(project(t, DEPLOY));
    assert.equal(lines.length, 1);
    assert.match(lines[0], /\(wrangler\.toml\)/);
    assert.match(lines[0], /docs\/conventions\/deployment\.md is missing or unfilled/);
    assert.match(lines[0], /\/adf-docs update/);
    assert.match(lines[0], /docs\.deployNotice: false/);
  });

  it('fires for an index that still has FILL: markers', (t) => {
    assert.equal(run(project(t, { ...DEPLOY, 'docs/conventions/deployment.md': '# D\nFILL: pipeline\n' })).length, 1);
  });

  it('stays quiet for the shipped index once its placeholders are filled and its prose kept', (t) => {
    const template = fs.readFileSync(path.join(__dirname, '..', '..', '..', 'templates', 'docs', 'conventions', 'deployment.md'), 'utf8');
    const filled = template.replace(/(?<!`)FILL:[^|\n]*/g, 'answered'); // placeholders only, not a quoted mention
    assert.match(filled, /Read this file, then only the target environment's file\./);
    assert.deepEqual(run(project(t, { ...DEPLOY, 'docs/conventions/deployment.md': filled })), []);
    assert.equal(run(project(t, { ...DEPLOY, 'docs/conventions/deployment.md': template })).length, 1);
  });

  it('stays quiet for a filled index larger than the head it reads', (t) => {
    const big = `# D\n${'text '.repeat(2400)}\n`;
    assert.ok(big.length > 11000);
    assert.deepEqual(run(project(t, { ...DEPLOY, 'docs/conventions/deployment.md': big })), []);
  });

  it('reads the docs folder it is given', (t) => {
    const root = project(t, { ...DEPLOY, 'documentation/conventions/deployment.md': '# D\n' });
    assert.deepEqual(run(root, { docs: 'documentation' }), []);
    assert.match(run(root, { docs: 'docs' })[0], /docs\/conventions/);
  });
});

describe('deployDocsNudge stale line', () => {
  const idx = { 'docs/conventions/deployment.md': '# D\n' };

  it('lists a filled file older than the threshold with its date', (t) => {
    const lines = run(project(t, { ...idx, 'docs/conventions/deployment/production.md': env(day(91)) }));
    assert.equal(lines.length, 1);
    assert.match(lines[0], new RegExp(`production\\.md \\(${day(91)}\\)`));
  });

  it('does not read a symlinked deployment folder', (t) => {
    const root = project(t, { ...idx });
    const outside = project(t, { 'production.md': env(day(200)) });
    fs.symlinkSync(outside, path.join(root, 'docs', 'conventions', 'deployment'));
    assert.deepEqual(run(root), []);
  });

  it('skips a file inside the threshold', (t) => {
    assert.deepEqual(run(project(t, { ...idx, 'docs/conventions/deployment/production.md': env(day(89)) })), []);
  });

  it('does not count unfilled files, never or malformed dates', (t) => {
    const root = project(t, {
      ...idx,
      'docs/conventions/deployment/a.md': env(day(400), 'FILL: x\n'),
      'docs/conventions/deployment/b.md': env('never'),
      'docs/conventions/deployment/c.md': env('25/11/2020'),
      'docs/conventions/deployment/d.md': env('2020-13-45'),
      'docs/conventions/deployment/e.md': '# no front matter\n',
    });
    assert.deepEqual(run(root), []);
  });

  it('is off with staleDays 0, falls back to 90 for a bad value, honours a custom one', (t) => {
    const root = project(t, { ...idx, 'docs/conventions/deployment/production.md': env(day(100)) });
    assert.deepEqual(run(root, { staleDays: 0 }), []);
    assert.equal(run(root, { staleDays: 'x' }).length, 1);
    assert.equal(run(root, { staleDays: -5 }).length, 1);
    assert.equal(run(root, { staleDays: 1.5 }).length, 1);
    assert.deepEqual(run(root, { staleDays: 200 }), []);
  });

  it('shows at most three files', (t) => {
    const files = { ...idx };
    for (const n of ['a', 'b', 'c', 'd', 'e']) files[`docs/conventions/deployment/${n}.md`] = env(day(200));
    const line = run(project(t, files))[0];
    assert.equal((line.match(/\.md \(/g) || []).length, 3);
  });

  it('prints only names that pass the environment name pattern', (t) => {
    const root = project(t, {
      ...idx,
      'docs/conventions/deployment/bad`name.md': env(day(200)),
      'docs/conventions/deployment/Upper.md': env(day(200)),
      'docs/conventions/deployment/ok.md': env(day(200)),
    });
    const line = run(root)[0];
    assert.match(line, /ok\.md/);
    assert.ok(!line.includes('`') && !line.includes('Upper'), line);
  });

  it('skips symlinks and FIFOs in the environment folder', (t) => {
    const root = project(t, { ...idx, 'outside.md': env(day(300)), 'docs/conventions/deployment/real.md': env(day(10)) });
    const dir = path.join(root, 'docs/conventions/deployment');
    fs.symlinkSync(path.join(root, 'outside.md'), path.join(dir, 'link.md'));
    const fifo = spawnSync('mkfifo', [path.join(dir, 'pipe.md')]);
    assert.deepEqual(run(root), []);
    assert.equal(fifo.status, 0);
  });

  it('reads at most twenty environment files', (t) => {
    const files = { ...idx };
    for (let i = 0; i < 25; i++) files[`docs/conventions/deployment/e${String(i).padStart(2, '0')}.md`] = env(day(200));
    const root = project(t, files);
    const real = fs.openSync;
    let opened = 0;
    fs.openSync = (...a) => { if (String(a[0]).includes('deployment/e')) opened++; return real(...a); };
    try { run(root); } finally { fs.openSync = real; }
    assert.equal(opened, 20);
  });
});

describe('deployDocsNudge opt-out', () => {
  it('hides both lines with notice: false and treats other values as on', (t) => {
    const root = project(t, { ...DEPLOY, 'docs/conventions/deployment/p.md': env(day(200)) });
    assert.equal(run(root).length, 2);
    assert.deepEqual(run(root, { notice: false }), []);
    assert.equal(run(root, { notice: 'no' }).length, 2);
  });
});

describe('parseStrictDate', () => {
  it('accepts real dates only', () => {
    assert.equal(typeof parseStrictDate('2026-02-28'), 'number');
    for (const bad of ['2026-02-30', '2026-2-3', 'never', '', undefined, '2026-11-25T00:00']) assert.equal(parseStrictDate(bad), null);
  });
});

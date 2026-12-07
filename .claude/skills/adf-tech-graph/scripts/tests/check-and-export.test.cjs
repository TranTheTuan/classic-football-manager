'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { parseArgs } = require('../check-and-export.cjs');

const SCRIPT = path.join(__dirname, '..', 'check-and-export.cjs');
const hasRsvg = !spawnSync('rsvg-convert', ['--version']).error;

test('parses --flag value and --flag=value forms', () => {
  const a = parseArgs(['d.svg', '--width=640', '--png', 'out.png', '--strict']);
  assert.equal(a.width, '640');
  assert.equal(a.png, 'out.png');
  assert.deepEqual(a.files, ['d.svg']);
  assert.ok(a.flags.has('--strict'));
});

test('refuses a flag that is missing its value', () => {
  assert.throws(() => parseArgs(['d.svg', '--png', '--strict']), /--png needs a value/);
});

function run(svgText, extra = []) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'tg-test-'));
  try {
    const file = path.join(dir, 'd.svg');
    fs.writeFileSync(file, svgText);
    const r = spawnSync(process.execPath, [SCRIPT, file, ...extra], { encoding: 'utf8' });
    return { code: r.status, out: r.stdout + r.stderr, png: fs.existsSync(path.join(dir, 'd.png')) };
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

test('exits 0 and writes the PNG for a clean diagram', { skip: !hasRsvg && 'rsvg-convert not installed' }, () => {
  const r = run('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 100"><rect x="20" y="20" width="160" height="60" fill="#eee"/><text x="100" y="56" text-anchor="middle" font-size="14">API</text></svg>');
  assert.equal(r.code, 0, r.out);
  assert.ok(r.png);
});

test('exits 1 on layout errors', { skip: !hasRsvg && 'rsvg-convert not installed' }, () => {
  const r = run('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 100"><text x="150" y="50" font-size="14">far too long a label</text></svg>', ['--no-png']);
  assert.equal(r.code, 1, r.out);
  assert.match(r.out, /text-outside-canvas/);
});

test('exits 2 when the SVG does not render', { skip: !hasRsvg && 'rsvg-convert not installed' }, () => {
  const r = run('<svg xmlns="http://www.w3.org/2000/svg"><text>a & b</text></svg>');
  assert.equal(r.code, 2, r.out);
});

test('refuses unknown options and extra files', () => {
  assert.throws(() => parseArgs(['d.svg', '--widht', '640']), /unknown option --widht/);
  assert.throws(() => parseArgs(['a.svg', 'b.svg']), /one SVG at a time/);
});

test('refuses a PNG path that is the SVG in another case', { skip: !hasRsvg && 'rsvg-convert not installed' }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'tg-test-'));
  try {
    const file = path.join(dir, 'd.svg');
    fs.writeFileSync(file, '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"/>');
    const r = spawnSync(process.execPath, [SCRIPT, file, '--png', path.join(dir, 'd.SVG')], { encoding: 'utf8' });
    assert.equal(r.status, 2);
    assert.match(fs.readFileSync(file, 'utf8'), /<svg/);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test('a diagram without a viewBox still renders and is linted', { skip: !hasRsvg && 'rsvg-convert not installed' }, () => {
  const r = run('<svg xmlns="http://www.w3.org/2000/svg" width="200" height="100"><rect x="20" y="20" width="160" height="60" fill="#eee"/></svg>', ['--no-png']);
  assert.equal(r.code, 0, r.out);
});

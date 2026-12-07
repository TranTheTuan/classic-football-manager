'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { lint, pathSegments } = require('../lint-svg-geometry.cjs');

const svg = (body, vb = '0 0 400 300') => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${vb}">${body}</svg>`;
const kinds = (s) => lint(s).issues.filter((i) => i.level === 'error').map((i) => i.kind);

const CLEAN = svg(`
  <defs><marker id="a" markerWidth="10" markerHeight="7"><path d="M0,0 L10,3.5 L0,7 Z"/></marker></defs>
  <rect x="20" y="40" width="120" height="50" fill="#fff"/>
  <text x="80" y="70" text-anchor="middle" font-size="14">Client</text>
  <rect x="240" y="40" width="120" height="50" fill="#fff"/>
  <text x="300" y="70" text-anchor="middle" font-size="14">API</text>
  <path d="M 140,65 L 240,65" fill="none" stroke="#000" marker-end="url(#a)"/>
  <text x="190" y="57" text-anchor="middle" font-size="11">HTTPS</text>`);

test('a clean two-box diagram has no errors or warnings', () => {
  assert.deepEqual(lint(CLEAN).issues, []);
});

test('flags text wider than its box', () => {
  const s = svg('<rect x="170" y="40" width="60" height="40"/><text x="200" y="65" text-anchor="middle" font-size="14">Authentication Service</text>');
  assert.deepEqual(kinds(s), ['text-overflows-box']);
});

test('flags text past the canvas edge', () => {
  assert.deepEqual(kinds(svg('<text x="380" y="100" font-size="14">context window</text>')), ['text-outside-canvas']);
});

test('flags overlapping labels', () => {
  assert.deepEqual(kinds(svg('<text x="100" y="100" font-size="14">retrieve()</text><text x="110" y="102" font-size="14">retrieve()</text>')), ['text-overlap']);
});

test('flags a connector that cuts through an unrelated node', () => {
  const s = svg(`<rect x="20" y="100" width="60" height="40"/><rect x="160" y="100" width="60" height="40"/><rect x="300" y="100" width="60" height="40"/>
    <path d="M 80,120 L 300,120" fill="none" stroke="#000" marker-end="url(#a)"/>`);
  assert.deepEqual(kinds(s), ['edge-through-node']);
});

test('ignores the boxes a connector starts and ends at, and label badges on it', () => {
  const s = svg(`<rect x="20" y="100" width="60" height="40"/><rect x="300" y="100" width="60" height="40"/>
    <rect x="160" y="110" width="50" height="20" fill="#fff"/>
    <path d="M 80,120 L 300,120" fill="none" stroke="#000" marker-end="url(#a)"/>`);
  assert.deepEqual(kinds(s), []);
});

test('section containers are not treated as nodes', () => {
  const s = svg(`<rect x="10" y="10" width="380" height="200" fill="none" stroke-dasharray="4,2"/>
    <rect x="30" y="60" width="80" height="40"/><rect x="280" y="60" width="80" height="40"/>
    <path d="M 110,80 L 280,80" fill="none" stroke="#000" marker-end="url(#a)"/>`);
  assert.deepEqual(kinds(s), []);
});

test('applies group translate offsets', () => {
  const s = svg('<g transform="translate(300,0)"><text x="60" y="100" font-size="14">shifted label</text></g>');
  assert.deepEqual(kinds(s), ['text-outside-canvas']);
});

test('reads font sizes from class rules', () => {
  const s = svg('<style>.big{font-size:40px}</style><rect x="20" y="40" width="120" height="60"/><text class="big" x="80" y="80" text-anchor="middle">Gateway</text>');
  assert.deepEqual(kinds(s), ['text-overflows-box']);
});

test('ignores markers and other defs content', () => {
  const s = svg('<defs><marker id="m"><text x="999" y="999">x</text></marker></defs>');
  assert.deepEqual(lint(s).issues, []);
});

test('parses relative and H/V path commands', () => {
  assert.deepEqual(pathSegments('M10,10 h20 v30 L5,5'), [[10, 10, 30, 10], [30, 10, 30, 40], [30, 40, 5, 5]]);
});

test('rejects a file with no svg root', () => {
  assert.throws(() => lint('<html></html>'), /no <svg> root/);
});

test('does not hang on numbers after Z in path data', () => {
  assert.equal(pathSegments('M10 10 L100 100 Z 5 5 L20 20').length, 3);
});

test('treats tspans with dy as separate lines', () => {
  const s = svg(`<rect x="100" y="40" width="90" height="60"/>
    <text x="145" y="64" text-anchor="middle" font-size="14"><tspan x="145">Booking</tspan><tspan x="145" dy="1.2em">Service</tspan></text>`);
  assert.deepEqual(lint(s).issues, []);
});

test('inherits font-size and text-anchor from a parent group', () => {
  const s = svg(`<rect x="100" y="40" width="100" height="60"/>
    <g font-size="13" text-anchor="middle"><text x="150" y="74">Gateway</text></g>`);
  assert.deepEqual(lint(s).issues, []);
});

test('applies element selectors from the stylesheet', () => {
  const s = svg(`<style>text { font-size: 13px; text-anchor: middle; }</style>
    <rect x="100" y="40" width="100" height="60"/><text x="150" y="74">Gateway</text>`);
  assert.deepEqual(lint(s).issues, []);
});

test('ignores an svg tag inside a comment before the root', () => {
  const s = `<!-- generated from <svg> template -->${svg('<text x="20" y="40" font-size="12">ok</text>')}`;
  assert.deepEqual(lint(s).issues, []);
});

test('uses wider glyphs for monospace fonts', () => {
  const box = '<rect x="100" y="40" width="124" height="40"/>';
  const label = (family) => `<text x="162" y="64" text-anchor="middle" font-size="14" font-family="${family}">order_service_v2</text>`;
  assert.deepEqual(kinds(svg(box + label('Inter, sans-serif'))), []);
  assert.deepEqual(kinds(svg(box + label('JetBrains Mono, monospace'))), ['text-overflows-box']);
});

test('skips content under scale or rotate transforms', () => {
  const s = svg('<g transform="rotate(-90 50 50)"><text x="300" y="100" font-size="14">a rotated axis label far out</text></g>');
  assert.deepEqual(lint(s).issues, []);
});

test('checks ER-style tables that have a header band', () => {
  const table = '<rect x="20" y="40" width="140" height="120"/><rect x="20" y="40" width="140" height="30"/>';
  const s = svg(`${table}<text x="30" y="100" font-size="14">appointment_identifier_long_name</text>
    <rect x="240" y="80" width="100" height="40"/><path d="M 0,140 L 240,100" fill="none" stroke="#000" marker-end="url(#a)"/>`);
  const k = kinds(s);
  assert.ok(k.includes('text-overflows-box'), k.join(','));
  assert.ok(k.includes('edge-through-node'), k.join(','));
});

test('still treats a dashed group holding nodes as a container', () => {
  const s = svg(`<rect x="10" y="10" width="380" height="200" fill="none"/>
    <rect x="30" y="60" width="120" height="50"/><rect x="250" y="60" width="120" height="50"/>
    <path d="M 150,85 L 250,85" fill="none" stroke="#000" marker-end="url(#a)"/>`);
  assert.deepEqual(kinds(s), []);
});

test('follows scale transforms instead of skipping them', () => {
  assert.deepEqual(kinds(svg('<g transform="scale(1)"><text x="380" y="100" font-size="14">context window</text></g>')), ['text-outside-canvas']);
  assert.deepEqual(kinds(svg('<g transform="scale(2)"><text x="150" y="50" font-size="14">wide label</text></g>')), ['text-outside-canvas']);
  assert.deepEqual(kinds(svg('<g transform="scale(0.5)"><text x="380" y="100" font-size="14">context window</text></g>')), []);
});

test('resolves em font sizes against the parent', () => {
  const s = svg(`<rect x="100" y="40" width="100" height="60"/>
    <g font-size="10"><text x="150" y="74" text-anchor="middle" font-size="4em">Gateway</text></g>`);
  assert.deepEqual(kinds(s), ['text-overflows-box']);
});

test('inherits arrow markers from a parent group', () => {
  const s = svg(`<rect x="20" y="40" width="80" height="40"/><text x="40" y="65" font-size="12">label one</text>
    <g marker-end="url(#a)"><path d="M 0,60 L 120,60" fill="none" stroke="#000"/></g>`);
  assert.ok(lint(s).issues.some((i) => i.kind === 'edge-crosses-text'));
});

test('ignores descendant CSS rules instead of applying them to every text', () => {
  const s = svg(`<style>.legend text { font-size: 60px }</style>
    <rect x="100" y="40" width="120" height="60"/><text x="160" y="74" text-anchor="middle" font-size="13">Gateway</text>`);
  assert.deepEqual(kinds(s), []);
});

test('skips the canvas check, not the whole lint, when there is no viewBox or size', () => {
  const s = '<svg xmlns="http://www.w3.org/2000/svg"><rect x="10" y="10" width="40" height="30"/><text x="12" y="30" font-size="14">a very long label here</text></svg>';
  assert.deepEqual(kinds(s), ['text-overflows-box']);
});

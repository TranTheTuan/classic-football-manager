#!/usr/bin/env node
'use strict';
// Check a diagram SVG and export it as PNG in one step:
//   1. rsvg-convert renders it (catches XML and SVG errors),
//   2. the geometry lint looks for layout defects,
//   3. the PNG is written next to the SVG (or to --png).
// Usage: node check-and-export.cjs <file.svg> [--width 1920] [--png out.png] [--no-png] [--strict]
// Exit 0 = rendered, no layout errors; 1 = defects found; 2 = cannot render or bad usage.

const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { lint } = require('./lint-svg-geometry.cjs');

const FLAGS = new Set(['--no-png', '--strict']);

function parseArgs(argv) {
  const out = { flags: new Set(), files: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    const eq = a.match(/^--(width|png)=(.*)$/);
    if (eq) out[eq[1]] = eq[2];
    else if (a === '--width' || a === '--png') {
      const v = argv[i + 1];
      if (!v || v.startsWith('--')) throw new Error(`${a} needs a value`);
      out[a.slice(2)] = v;
      i++;
    } else if (a.startsWith('--')) {
      if (!FLAGS.has(a)) throw new Error(`unknown option ${a}`);
      out.flags.add(a);
    } else out.files.push(a);
  }
  if (out.files.length > 1) throw new Error(`one SVG at a time, got ${out.files.length}: ${out.files.join(' ')}`);
  return out;
}

function main(argv) {
  let args;
  try {
    args = parseArgs(argv);
  } catch (err) {
    console.error(err.message);
    return 2;
  }
  const svgFile = args.files[0];
  if (!svgFile || !fs.existsSync(svgFile)) {
    console.error('usage: check-and-export.cjs <file.svg> [--width 1920] [--png out.png] [--no-png] [--strict]');
    return 2;
  }
  const width = String(parseInt(args.width || '1920', 10) || 1920);
  const pngFile = args.png || svgFile.replace(/\.svg$/i, '') + '.png';
  // Compare case-insensitively: on macOS and Windows d.SVG and d.svg are the same file.
  if (path.resolve(pngFile).toLowerCase() === path.resolve(svgFile).toLowerCase()) {
    console.error('the PNG path must differ from the SVG path');
    return 2;
  }
  const which = spawnSync('rsvg-convert', ['--version'], { encoding: 'utf8' });
  if (which.error) {
    console.error('rsvg-convert not found. Install librsvg (macOS: brew install librsvg; Debian/Ubuntu: apt install librsvg2-bin), or run .claude/skills/install.sh.');
    return 2;
  }

  // Render once, to a real temp file (newer rsvg-convert refuses `-o /dev/null`); that render is
  // both the syntax check and, unless --no-png, the exported PNG.
  let errors = 0;
  let warns = 0;
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'tech-graph-'));
  const rendered = path.join(tmp, 'render.png');
  try {
    const probe = spawnSync('rsvg-convert', ['-w', width, svgFile, '-o', rendered], { encoding: 'utf8' });
    if (probe.status !== 0) {
      console.error(`render failed: ${(probe.stderr || '').trim()}`);
      return 2;
    }
    console.log('render: ok');

    let result;
    try {
      result = lint(fs.readFileSync(svgFile, 'utf8'));
    } catch (err) {
      console.error(`layout lint could not read the SVG: ${err.message}`);
      return 2;
    }
    const { issues, counts } = result;
    for (const i of issues) console.log(`${i.level.padEnd(5)} ${i.kind} at ${i.at.join(',')}: ${i.msg}`);
    errors = issues.filter((i) => i.level === 'error').length;
    warns = issues.length - errors;
    console.log(`layout: ${errors} error(s), ${warns} warning(s) in ${counts.texts} texts, ${counts.nodes} boxes, ${counts.edges} connectors`);

    if (!args.flags.has('--no-png')) {
      fs.mkdirSync(path.dirname(path.resolve(pngFile)), { recursive: true });
      fs.copyFileSync(rendered, pngFile);
      console.log(`png: ${pngFile} (${width}px wide)`);
    }
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
  return errors || (args.flags.has('--strict') && warns) ? 1 : 0;
}

if (require.main === module) process.exitCode = main(process.argv.slice(2));
module.exports = { main, parseArgs };

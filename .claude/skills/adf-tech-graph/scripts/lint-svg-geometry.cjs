#!/usr/bin/env node
'use strict';
// Geometry lint for hand-written or generated diagram SVGs.
// Finds the layout defects a syntax check cannot see: text outside the canvas,
// text spilling out of its box, overlapping text, connectors that cut through
// a node, and connectors drawn across a label.
// Limits: translate, scale and unrotated matrix transforms are followed (rotate and skew are skipped), curved connectors are not
// checked for crossings, and text widths are estimates.
// Usage: node lint-svg-geometry.cjs <file.svg> [--json] [--strict]
// Exit 0 = no errors (warnings allowed unless --strict), 1 = defects, 2 = bad input.

const fs = require('node:fs');

const SKIP_CONTAINERS = new Set(['defs', 'marker', 'pattern', 'clipPath', 'symbol', 'mask', 'filter', 'linearGradient', 'radialGradient', 'style', 'title', 'desc', 'metadata']);
const TOL = 2;

function attrs(src) {
  const out = {};
  for (const m of src.matchAll(/([:\w-]+)\s*=\s*("([^"]*)"|'([^']*)')/g)) out[m[1]] = m[3] !== undefined ? m[3] : m[4];
  if (out.style) {
    for (const decl of out.style.split(';')) {
      const i = decl.indexOf(':');
      if (i > 0) out[decl.slice(0, i).trim()] = decl.slice(i + 1).trim();
    }
  }
  return out;
}

function num(v, d = 0) {
  const n = parseFloat(v);
  return Number.isFinite(n) ? n : d;
}

// CSS rules that matter for layout: class selectors (`.x`, `text.x`) and element selectors (`text`, `svg text`).
function cssRules(svg) {
  const byClass = {};
  const byTag = {};
  for (const block of svg.matchAll(/<style[^>]*>([\s\S]*?)<\/style>/g)) {
    const css = block[1].replace(/\/\*[\s\S]*?\*\//g, '').replace(/<!\[CDATA\[|\]\]>/g, '').replace(/@import[^;]*;/g, '');
    for (const r of css.matchAll(/([^{}@]+)\{([^{}]*)\}/g)) {
      const decls = {};
      for (const d of r[2].split(';')) {
        const i = d.indexOf(':');
        if (i > 0) decls[d.slice(0, i).trim()] = d.slice(i + 1).replace(/!important/, '').trim();
      }
      for (const sel of r[1].split(',')) {
        // Only simple selectors (`.x`, `text`, `text.x`, `svg text`): a descendant rule
        // such as `.legend text` would otherwise be applied to every text.
        const parts = sel.trim().split(/[\s>+~]+/).filter(Boolean);
        if (parts.length > 2 || (parts.length === 2 && parts[0] !== 'svg')) continue;
        const last = parts.pop() || '';
        const m = last.match(/^([a-z]+)?(?:\.([\w-]+))?$/i);
        if (!m) continue;
        if (m[2]) byClass[m[2]] = { ...(byClass[m[2]] || {}), ...decls };
        else if (m[1]) byTag[m[1]] = { ...(byTag[m[1]] || {}), ...decls };
      }
    }
  }
  return { byClass, byTag };
}

// Axis-aligned transform {a, d, e, f}: X = a*x + e, Y = d*y + f. translate, scale and an
// unrotated matrix() are followed; rotate, skew or a rotated matrix return null (not tracked).
const IDENTITY = { a: 1, d: 1, e: 0, f: 0 };
function compose(p, l) {
  return { a: p.a * l.a, d: p.d * l.d, e: p.a * l.e + p.e, f: p.d * l.f + p.f };
}
function transformOf(t) {
  let m = IDENTITY;
  for (const op of (t || '').matchAll(/(\w+)\(([^)]*)\)/g)) {
    const v = op[2].trim().split(/[\s,]+/).filter(Boolean).map(Number);
    let l;
    if (op[1] === 'translate') l = { a: 1, d: 1, e: v[0] || 0, f: v[1] || 0 };
    else if (op[1] === 'scale') l = { a: v[0] ?? 1, d: v[1] ?? v[0] ?? 1, e: 0, f: 0 };
    else if (op[1] === 'matrix' && v.length === 6 && !v[1] && !v[2]) l = { a: v[0], d: v[3], e: v[4], f: v[5] };
    else return null;
    if (![l.a, l.d, l.e, l.f].every(Number.isFinite) || !l.a || !l.d) return null;
    m = compose(m, l);
  }
  return m;
}
const mapX = (t, x) => t.a * x + t.e;
const mapY = (t, y) => t.d * y + t.f;

function decodeEntities(s) {
  return s.replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'")
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(+n)).replace(/&#x([\da-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16))).replace(/&amp;/g, '&');
}

// Approximate advance width: wide glyphs (CJK, emoji) ~1em, capitals ~0.64em, others ~0.53em;
// monospace fonts ~0.6em for every narrow glyph.
function textWidth(str, size, bold, mono) {
  let w = 0;
  for (const ch of str) {
    const cp = ch.codePointAt(0);
    if (cp > 0x2e80) w += 1.0;
    else if (mono) w += 0.6;
    else if (/[A-Z0-9]/.test(ch)) w += 0.64;
    else if (/[il.,:;'|!]/.test(ch)) w += 0.3;
    else if (ch === ' ') w += 0.3;
    else w += 0.53;
  }
  return w * size * (bold ? 1.07 : 1);
}

function pathSegments(d) {
  const segs = [];
  const toks = d.match(/[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?/g) || [];
  let i = 0;
  let cmd = '';
  let x = 0;
  let y = 0;
  let sx = 0;
  let sy = 0;
  const n = () => num(toks[i++]);
  const counts = { C: 6, S: 4, Q: 4, T: 2, A: 7 };
  while (i < toks.length) {
    if (/[A-Za-z]/.test(toks[i])) cmd = toks[i++];
    const rel = cmd === cmd.toLowerCase();
    const C = cmd.toUpperCase();
    if (C === 'Z') {
      segs.push([x, y, sx, sy]);
      x = sx;
      y = sy;
      // Numbers straight after Z are invalid; skip them instead of looping on them.
      while (i < toks.length && !/[A-Za-z]/.test(toks[i])) i++;
      cmd = '';
      continue;
    }
    if (!C) { i++; continue; }
    if (i >= toks.length) break;
    if (C === 'M') { x = rel ? x + n() : n(); y = rel ? y + n() : n(); sx = x; sy = y; cmd = rel ? 'l' : 'L'; continue; }
    if (C === 'L') { const nx = rel ? x + n() : n(); const ny = rel ? y + n() : n(); segs.push([x, y, nx, ny]); x = nx; y = ny; continue; }
    if (C === 'H') { const nx = rel ? x + n() : n(); segs.push([x, y, nx, y]); x = nx; continue; }
    if (C === 'V') { const ny = rel ? y + n() : n(); segs.push([x, y, x, ny]); y = ny; continue; }
    // Curves and arcs: keep only the endpoint, as a chord, flagged so crossing checks skip it.
    const k = counts[C];
    if (!k) { i++; continue; }
    const vals = [];
    for (let j = 0; j < k; j++) vals.push(n());
    const nx = rel ? x + vals[k - 2] : vals[k - 2];
    const ny = rel ? y + vals[k - 1] : vals[k - 1];
    segs.push([x, y, nx, ny, 'curve']);
    x = nx;
    y = ny;
  }
  return segs;
}

const INHERITED = ['font-size', 'font-weight', 'font-family', 'text-anchor', 'marker-start', 'marker-end'];

function parse(svg) {
  const css = cssRules(svg);
  const root = svg.replace(/<!--[\s\S]*?-->/g, '').match(/<svg\b([^>]*)>/);
  if (!root) throw new Error('no <svg> root element');
  const ra = attrs(root[1]);
  let vb;
  if (ra.viewBox) {
    const p = ra.viewBox.trim().split(/[\s,]+/).map(Number);
    vb = { x: p[0], y: p[1], w: p[2], h: p[3] };
  } else {
    vb = { x: 0, y: 0, w: num(ra.width), h: num(ra.height) };
  }
  // Without a viewBox or a size the canvas is unknown: the canvas check is skipped, the rest still runs.
  if (!(vb.w > 0 && vb.h > 0)) vb = null;

  const rects = [];
  const texts = [];
  const edges = [];
  const stack = [];
  let skip = 0;
  let tf = IDENTITY;
  let inherited = { 'font-size': 16 };
  // Inside a rotate or skew transform the geometry is not tracked, so its contents are skipped.
  let warped = false;
  let openText = null;
  const lineOf = (t) => t.lines[t.lines.length - 1];
  const tagRe = /<(\/?)([a-zA-Z][\w:-]*)((?:[^>"']|"[^"]*"|'[^']*')*?)(\/?)>|([^<]+)/g;
  for (const m of svg.replace(/<!--[\s\S]*?-->/g, '').matchAll(tagRe)) {
    if (m[5] !== undefined) {
      if (openText && !skip) lineOf(openText).text += m[5];
      continue;
    }
    const [, close, name, rest, self] = m;
    if (close) {
      const top = stack.pop();
      if (top) {
        tf = top.tf;
        inherited = top.inherited;
        warped = top.warped;
        if (top.skip) skip--;
      }
      if (name === 'text' && openText) {
        for (const line of openText.lines) {
          const text = decodeEntities(line.text.replace(/\s+/g, ' ').trim());
          if (text) texts.push({ ...openText.style, x: line.x, y: line.y, text });
        }
        openText = null;
      }
      continue;
    }
    const a = attrs(rest);
    const local = transformOf(a.transform);
    const here = local ? compose(tf, local) : tf;
    // Resolve style: inherited < element rule < class rules < attributes and inline style.
    const own = { ...(css.byTag[name] || {}) };
    for (const c of (a.class || '').split(/\s+/).filter(Boolean)) Object.assign(own, css.byClass[c] || {});
    for (const k of Object.keys(a)) own[k] = a[k];
    const style = { ...inherited };
    for (const k of INHERITED) if (own[k] !== undefined) style[k] = own[k];
    // Resolve font-size to user units: em and % are relative to the parent's size.
    const fs = String(style['font-size']);
    style['font-size'] = /em$/.test(fs) ? num(fs) * num(inherited['font-size'], 16) : /%$/.test(fs) ? (num(fs) / 100) * num(inherited['font-size'], 16) : num(fs, 16);
    const get = (k) => (own[k] !== undefined ? own[k] : style[k]);
    if (!self) {
      const isSkip = SKIP_CONTAINERS.has(name);
      stack.push({ name, tf, inherited, warped, skip: isSkip });
      if (isSkip) skip++;
      tf = here;
      inherited = style;
      if (!local) warped = true;
    }
    if (skip || warped || !local) continue;
    if (name === 'rect') {
      const w = num(a.width);
      const h = num(a.height);
      if (w > 0 && h > 0) {
        const x0 = mapX(here, num(a.x));
        const y0 = mapY(here, num(a.y));
        const x1 = mapX(here, num(a.x) + w);
        const y1 = mapY(here, num(a.y) + h);
        rects.push({ x: Math.min(x0, x1), y: Math.min(y0, y1), w: Math.abs(x1 - x0), h: Math.abs(y1 - y0), fill: get('fill') });
      }
    } else if (name === 'text') {
      if (self) continue;
      const size = style['font-size'] * Math.abs(here.d);
      openText = {
        style: {
          size, bold: /bold|[6-9]00/.test(String(style['font-weight'] || '')), anchor: style['text-anchor'] || 'start',
          mono: /mono|courier|consolas|menlo/i.test(String(style['font-family'] || '')),
        },
        tf: here,
        lines: [{ x: mapX(here, num(a.x)), y: mapY(here, num(a.y)), text: '' }],
      };
    } else if (name === 'tspan' && openText) {
      // A tspan with its own x, y or dy starts a new line (multi-line labels).
      if (a.x !== undefined || a.y !== undefined || a.dy !== undefined) {
        const prev = lineOf(openText);
        const dy = String(a.dy || '0');
        const dyPx = /em$/.test(dy) ? num(dy) * openText.style.size : num(dy) * Math.abs(here.d);
        const line = {
          x: a.x !== undefined ? mapX(here, num(a.x)) : openText.lines[0].x,
          y: a.y !== undefined ? mapY(here, num(a.y)) : prev.y + dyPx,
          text: '',
        };
        if (prev.text.trim() === '' && openText.lines.length === 1 && a.dy === undefined) openText.lines[0] = line;
        else openText.lines.push(line);
      }
    } else if (name === 'line' || name === 'path' || name === 'polyline') {
      const marker = get('marker-end') || get('marker-start');
      const fill = get('fill');
      let segs = [];
      if (name === 'line') segs = [[num(a.x1), num(a.y1), num(a.x2), num(a.y2)]];
      else if (name === 'polyline') {
        const p = (a.points || '').trim().split(/[\s,]+/).map(Number);
        for (let i = 0; i + 3 < p.length; i += 2) segs.push([p[i], p[i + 1], p[i + 2], p[i + 3]]);
      } else segs = pathSegments(a.d || '');
      const closed = name === 'path' && /[Zz]/.test(a.d || '');
      const filled = fill && fill !== 'none' && fill !== 'transparent';
      // Connectors: anything with an arrow marker, or an open, unfilled line/path.
      if (marker || (!closed && !filled)) {
        segs = segs.map((x) => [mapX(here, x[0]), mapY(here, x[1]), mapX(here, x[2]), mapY(here, x[3]), x[4]]);
        if (segs.length) edges.push({ segs, marker: Boolean(marker) });
      }
    }
  }
  return { vb, rects, texts, edges };
}

function textBox(t) {
  const w = textWidth(t.text, t.size, t.bold, t.mono);
  const x0 = t.anchor === 'middle' ? t.x - w / 2 : t.anchor === 'end' ? t.x - w : t.x;
  return { x: x0, y: t.y - t.size * 0.8, w, h: t.size * 1.0 };
}

const inside = (px, py, r, pad = 0) => px >= r.x - pad && px <= r.x + r.w + pad && py >= r.y - pad && py <= r.y + r.h + pad;
const area = (r) => r.w * r.h;
function overlap(a, b) {
  const w = Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
  const h = Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y);
  return w > 0 && h > 0 ? w * h : 0;
}
const contains = (outer, inner) => inner.x >= outer.x - 0.5 && inner.y >= outer.y - 0.5 && inner.x + inner.w <= outer.x + outer.w + 0.5 && inner.y + inner.h <= outer.y + outer.h + 0.5;

// Liang-Barsky: does segment p0-p1 enter rectangle r (shrunk by pad)?
function segHitsRect(s, r, pad) {
  const x0 = r.x + pad;
  const y0 = r.y + pad;
  const x1 = r.x + r.w - pad;
  const y1 = r.y + r.h - pad;
  if (x1 <= x0 || y1 <= y0) return false;
  const dx = s[2] - s[0];
  const dy = s[3] - s[1];
  let t0 = 0;
  let t1 = 1;
  for (const [p, q] of [[-dx, s[0] - x0], [dx, x1 - s[0]], [-dy, s[1] - y0], [dy, y1 - s[1]]]) {
    if (p === 0) { if (q < 0) return false; continue; }
    const t = q / p;
    if (p < 0) { if (t > t1) return false; if (t > t0) t0 = t; } else { if (t < t0) return false; if (t < t1) t1 = t; }
  }
  return t1 - t0 > 1e-6 && Math.hypot(dx * (t1 - t0), dy * (t1 - t0)) > 3;
}

function lint(svg) {
  const { vb, rects, texts, edges } = parse(svg);
  const issues = [];
  const seen = new Set();
  const add = (level, kind, msg, at) => {
    const key = `${kind}|${msg}`;
    if (seen.has(key)) return;
    seen.add(key);
    issues.push({ level, kind, msg, at: at.map((v) => Math.round(v)) });
  };

  // Node boxes: drop full-canvas backgrounds and group containers. A container holds another
  // node-sized box that is not a full-width band; header bands (ER tables, UML compartments,
  // browser bars) and small icon tiles inside a box keep it a node.
  const visible = rects.filter((r) => !(vb && r.w >= vb.w * 0.9 && r.h >= vb.h * 0.9));
  const isContainer = (r) => visible.some((o) => o !== r && area(o) < area(r) * 0.9 && contains(r, o) && o.w >= 40 && o.h >= 30 && o.w < r.w * 0.85);
  const nodes = visible.filter((r) => r.w >= 24 && r.h >= 16 && !isContainer(r));
  const tboxes = texts.map((t) => ({ t, b: textBox(t) }));

  for (const { t, b } of tboxes) {
    if (vb && (b.x < vb.x - TOL || b.x + b.w > vb.x + vb.w + TOL || b.y < vb.y - TOL || b.y + b.h > vb.y + vb.h + TOL)) {
      add('error', 'text-outside-canvas', `"${t.text}" runs past the canvas edge`, [t.x, t.y]);
    }
    const anchorY = t.y - t.size * 0.35;
    const host = nodes.filter((r) => inside(t.x, anchorY, r)).sort((p, q) => area(p) - area(q))[0];
    if (host) {
      const spill = Math.max(host.x - b.x, b.x + b.w - (host.x + host.w));
      if (spill > Math.max(TOL, t.size * 0.25)) add('error', 'text-overflows-box', `"${t.text}" is ${Math.round(spill)}px wider than its box`, [t.x, t.y]);
    }
  }
  for (let i = 0; i < tboxes.length; i++) {
    for (let j = i + 1; j < tboxes.length; j++) {
      const a = tboxes[i];
      const c = tboxes[j];
      const ov = overlap(a.b, c.b);
      if (ov > 0.15 * Math.min(area(a.b), area(c.b))) add('error', 'text-overlap', `"${a.t.text}" overlaps "${c.t.text}"`, [a.t.x, a.t.y]);
    }
  }
  for (const e of edges) {
    const first = e.segs[0];
    const last = e.segs[e.segs.length - 1];
    const ends = [[first[0], first[1]], [last[2], last[3]]];
    // Pills and label badges (under 28px tall) sit on connectors by design; only real nodes count here.
    for (const r of nodes.filter((n) => n.h >= 28)) {
      if (ends.some(([px, py]) => inside(px, py, r, 8))) continue;
      const hit = e.segs.find((s) => s[4] !== 'curve' && segHitsRect(s, r, 4));
      if (hit) add('error', 'edge-through-node', `a connector passes through the box at (${Math.round(r.x)},${Math.round(r.y)} ${Math.round(r.w)}x${Math.round(r.h)})`, [hit[0], hit[1]]);
    }
    if (!e.marker) continue;
    for (const { t, b } of tboxes) {
      const shrunk = { x: b.x + 2, y: b.y + 2, w: b.w - 4, h: b.h - 4 };
      const hit = e.segs.find((s) => s[4] !== 'curve' && segHitsRect(s, shrunk, 0));
      if (hit) add('warn', 'edge-crosses-text', `an arrow is drawn across "${t.text}"`, [t.x, t.y]);
    }
  }
  return { issues, counts: { rects: rects.length, nodes: nodes.length, texts: texts.length, edges: edges.length } };
}

function main(argv) {
  const file = argv.find((a) => !a.startsWith('--'));
  if (!file) {
    console.error('usage: lint-svg-geometry.cjs <file.svg> [--json] [--strict]');
    return 2;
  }
  let result;
  try {
    result = lint(fs.readFileSync(file, 'utf8'));
  } catch (err) {
    console.error(`lint-svg-geometry: ${err.message}`);
    return 2;
  }
  const errors = result.issues.filter((i) => i.level === 'error');
  const warns = result.issues.filter((i) => i.level === 'warn');
  if (argv.includes('--json')) console.log(JSON.stringify(result, null, 2));
  else {
    for (const i of result.issues) console.log(`${i.level.padEnd(5)} ${i.kind} at ${i.at.join(',')}: ${i.msg}`);
    console.log(`${errors.length} error(s), ${warns.length} warning(s) in ${result.counts.texts} texts, ${result.counts.nodes} boxes, ${result.counts.edges} connectors`);
  }
  return errors.length || (argv.includes('--strict') && warns.length) ? 1 : 0;
}

if (require.main === module) process.exitCode = main(process.argv.slice(2));
module.exports = { lint, parse, textWidth, pathSegments };

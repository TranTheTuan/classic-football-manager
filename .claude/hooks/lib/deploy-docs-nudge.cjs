'use strict';
/**
 * deploy-docs-nudge.cjs - Up to two session-start lines about the per-environment deployment docs: the repo
 * deploys but the index is missing or unfilled, and filled environment files that were last verified long ago.
 *
 * Bounded work: one walk (the same one `detect` uses), one readdir of the environment folder, at most MAX_ENV_FILES
 * heads of 16 KB, regular files only. Names and dates from repo files are printed only after they pass a strict check.
 */

const fs = require('node:fs');
const path = require('node:path');
const { walkBounded, readHead, hasDeploySignals, isRealDir, ENV_NAME_RE, FILL_RE, DOC_HEAD_BYTES } = require('./deploy-signals.cjs');
const { renderableText } = require('./docs-layout.cjs');
const { parseFrontmatter } = require('./front-matter.cjs');

const DEFAULT_STALE_DAYS = 90;
const MAX_ENV_FILES = 20;
const MAX_STALE_SHOWN = 3;
const DAY_MS = 24 * 60 * 60 * 1000;

/** Stale threshold in days: a non-negative integer, else the default. 0 turns the stale line off. */
function resolveStaleDays(value) {
  return Number.isInteger(value) && value >= 0 ? value : DEFAULT_STALE_DAYS;
}

/** Epoch ms of a strict, real YYYY-MM-DD date, else null. */
function parseStrictDate(value) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return null;
  const ms = Date.parse(`${value}T00:00:00Z`);
  return Number.isNaN(ms) || new Date(ms).toISOString().slice(0, 10) !== value ? null : ms;
}

function staleEnvFiles(envDir, staleDays, now) {
  if (!isRealDir(envDir)) return [];
  let names;
  try { names = fs.readdirSync(envDir); } catch { return []; }
  const candidates = names
    .filter((n) => n.endsWith('.md') && ENV_NAME_RE.test(n.slice(0, -3)) && renderableText(n))
    .sort()
    .slice(0, MAX_ENV_FILES);
  const stale = [];
  for (const name of candidates) {
    const head = readHead(path.join(envDir, name), DOC_HEAD_BYTES);
    if (head === null || FILL_RE.test(head)) continue;
    const date = parseFrontmatter(head).last_verified;
    const verified = parseStrictDate(date);
    if (verified !== null && now - verified > staleDays * DAY_MS) stale.push(`${name} (${date})`);
  }
  return stale;
}

/**
 * @param {{ baseDir: string, docsDir: string, notice?: unknown, staleDays?: unknown, now?: number }} opts docsDir is absolute
 * @returns {string[]} zero to two lines
 */
function deployDocsNudge({ baseDir, docsDir, notice, staleDays, now = Date.now() }) {
  if (notice === false) return [];
  const lines = [];
  const rel = path.relative(baseDir, docsDir).split(path.sep).join('/');
  const label = renderableText(rel) ? rel : 'docs';
  const conventions = path.join(docsDir, 'conventions');

  const { found, files } = hasDeploySignals(baseDir, { walk: walkBounded(baseDir) });
  if (found) {
    const index = readHead(path.join(conventions, 'deployment.md'), DOC_HEAD_BYTES);
    if (index === null || FILL_RE.test(index)) {
      const signal = files.find((f) => renderableText(f));
      lines.push(`Deploy config found${signal ? ` (${signal})` : ''} but ${label}/conventions/deployment.md is missing or unfilled: run /adf-docs update or "node .claude/skills/adf-docs/scripts/deploy-docs.cjs detect". Hide with docs.deployNotice: false.`);
    }
  }

  const days = resolveStaleDays(staleDays);
  if (days > 0) {
    const stale = staleEnvFiles(path.join(conventions, 'deployment'), days, now);
    if (stale.length > 0) lines.push(`Deployment docs last verified over ${days} days ago: ${stale.slice(0, MAX_STALE_SHOWN).join(', ')}. Re-check them before deploying.`);
  }
  return lines;
}

module.exports = { deployDocsNudge, resolveStaleDays, parseStrictDate, DEFAULT_STALE_DAYS, MAX_ENV_FILES };

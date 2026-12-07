'use strict';

// `git-flow.cjs refresh-settings`: rewrite the settings block of <docs>/conventions/git-workflow.md from
// the current `git` config without a full install. The decisions are the installer's (shared in
// hooks/lib/git-settings-doc-refresh.cjs). The project is the target directory's own: its config and its
// `paths.docs`, never the session's environment, so a workspace member refreshes its own file.

const fs = require('fs');
const os = require('os');
const path = require('path');
const crypto = require('crypto');
const { planRefresh } = require('../../../../hooks/lib/git-settings-doc-refresh.cjs');
const { BEGIN, END } = require('../../../../hooks/lib/git-settings-doc-block.cjs');
const { findWorkspaceRoot, loadManifest, memberPath, resolveMemberGitSource } = require('../../../../hooks/lib/workspace-manifest.cjs');
const { resolveDocsRoot } = require('../../../_shared/lib/resolve-docs-root.cjs');

const SETTINGS_FILE = 'conventions/git-workflow.md';
const BROKEN_MARKERS_HINT = '(each marker once, the begin line before the end line); fix them or delete both lines, then run refresh-settings';

const real = (p) => { try { return fs.realpathSync(p); } catch { return path.resolve(p); } };
const lstatOrNull = (p) => { try { return fs.lstatSync(p); } catch { return null; } };

/** The directories (resolved) the workspace manifest above `start` lists as members, with the workspace root. */
function memberDirs(start) {
  const wsRoot = findWorkspaceRoot(start);
  const loaded = wsRoot ? loadManifest(wsRoot) : null;
  return loaded?.manifest ? new Set(loaded.manifest.members.map((m) => path.resolve(memberPath(wsRoot, m)))) : new Set();
}

/**
 * The project `start` belongs to: the first ancestor (itself included, never $HOME) with a `.claude` entry.
 * A `.claude` that is not a real directory (a symlink, a file) is refused, never walked past. The walk stops
 * at a git top level or a workspace member root without `.claude/`: that is not an ADF project of its own,
 * and an ancestor's file is never rewritten for it. Returns `{ root }` or `{ error }`.
 */
function projectRootOf(start) {
  const home = real(os.homedir());
  const members = memberDirs(start);
  for (let dir = start; ; dir = path.dirname(dir)) {
    if (real(dir) === home) break;
    const entry = lstatOrNull(path.join(dir, '.claude'));
    if (entry) return entry.isDirectory() ? { root: dir } : { error: `${path.join(dir, '.claude')} is ${entry.isSymbolicLink() ? 'a symlink' : 'not a directory'}; it is not refreshed through it` };
    if (members.has(dir) || lstatOrNull(path.join(dir, '.git'))) return { error: `${dir} is a ${members.has(dir) ? 'workspace member' : 'git repository'} without a .claude/ directory; there is no project settings block to refresh` };
    if (path.dirname(dir) === dir) break;
  }
  return { error: `no .claude/ directory found from ${start}; run this in an ADF project` };
}

/** `{ git }` from the project's config: a missing file is the defaults, an unreadable one an error. */
function readRawGit(root) {
  let text;
  try { text = fs.readFileSync(path.join(root, '.claude', 'config', 'adf-config.json'), 'utf8'); }
  catch (err) { return err.code === 'ENOENT' ? { git: undefined } : { error: `.claude/config/adf-config.json is unreadable (${err.code || 'error'})` }; }
  try {
    const config = JSON.parse(text);
    if (config && typeof config === 'object' && !Array.isArray(config)) return { git: config.git };
  } catch { /* falls through */ }
  return { error: '.claude/config/adf-config.json does not parse as a JSON object' };
}

/** The first directory between `root` and `file` (the file's own folders) that is a symlink, else null. */
function symlinkedParent(root, file) {
  const parts = path.relative(root, path.dirname(file)).split(path.sep).filter(Boolean);
  let dir = root;
  for (const part of parts) {
    dir = path.join(dir, part);
    const stat = lstatOrNull(dir);
    if (stat?.isSymbolicLink()) return path.relative(root, dir).split(path.sep).join('/');
  }
  return null;
}

/** Temp file created exclusively next to the target, then renamed over it; the file keeps its mode. */
function writeBeside(file, content, mode) {
  const tmp = path.join(path.dirname(file), `.${path.basename(file)}.${crypto.randomBytes(8).toString('hex')}.tmp`);
  try {
    fs.writeFileSync(tmp, content, { flag: 'wx', mode });
    fs.chmodSync(tmp, mode);
    fs.renameSync(tmp, file);
  } catch (err) {
    try { fs.unlinkSync(tmp); } catch { /* never created, or already moved */ }
    throw err;
  }
}

const done = (status, rel, text, exit = 0, root = null) => ({ result: { status, file: rel, ...(root ? { root } : {}), ...(exit ? { error: text } : {}) }, text: exit ? `error: ${text}` : root ? `${text}\nproject: ${root}` : text, exit });

/** A strict UTF-8 decode that keeps a BOM; null when the bytes are not valid UTF-8 (they would not survive a rewrite). */
function decodeUtf8(buf) {
  try { return new TextDecoder('utf-8', { fatal: true, ignoreBOM: true }).decode(buf); } catch { return null; }
}

function refreshSettings(config, ctx, opts = {}) {
  if (opts._.length > 1) return done('error', null, `unexpected argument ${opts._.slice(1).join(' ')}; refresh-settings takes --cwd <dir>, --dry-run and --json`, 2);
  if (!fs.statSync(ctx.cwd, { throwIfNoEntry: false })?.isDirectory()) return done('error', null, `${ctx.cwd} is not an existing directory`, 2);
  const found = projectRootOf(ctx.cwd);
  if (found.error) return done('error', null, found.error, 2);
  const root = found.root;
  const fail = (rel, text, exit) => done('error', rel, text, exit, root);
  const raw = readRawGit(root);
  if (raw.error) return fail(null, raw.error, 1);
  const member = resolveMemberGitSource(root);
  if (member && member.source !== 'member config') return fail(null, `${root} is the workspace member ${member.member} and has no git section of its own, so its rules come from ${member.workspaceRoot}/adf-workspace.json; run refresh-settings in the workspace root, or give the member its own git section in .claude/config/adf-config.json`, 2);
  const docs = resolveDocsRoot({ projectDir: root, env: {} });
  const file = path.join(docs, SETTINGS_FILE);
  const rel = path.relative(root, file).split(path.sep).join('/');
  if (rel === '..' || rel.startsWith(`..${path.sep}`) || path.isAbsolute(rel)) return fail(null, `the docs root ${docs} is outside the project`, 1);

  const link = symlinkedParent(root, file);
  if (link) return fail(rel, `${link} is a symlink; the settings block was not refreshed`, 1);
  const stat = lstatOrNull(file);
  if (!stat) return done('no file', rel, `no file: ${rel} does not exist; run install.sh to seed it`, 0, root);
  if (!stat.isFile()) return fail(rel, `${rel} is ${stat.isSymbolicLink() ? 'a symlink' : 'not a regular file'}; the settings block was not refreshed`, 1);

  let text;
  try { text = decodeUtf8(fs.readFileSync(file)); } catch (err) { return fail(rel, `${rel} is unreadable (${err.code || 'error'})`, 2); }
  if (text === null) return fail(rel, `${rel} is not valid UTF-8; the settings block was not refreshed (a rewrite would corrupt the other text)`, 1);
  if (!text.includes(BEGIN) && !text.includes(END)) return done('no block', rel, `no block: ${rel} has no settings block markers; copy the adf:git-settings block (begin and end lines) from .claude/templates/docs/conventions/git-workflow.md into it, then run refresh-settings`, 0, root);

  const plan = planRefresh(text, root, raw.git);
  switch (plan.action) {
    case 'malformed': return fail(rel, `${rel} has broken settings block markers ${BROKEN_MARKERS_HINT}`, 1);
    case 'error': return fail(rel, `${rel}: settings block kept as it is because ${plan.reason}`, 1);
    case 'edited': return done('edited (left alone)', rel, `edited (left alone): ${rel}: settings block edited, not refreshed; delete the lines between the markers to get it back`, 0, root);
    case 'current': return done('current', rel, `current: ${rel}`, 0, root);
    default:
      if (opts['dry-run']) return done(`would ${plan.action === 'filled' ? 'fill' : 'update'}`, rel, `would ${plan.action === 'filled' ? 'fill' : 'update'}: ${rel} (dry run, nothing written)`, 0, root);
      try { writeBeside(file, plan.text, stat.mode & 0o777); } catch (err) { return fail(rel, `${rel} could not be written (${err.code || 'error'})`, 2); }
      return done(plan.action, rel, `${plan.action}: ${rel}`, 0, root);
  }
}

module.exports = { refreshSettings };

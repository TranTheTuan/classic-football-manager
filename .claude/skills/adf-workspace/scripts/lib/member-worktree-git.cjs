/**
 * member-worktree-git.cjs - Create or remove one member's worktree, for member-worktrees.cjs.
 *
 * A new branch starts where the member's git workflow says (its open release in a release
 * train, its main branch in trunk), else at the first of dev/develop/main/master. An existing
 * branch is checked out as it is. Removing never discards uncommitted or untracked work
 * (submodules included) without --force, and always keeps the branch.
 *
 * @module member-worktree-git
 */

'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { execFileSync } = require('child_process');

/** Run git with an argv array (no shell). */
function git(args, cwd) {
  try {
    const output = execFileSync('git', args, { cwd, encoding: 'utf-8', stdio: ['ignore', 'pipe', 'pipe'] });
    // Porcelain status keeps its leading column: trim only the end
    return { success: true, output: args[0] === 'status' ? output.trimEnd() : output.trim() };
  } catch (error) {
    return { success: false, stderr: (error.stderr && error.stderr.toString().trim()) || error.message };
  }
}

const hasRef = (ref, cwd) => git(['show-ref', '--verify', '--quiet', ref], cwd).success;

function sanitizeBranchPrefix(value) {
  const raw = String(value || '').trim().toLowerCase();
  const safe = raw.replace(/[^a-z0-9-]/g, '-').replace(/-+/g, '-').replace(/^-|-$/g, '').slice(0, 20);
  return safe || 'feat';
}

/** Feature name to a branch segment; `preserveCase` (--no-prefix) keeps case and `/`. Empty when nothing usable is left. */
function sanitizeFeatureName(name, preserveCase = false) {
  const raw = String(name || '').trim();
  if (!raw) return '';
  let ascii = raw.normalize('NFKD').replace(/[̀-ͯ]/g, '');
  if (!preserveCase) ascii = ascii.toLowerCase();
  if (preserveCase && ascii.split('/').some((seg) => seg === '..')) return '';
  ascii = ascii
    .replace(preserveCase ? /[^a-zA-Z0-9/.-]/g : /[^a-z0-9-]/g, '-')
    .replace(/-+/g, '-')
    .replace(/^-|-$/g, '');
  if (preserveCase) ascii = ascii.replace(/\/+/g, '/').replace(/^\/|\/$/g, '').replace(/-?\/-?/g, '/');
  ascii = ascii.slice(0, preserveCase ? 80 : 50);
  if (ascii) return ascii;
  if (/[\p{L}\p{N}]/u.test(raw)) return `feature-${crypto.createHash('sha1').update(raw).digest('hex').slice(0, 8)}`;
  return '';
}

const flattenForDirectoryName = (segment) => segment.replace(/\//g, '-');

function detectBaseBranch(cwd) {
  for (const branch of ['dev', 'develop', 'main', 'master']) {
    if (hasRef(`refs/heads/${branch}`, cwd) || hasRef(`refs/remotes/origin/${branch}`, cwd)) return branch;
  }
  return 'main';
}

/**
 * Where a new branch starts under the member's git workflow, or null when the flow is off.
 * Prefers the remote-tracking ref, which is fresher.
 */
function flowBaseBranch(cwd, prefix) {
  let config;
  let openReleases;
  try {
    config = require('../../../../hooks/lib/git-flow-config.cjs').getGitConfig(cwd);
    ({ openReleases } = require('../../../adf-git/scripts/lib/release-version.cjs'));
  } catch {
    return null;
  }
  if (!config.enabled) return null;
  const ref = (name) => (hasRef(`refs/remotes/origin/${name}`, cwd) ? `origin/${name}` : hasRef(`refs/heads/${name}`, cwd) ? name : null);
  if (config.flow === 'trunk' || prefix === 'hotfix' || prefix === 'release') return { base: ref(config.mainBranch) };
  const list = (args) => {
    const r = git(args, cwd);
    return r.success ? r.output.split('\n').filter(Boolean) : [];
  };
  const { open } = openReleases(config, {
    tags: list(['tag', '--list']),
    branches: list(['for-each-ref', '--format=%(refname:lstrip=3)', `refs/remotes/origin/${config.branches.release}`]),
  });
  if (open.length === 0) {
    return { base: ref(config.mainBranch), warning: `No open release branch: starting from ${config.mainBranch}. Cut a release (git-flow.cjs cut-release <x.y.z>) before opening this branch's PR.` };
  }
  return { base: ref(open[0]) };
}

/** Copy `.env*.example` templates from the member into the new worktree without replacing a file. */
function copyEnvTemplates(srcDir, destDir) {
  const copied = [];
  const warnings = [];
  let names = [];
  try { names = fs.readdirSync(srcDir); } catch { return { copied, warnings }; }
  for (const name of names) {
    if (!name.startsWith('.env') || !name.endsWith('.example')) continue;
    const src = path.join(srcDir, name);
    const to = name.replace(/\.example$/, '');
    try {
      if (!fs.lstatSync(src).isFile()) continue;
      fs.copyFileSync(src, path.join(destDir, to), fs.constants.COPYFILE_EXCL);
      copied.push({ from: name, to });
    } catch (err) {
      if (err.code !== 'EEXIST') warnings.push(`Failed to copy ${name}: ${err.message}`);
    }
  }
  return { copied, warnings };
}

/** Uncommitted work in the member checkout, which a new worktree does not carry. */
function dirtyWarning(cwd) {
  const status = git(['status', '--porcelain'], cwd);
  if (!status.success || !status.output) return null;
  const lines = status.output.split('\n').filter(Boolean);
  const modified = lines.filter((l) => l[1] === 'M').length;
  const staged = lines.filter((l) => /^[MADRC]/.test(l)).length;
  const untracked = lines.filter((l) => l.startsWith('??')).length;
  return `Uncommitted changes in the member checkout (${modified} modified, ${staged} staged, ${untracked} untracked) stay there; the new worktree starts from the base without them`;
}

/**
 * Add a worktree of the member at `memberDir` on `branch`, with submodules checked out.
 * @returns {{ ok: boolean, code?: string, error?: string, baseBranch?: string, baseBranchSource?: string, warnings?: string[] }}
 */
function createMemberWorktree(memberDir, { branch, prefix, worktreePath, dryRun }) {
  const warnings = [];
  const dirty = dirtyWarning(memberDir);
  if (dirty) warnings.push(dirty);
  const flowBase = flowBaseBranch(memberDir, prefix);
  if (flowBase && flowBase.warning) warnings.push(flowBase.warning);
  const baseBranch = (flowBase && flowBase.base) || detectBaseBranch(memberDir);
  const baseBranchSource = flowBase && flowBase.base ? 'git-workflow' : 'auto-detected';
  const list = git(['worktree', 'list', '--porcelain'], memberDir);
  if (list.success && list.output.split('\n').includes(`branch refs/heads/${branch}`)) {
    return { ok: false, code: 'BRANCH_CHECKED_OUT', error: `Branch "${branch}" is already checked out in another worktree` };
  }
  const exists = hasRef(`refs/heads/${branch}`, memberDir) ? 'local' : hasRef(`refs/remotes/origin/${branch}`, memberDir) ? 'remote' : null;
  if (dryRun) return { ok: true, baseBranch, baseBranchSource, warnings };
  try {
    fs.mkdirSync(path.dirname(worktreePath), { recursive: true });
  } catch (err) {
    return { ok: false, code: 'MKDIR_FAILED', error: `Failed to create ${path.dirname(worktreePath)}: ${err.message}` };
  }
  if (exists === 'remote' && !git(['fetch', 'origin', branch], memberDir).success) {
    return { ok: false, code: 'FETCH_FAILED', error: `Failed to fetch branch from remote: ${branch}` };
  }
  const add = exists
    ? git(['worktree', 'add', worktreePath, branch], memberDir)
    : git(['worktree', 'add', '-b', branch, worktreePath, baseBranch], memberDir);
  if (!add.success) return { ok: false, code: 'WORKTREE_CREATE_FAILED', error: add.stderr || 'git worktree add failed' };
  const env = copyEnvTemplates(memberDir, worktreePath);
  warnings.push(...env.warnings);
  const sub = git(['submodule', 'update', '--init', '--checkout', '--recursive'], worktreePath);
  if (!sub.success) return { ok: false, code: 'SUBMODULE_CHECKOUT_FAILED', error: `Worktree created but submodule checkout failed: ${sub.stderr}` };
  return { ok: true, baseBranch, baseBranchSource, warnings };
}

/**
 * Remove the member's worktree at `worktreePath`; the branch is kept.
 * @returns {{ ok: boolean, code?: string, error?: string }}
 */
function removeMemberWorktree(memberDir, worktreePath, { force, dryRun }) {
  const real = (p) => { try { return fs.realpathSync(p); } catch { return path.resolve(p); } };
  const list = git(['worktree', 'list', '--porcelain'], memberDir);
  const known = list.success && list.output.split('\n')
    .filter((l) => l.startsWith('worktree '))
    .some((l) => real(l.slice('worktree '.length)) === real(worktreePath));
  if (!known) return { ok: false, code: 'WORKTREE_NOT_FOUND', error: `No worktree of this member at ${worktreePath}` };
  if (dryRun) return { ok: true };
  if (!force) {
    // --ignore-submodules=none: a submodule's own changes count even where .gitmodules hides them
    const status = git(['status', '--porcelain', '--ignore-submodules=none'], worktreePath);
    if (status.success && status.output) {
      return { ok: false, code: 'WORKTREE_DIRTY', error: `Worktree has uncommitted or untracked changes: ${worktreePath}; commit or stash them, or re-run with --force to discard them` };
    }
  }
  let r = git(['worktree', 'remove', ...(force ? ['--force'] : []), '--', worktreePath], memberDir);
  if (!r.success && !force && /working trees containing submodules cannot be/.test(r.stderr)) {
    // The status check found nothing to lose; git refuses only because submodules are checked out
    r = git(['worktree', 'remove', '--force', '--', worktreePath], memberDir);
  }
  return r.success ? { ok: true } : { ok: false, code: 'WORKTREE_REMOVE_FAILED', error: r.stderr || 'git refused to remove the worktree' };
}

module.exports = {
  sanitizeBranchPrefix, sanitizeFeatureName, flattenForDirectoryName, createMemberWorktree, removeMemberWorktree,
};

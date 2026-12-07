#!/usr/bin/env node
/**
 * member-worktrees.cjs - One worktree per workspace member in a plan's scope.
 *
 *   create <feature> --plan <dir> [--prefix <type> | --no-prefix] [--dry-run] [--json]
 *   remove <feature> --plan <dir> [--prefix <type> | --no-prefix] [--force] [--dry-run] [--json]
 *
 * Run at the workspace root. Each member in scope gets `<workspace>/worktrees/<member>-<feature>`
 * on the same branch (`<prefix>/<feature>`, default prefix `feat`), with submodules checked out.
 * A member that fails is reported and the others still run; exit 1 when any failed. `remove`
 * keeps the branches and refuses a worktree with changes unless `--force`.
 */

'use strict';

const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');
const { loadManifest, memberPath, isCloned, MANIFEST_FILE } = require('../../../hooks/lib/workspace-manifest.cjs');
const { planDirInside, scopePaths, membersForPaths } = require('../../../hooks/lib/scope-members.cjs');
const {
  sanitizeBranchPrefix, sanitizeFeatureName, flattenForDirectoryName, createMemberWorktree, removeMemberWorktree,
} = require('./lib/member-worktree-git.cjs');

/** Branch checked out in the worktree at `worktreePath` of `repoDir`: its name, '' when detached, null when git lists no such worktree. */
function worktreeBranchAt(repoDir, worktreePath) {
  const r = spawnSync('git', ['-C', repoDir, 'worktree', 'list', '--porcelain'], { encoding: 'utf8', timeout: 10000, stdio: ['ignore', 'pipe', 'ignore'] });
  if (r.error || r.status !== 0) return null;
  const real = (p) => { try { return fs.realpathSync(p); } catch { return path.resolve(p); } };
  const wanted = real(worktreePath);
  for (const block of r.stdout.split(/\r?\n\r?\n/)) {
    const where = /^worktree (.+)$/m.exec(block);
    if (!where || real(where[1]) !== wanted) continue;
    const ref = /^branch refs\/heads\/(.+)$/m.exec(block);
    return ref ? ref[1] : '';
  }
  return null;
}

/**
 * Create or remove the worktree of every member in a plan's scope.
 * @param {'create'|'remove'} kind
 * @param {{ root: string, plan: string, branch: string, prefix: string|null, worktreeName: string, force?: boolean, dryRun?: boolean, ops?: { create: Function, remove: Function } }} o
 * @returns {{ ok: boolean, error?: string, results?: object[] }}
 */
function runScope(kind, { root, plan, branch, prefix, worktreeName, force = false, dryRun = false, ops = { create: createMemberWorktree, remove: removeMemberWorktree } }) {
  const { manifest, errors } = loadManifest(root);
  if (errors.length > 0) return { ok: false, error: `${errors[0]}; run workspace.cjs check` };
  if (!manifest) return { ok: false, error: `${MANIFEST_FILE} not found: ${kind} runs at the workspace root` };
  const planDir = planDirInside(root, plan);
  if (!planDir) return { ok: false, error: '--plan must be a folder inside the workspace that holds plan.md' };
  const members = membersForPaths(root, manifest, scopePaths(root, { planDir }, { manifest }).paths);
  if (members.length === 0) return { ok: false, error: 'the plan scope names no workspace member' };
  const worktreeRoot = path.join(root, 'worktrees');
  const results = members.map((m) => {
    const base = { member: m.name, branch };
    const worktreePath = path.join(worktreeRoot, `${m.name}-${worktreeName}`);
    if (!isCloned(root, m)) return { ...base, status: 'failed', error: `${m.name} is not cloned; run bootstrap first` };
    const dir = memberPath(root, m);
    if (kind === 'create' && fs.existsSync(worktreePath)) {
      // Only a worktree of this member on this branch counts as done
      const found = worktreeBranchAt(dir, worktreePath);
      if (found === branch) return { ...base, status: 'existing', worktreePath };
      return { ...base, status: 'failed', error: found === null ? `${worktreePath} exists but is not a worktree of ${m.name}` : `${worktreePath} is a worktree on ${found || '(detached HEAD)'}, not ${branch}` };
    }
    let run;
    try {
      run = kind === 'create'
        ? ops.create(dir, { branch, prefix, worktreePath, dryRun })
        : ops.remove(dir, worktreePath, { force, dryRun });
    } catch (err) {
      // One member's unexpected failure never stops the others
      run = { ok: false, code: 'MEMBER_FAILED', error: err.message };
    }
    if (!run.ok) return { ...base, status: 'failed', code: run.code, error: run.error };
    const extra = kind === 'create' ? { baseBranch: run.baseBranch, baseBranchSource: run.baseBranchSource, warnings: run.warnings.length ? run.warnings : undefined } : {};
    return { ...base, status: kind === 'create' ? 'created' : 'removed', worktreePath, ...extra };
  });
  return { ok: results.every((r) => r.status !== 'failed'), results };
}

function parseArgs(argv) {
  const o = { positional: [], json: false, dryRun: false, force: false, noPrefix: false, prefix: null, plan: null };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--json') o.json = true;
    else if (a === '--dry-run') o.dryRun = true;
    else if (a === '--force') o.force = true;
    else if (a === '--no-prefix') o.noPrefix = true;
    else if (a === '--prefix') o.prefix = argv[++i] || 'feat';
    else if (a === '--plan') o.plan = argv[++i] || null;
    else if (a.startsWith('--')) o.unknown = o.unknown || a;
    else o.positional.push(a);
  }
  return o;
}

function main(argv = process.argv.slice(2)) {
  const o = parseArgs(argv);
  const fail = (code, message) => {
    if (o.json) console.log(JSON.stringify({ success: false, error: { code, message } }, null, 2));
    else console.error(`Error [${code}]: ${message}`);
    process.exit(1);
  };
  if (o.unknown) fail('UNKNOWN_FLAG', `Unknown option ${o.unknown}`);
  const [kind, feature] = o.positional;
  if (kind !== 'create' && kind !== 'remove') {
    fail('UNKNOWN_COMMAND', 'Usage: node member-worktrees.cjs create|remove <feature> --plan <dir> [--prefix <type> | --no-prefix] [--force] [--dry-run] [--json]');
  }
  const top = spawnSync('git', ['rev-parse', '--show-toplevel'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
  if (top.status !== 0) fail('NOT_GIT_REPO', 'Not in a git repository');
  const root = top.stdout.trim();
  if (!fs.existsSync(path.join(root, MANIFEST_FILE))) fail('NOT_A_WORKSPACE', `${kind} runs at the root of a workspace (${MANIFEST_FILE})`);
  if (!feature || !o.plan) fail('MISSING_ARGS', `Usage: node member-worktrees.cjs ${kind} <feature> --plan <dir> [--prefix <type>] [--dry-run]`);
  const sanitized = sanitizeFeatureName(feature, o.noPrefix);
  if (!sanitized) fail('INVALID_FEATURE_NAME', 'Feature name became empty after sanitization');
  const prefix = o.noPrefix ? null : sanitizeBranchPrefix(o.prefix || 'feat');
  const r = runScope(kind, {
    root, plan: o.plan, prefix, branch: prefix ? `${prefix}/${sanitized}` : sanitized,
    worktreeName: flattenForDirectoryName(sanitized), force: o.force, dryRun: o.dryRun,
  });
  if (r.error) fail('SCOPE_FAILED', r.error);
  console.log(JSON.stringify({ success: r.ok, dryRun: o.dryRun || undefined, results: r.results }, null, 2));
  if (!r.ok) process.exit(1);
}

if (require.main === module) main();

module.exports = { runScope, worktreeBranchAt };

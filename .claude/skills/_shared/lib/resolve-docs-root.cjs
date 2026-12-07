'use strict';
/**
 * Resolve the project docs root for scripts that write or read docs.
 * The project is the nearest ancestor of `projectDir` (else $CLAUDE_PROJECT_DIR, else cwd) that holds a
 * `.claude/` directory (never $HOME), else the git top level, else `projectDir` itself.
 * Order: $ADF_DOCS_PATH (absolute, set by the session hook) only when $ADF_PROJECT_ROOT (absolute) is that
 * same project, so a value set for another project, a worktree or a workspace member with its own `.claude/`
 * is ignored -> `paths.docs` in <project>/.claude/config/adf-config.json (the docs-root rule in
 * hooks/lib/docs-layout.cjs) -> `docs`. Returns an absolute path. A plain subdirectory keeps the session path.
 * CLI: prints the docs root for the current directory.
 */
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawnSync } = require('child_process');
const { normalizeDocsRoot } = require('../../../hooks/lib/docs-layout.cjs');

const DEFAULT_DOCS = 'docs';

function configuredDocs(projectDir) {
  try {
    const raw = fs.readFileSync(path.join(projectDir, '.claude', 'config', 'adf-config.json'), 'utf8');
    return normalizeDocsRoot(JSON.parse(raw)?.paths?.docs);
  } catch (_) {
    return null;
  }
}

function real(p) {
  try {
    return fs.realpathSync(p);
  } catch (_) {
    return path.resolve(p);
  }
}

function isDir(p) {
  try {
    return fs.statSync(p).isDirectory();
  } catch (_) {
    return false;
  }
}

function nearestProjectRoot(start) {
  const home = real(os.homedir());
  let dir = start;
  for (;;) {
    if (real(dir) !== home && isDir(path.join(dir, '.claude'))) return dir;
    const parent = path.dirname(dir);
    if (parent === dir) break;
    dir = parent;
  }
  const git = spawnSync('git', ['rev-parse', '--show-toplevel'], { cwd: start, encoding: 'utf8' });
  const top = git.status === 0 ? git.stdout.trim() : '';
  return top ? path.resolve(top) : start;
}

function resolveDocsRoot(opts = {}) {
  const env = opts.env || process.env;
  const projectDir = path.resolve(opts.projectDir || env.CLAUDE_PROJECT_DIR || process.cwd());
  const root = nearestProjectRoot(projectDir);
  const fromEnv = env.ADF_DOCS_PATH;
  const sessionRoot = env.ADF_PROJECT_ROOT;
  if (typeof fromEnv === 'string' && path.isAbsolute(fromEnv)
    && typeof sessionRoot === 'string' && path.isAbsolute(sessionRoot)
    && real(sessionRoot) === real(root)) {
    return path.normalize(fromEnv);
  }
  return path.resolve(root, configuredDocs(root) || DEFAULT_DOCS);
}

if (require.main === module) console.log(resolveDocsRoot());

module.exports = { resolveDocsRoot };

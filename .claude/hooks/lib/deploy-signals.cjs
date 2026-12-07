'use strict';
/**
 * deploy-signals.cjs - Does this repo deploy anywhere? One bounded walk and a few safe-read helpers shared by
 * the /adf-docs deploy-docs script and the session notice, so both agree.
 *
 * Nothing here follows a symlink or reads past a fixed head: directory entries come from readdir (an lstat-style
 * view), only regular files are returned, and files are read with openSync/readSync into a fixed buffer.
 */

const fs = require('node:fs');
const path = require('node:path');

const SKIP_DIRS = new Set(['node_modules', '.git', 'vendor', 'dist', 'build', '.next', '.venv', 'plans', '.claude']);
const ENV_NAME_RE = /^[a-z0-9][a-z0-9._-]{0,62}$/;
const FILL_RE = /FILL:/;
const CONFIG_HEAD_BYTES = 64 * 1024;
const DOC_HEAD_BYTES = 16 * 1024;

const PLATFORM_FILES = /^(?:wrangler\.(?:toml|jsonc?)|vercel\.json|netlify\.toml|fly(?:\.[^/]+)?\.toml|render\.yaml|railway\.(?:json|toml)|Chart\.yaml|kustomization\.ya?ml)$/;
const PLATFORM_DIRS = new Set(['k8s', 'helm', 'charts']);
/** Environments of trusted-publishing workflows: they publish a package and deploy nothing. */
const PUBLISH_ENVIRONMENTS = new Set(['pypi', 'testpypi', 'npm', 'crates', 'rubygems', 'release']);

const clean = (v) => String(v).replace(/\s+#.*$/, '').trim().replace(/^(["'])(.*)\1$/, '$2').trim();

/** Environment names a workflow file asks for (`environment: x`, nested `name:`, inline `{ name: x }`), without package-publishing ones. */
function workflowEnvironments(text) {
  const found = [];
  const rows = text.split(/\r?\n/);
  rows.forEach((line, i) => {
    const m = line.match(/^(\s*)-?\s*environment:\s*(.*)$/);
    if (!m) return;
    let value = clean(m[2]);
    if (value === '') {
      const nested = rows.slice(i + 1, i + 4).map((r) => r.match(/^\s+name:\s*(.*)$/)).find(Boolean);
      value = nested ? clean(nested[1]) : '';
    } else if (value.startsWith('{')) {
      const inline = value.match(/name:\s*([^,}]+)/);
      value = inline ? clean(inline[1]) : '';
    }
    if (value && !PUBLISH_ENVIRONMENTS.has(value.toLowerCase())) found.push({ name: value });
  });
  return found;
}

/**
 * Regular files and directories below root, breadth first and sorted, within depth and entry limits.
 * Directories deeper than maxDepth (root is 0) are not read; every entry seen counts toward maxEntries.
 * @returns {{ files: string[], dirs: string[], entries: number, truncated: boolean }} posix paths relative to root
 */
function walkBounded(root, { maxDepth = 3, maxEntries = 2000 } = {}) {
  const out = { files: [], dirs: [], entries: 0, truncated: false };
  let level = [''];
  for (let depth = 0; depth <= maxDepth && level.length > 0; depth++) {
    const next = [];
    for (const rel of level) {
      let list;
      try { list = fs.readdirSync(path.join(root, rel), { withFileTypes: true }); } catch { continue; }
      list.sort((a, b) => (a.name < b.name ? -1 : a.name > b.name ? 1 : 0));
      for (const entry of list) {
        if (out.entries >= maxEntries) { out.truncated = true; return out; }
        out.entries++;
        const child = rel ? `${rel}/${entry.name}` : entry.name;
        if (entry.isDirectory()) {
          if (SKIP_DIRS.has(entry.name)) continue;
          out.dirs.push(child);
          next.push(child);
        } else if (entry.isFile()) {
          out.files.push(child);
        }
      }
    }
    level = next;
  }
  return out;
}

/** The first `bytes` bytes of a regular file as text, or null (missing, not a regular file, unreadable). */
function readHead(file, bytes = CONFIG_HEAD_BYTES) {
  let fd;
  try {
    if (!fs.lstatSync(file).isFile()) return null;
    fd = fs.openSync(file, 'r');
    const buf = Buffer.alloc(bytes);
    return buf.toString('utf8', 0, fs.readSync(fd, buf, 0, bytes, 0));
  } catch { return null; } finally {
    if (fd !== undefined) try { fs.closeSync(fd); } catch { /* already closed */ }
  }
}

/**
 * Path of `<docsDir>/conventions/deployment/<name>.md` for an environment name from repo files, or null when the
 * lowercased name fails the pattern or the path would leave that folder.
 */
function safeEnvPath(docsDir, name) {
  const lower = typeof name === 'string' ? name.toLowerCase() : '';
  if (!ENV_NAME_RE.test(lower)) return null;
  const base = path.resolve(docsDir, 'conventions', 'deployment');
  const target = path.resolve(base, `${lower}.md`);
  return path.dirname(target) === base ? target : null;
}

/** True for a real directory: a symlink to one is not followed. */
function isRealDir(dir) {
  try { return fs.lstatSync(dir).isDirectory(); } catch { return false; }
}

function herokuMarker(root, dirRel, files) {
  const at = (n) => (dirRel ? `${dirRel}/${n}` : n);
  if (files.has(at('heroku.yml'))) return true;
  if (!files.has(at('app.json'))) return false;
  try {
    const app = JSON.parse(readHead(path.join(root, at('app.json'))) || '');
    return Boolean(app && typeof app === 'object' && (app.buildpacks || app.heroku));
  } catch { return false; }
}

/**
 * Files and folders that mean "this repo deploys": platform config, a Procfile with a Heroku marker, chart and
 * kustomize files, k8s/helm/charts folders, and workflows with a deploy `environment:` (not a package-publishing one such as pypi or npm). A workflow's name alone is not a signal.
 * @param {string} root
 * @param {{ walk?: object }} [opts] reuse a walk already taken
 * @returns {{ found: boolean, files: string[] }}
 */
function hasDeploySignals(root, opts = {}) {
  const walk = opts.walk || walkBounded(root);
  const fileSet = new Set(walk.files);
  const files = [];
  for (const rel of walk.files) {
    const base = path.posix.basename(rel);
    const dir = path.posix.dirname(rel) === '.' ? '' : path.posix.dirname(rel);
    if (PLATFORM_FILES.test(base) || rel === '.vercel/project.json') files.push(rel);
    else if (base === 'Procfile' && herokuMarker(root, dir, fileSet)) files.push(rel);
    else if (/^\.github\/workflows\/[^/]+\.ya?ml$/.test(rel) && workflowEnvironments(readHead(path.join(root, rel)) || '').length > 0) files.push(rel);
  }
  for (const rel of walk.dirs) if (PLATFORM_DIRS.has(path.posix.basename(rel))) files.push(`${rel}/`);
  return { found: files.length > 0, files };
}

module.exports = { walkBounded, readHead, hasDeploySignals, workflowEnvironments, clean, isRealDir, safeEnvPath, ENV_NAME_RE, FILL_RE, CONFIG_HEAD_BYTES, DOC_HEAD_BYTES, SKIP_DIRS };

'use strict';
/**
 * deploy-environments.cjs - The deployment environments a repo's own files name.
 *
 * Line-based readers, one per format. Names come from untrusted repo files: each is lowercased and must pass the
 * environment-name pattern and resolve inside <docs>/conventions/deployment/, else it is listed as rejected and
 * never becomes a path. A `${{ ... }}` value is listed as dynamic. Detection is advisory; missing an exotic form is accepted.
 */

const path = require('node:path');
const { walkBounded, readHead, hasDeploySignals, safeEnvPath, workflowEnvironments, clean } = require('../../../../hooks/lib/deploy-signals.cjs');
const { loadSystemMap, componentForPath } = require('../../../../hooks/lib/system-map.cjs');

const GENERIC_DIRS = new Set(['k8s', 'kubernetes', 'helm', 'charts', 'deploy', 'deployment', 'infra', 'overlays', 'config']);
const EXPRESSION_RE = /\$\{\{.*?\}\}/;

const lines = (text) => text.split(/\r?\n/);
const names = (...list) => list.map((name) => ({ name }));

/** Remove // and block comments outside strings, then trailing commas. */
function stripJsonc(text) {
  let out = '';
  for (let i = 0, str = false; i < text.length; i++) {
    const c = text[i];
    if (str) { out += c; if (c === '\\') out += text[++i] || ''; else if (c === '"') str = false; continue; }
    if (c === '"') { str = true; out += c; } else if (c === '/' && text[i + 1] === '/') { while (i < text.length && text[i] !== '\n') i++; out += '\n'; } else if (c === '/' && text[i + 1] === '*') { i = text.indexOf('*/', i + 2); if (i < 0) break; i++; } else out += c;
  }
  return out.replace(/,(\s*[}\]])/g, '$1');
}

function wranglerJson(text) {
  try { return names('production', ...Object.keys(JSON.parse(stripJsonc(text)).env || {})); } catch { return names('production'); }
}

function tomlSections(text, prefix) {
  const found = [];
  for (const line of lines(text)) {
    const m = line.match(new RegExp(`^\\s*\\[\\[?${prefix}\\.("[^"]+"|'[^']+'|[^\\].]+)`));
    if (m && !found.some((f) => f.name === clean(m[1]))) found.push({ name: clean(m[1]) });
  }
  return found;
}

const PRODUCTION = () => names('production');
const stem = (re) => (base) => { const m = base.match(re); return m ? names(m[1]) : []; };

/** [matches(rel, base), kind, read(text, base, rel) -> [{ name }]] */
const READERS = [
  [(r, b) => b === 'wrangler.toml', 'wrangler', (t) => [{ name: 'production' }, ...tomlSections(t, 'env')]],
  [(r, b) => /^wrangler\.jsonc?$/.test(b), 'wrangler', (t) => wranglerJson(t)],
  [(r, b) => b === 'vercel.json' || r === '.vercel/project.json', 'vercel', () => names('preview', 'production')],
  [(r, b) => b === 'netlify.toml', 'netlify', (t) => [...names('production', 'deploy-preview'), ...tomlSections(t, 'context')]],
  [(r) => /^\.github\/workflows\/[^/]+\.ya?ml$/.test(r), 'workflow', (t) => workflowEnvironments(t)],
  [(r, b) => /^kustomization\.ya?ml$/.test(b) && /(^|\/)overlays\/[^/]+\/[^/]+$/.test(r), 'kustomize', (t, b, r) => names(r.split('/').slice(-2)[0])],
  [(r, b) => /^values-.+\.ya?ml$/.test(b), 'helm', (t, b) => stem(/^values-(.+)\.ya?ml$/)(b)],
  [(r, b) => /^(?:docker-compose[^/]*|compose)\.ya?ml$/.test(b) || b === '.env.example', 'compose', () => names('local')],
  [(r, b) => b === 'fly.toml', 'fly', PRODUCTION],
  [(r, b) => /^fly\..+\.toml$/.test(b), 'fly', (t, b) => stem(/^fly\.(.+)\.toml$/)(b)],
  [(r, b) => b === 'render.yaml', 'render', (t) => [{ name: 'production' }, ...(/^\s*previewsEnabled:\s*true/m.test(t) ? names('preview') : [])]],
  [(r, b) => /^railway\.(?:json|toml)$/.test(b), 'railway', PRODUCTION],
];

/** The folder a file belongs to: the nearest folder above it that is not a generic infra name, looking only above any hidden folder or kustomize overlays folder; '' for none. */
function guessComponent(rel) {
  const dirs = path.posix.dirname(rel).split('/').filter((d) => d !== '.');
  const stops = ['overlays', ...dirs.filter((d) => d.startsWith('.'))].map((d) => dirs.indexOf(d)).filter((i) => i >= 0);
  const own = stops.length ? dirs.slice(0, Math.min(...stops)) : dirs;
  for (let i = own.length - 1; i >= 0; i--) if (!GENERIC_DIRS.has(own[i].toLowerCase())) return own[i].toLowerCase();
  return '';
}

/**
 * @param {string} root project root
 * @param {{ docsDir: string, docsRel?: string, env?: object }} opts docsDir is the absolute docs root
 * @returns {{ environments: object[], dynamic: object[], rejected: object[], signals: string[], required: boolean }} required: deploy signals exist, so deployment docs are needed; `local` alone does not make them so
 */
function detectEnvironments(root, opts) {
  const walk = walkBounded(root);
  const signals = hasDeploySignals(root, { walk });
  const { map } = loadSystemMap(root, opts.docsRel || path.relative(root, opts.docsDir) || 'docs');
  const procfiles = new Set(signals.files);
  const byName = new Map();
  const dynamic = [];
  const rejected = [];

  const add = (rawName, rel, kind, component) => {
    if (EXPRESSION_RE.test(rawName)) { dynamic.push({ file: rel, expression: String(rawName).slice(0, 80) }); return; }
    const full = component ? `${component}-${rawName}` : rawName;
    const lower = full.toLowerCase();
    if (!safeEnvPath(opts.docsDir, lower)) { rejected.push({ file: rel, raw: String(rawName).slice(0, 80) }); return; }
    const entry = byName.get(lower) || { name: lower, ...(component ? { component } : {}), sources: [] };
    if (!entry.sources.some((s) => s.file === rel && s.kind === kind)) entry.sources.push({ file: rel, kind });
    byName.set(lower, entry);
  };

  for (const rel of walk.files) {
    const base = path.posix.basename(rel);
    const procfile = base === 'Procfile' && procfiles.has(rel);
    const reader = procfile ? [null, 'procfile', PRODUCTION] : READERS.find(([matches]) => matches(rel, base));
    if (!reader) continue;
    const text = readHead(path.join(root, rel)) || '';
    const mapped = map && componentForPath(map, path.posix.dirname(rel));
    const component = mapped ? String(mapped.name).toLowerCase() : guessComponent(rel);
    for (const { name } of reader[2](text, base, rel)) add(name, rel, reader[1], component);
  }
  return { environments: [...byName.values()].sort((a, b) => a.name.localeCompare(b.name)), dynamic, rejected, signals: signals.files, required: signals.found };
}

module.exports = { detectEnvironments, stripJsonc };

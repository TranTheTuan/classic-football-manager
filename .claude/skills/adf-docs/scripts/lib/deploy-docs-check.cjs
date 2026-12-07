'use strict';
/**
 * deploy-docs-check.cjs - Checks <docs>/conventions/deployment.md and deployment/<env>.md.
 *
 * Secret findings are listed first and never carry the value, only file:line and the rule. Files are read with
 * a fixed head (16 KB), so a huge file cannot stall the check.
 */

const fs = require('node:fs');
const path = require('node:path');
const { readHead, hasDeploySignals, isRealDir, safeEnvPath, FILL_RE, DOC_HEAD_BYTES } = require('../../../../hooks/lib/deploy-signals.cjs');
const { parseFrontmatter } = require('../../../../hooks/lib/front-matter.cjs');
const { scanFileContent, ALLOW_MARKER } = require('../../../../hooks/lib/commit-secret-scanner.cjs');

const REMOTE_HEADINGS = ['Purpose and data', 'Access', 'Deploy', 'Config and secrets', 'Database and migrations', 'Verify', 'Rollback', 'Logs and monitoring', 'Guardrails'];
const LOCAL_HEADINGS = ['Prerequisites', 'Setup', 'Run and test', 'Seed data', 'Common problems'];

const KEYWORDS = '(?:SECRET|TOKEN|PASS|PWD|KEY|DSN|CREDENTIAL)';
// name (optionally in backticks or quotes), then `=`, `:` or whitespace, then one value token
const NAME_VALUE = new RegExp(`(?:^|[^A-Za-z0-9_])[\`"']?([A-Za-z0-9_]*${KEYWORDS}[A-Za-z0-9_]*)[\`"']?(?:\\s*[=:]\\s*|(\\s+))([^\\s|]+)`, 'gi');
const SECRET_NAME_CELL = new RegExp(`^\`?[A-Za-z0-9_]*${KEYWORDS}[A-Za-z0-9_]*\`?$`, 'i');
const URL_PASSWORD = /[a-z][a-z0-9+.-]*:\/\/[^\s/:@]+:([^\s/@]+)@/gi;
const PATTERN_RULES = [['JWT', /eyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\./], ['Stripe key', /\b[sr]k_(?:live|test)_/]];
const PLACEHOLDER_RE = /^(?:FILL:.*|<.*>|\*{3,}|x{3,}|\.{3}|…|changeme|change-me|\$\{?\w.*|\{\{.*\}\}|(?:op|vault|ssm|arn|secret):.*)$/i;
const PLAIN_WORD_MAX = 16;

function cleanValue(raw) {
  return raw.trim().replace(/[`|]+$/g, '').replace(/^`+|`+$/g, '').trim();
}

/**
 * True when a value reads like a secret: one token of 6+ characters that is not a placeholder or a store reference.
 * A plain word (letters, `_.-`) is exempt when unquoted and either hyphenated or at most 16 letters; a quoted word is not.
 */
function looksLikeSecretValue(raw) {
  const unticked = cleanValue(raw);
  const quoted = /^["']/.test(unticked);
  const value = unticked.replace(/^["']+|["',;]+$/g, '').trim();
  if (value === '' || /\s/.test(value) || value.length < 6 || PLACEHOLDER_RE.test(value)) return false;
  if (!/^[A-Za-z][A-Za-z_.-]*$/.test(value)) return true;
  return quoted || (/^[A-Za-z]+$/.test(value) && value.length > PLAIN_WORD_MAX);
}

function secretRuleFor(line) {
  for (const [rule, re] of PATTERN_RULES) if (re.test(line)) return rule;
  for (const m of line.matchAll(URL_PASSWORD)) if (!PLACEHOLDER_RE.test(cleanValue(m[1]))) return 'password inside a URL';
  for (const m of line.matchAll(NAME_VALUE)) {
    // Name and value split by whitespace only: prose like "the token rotation" must not match, so ask for a long mixed value
    if (m[2] !== undefined) {
      const value = cleanValue(m[3]).replace(/^["']+|["',;]+$/g, '');
      if (value.length < 12 || !/\d/.test(value) || !/^[A-Z0-9_]+$/.test(m[1]) && !m[1].includes('_')) continue;
    }
    if (looksLikeSecretValue(m[3])) return 'secret-looking name with a value';
  }
  if (line.trim().startsWith('|')) {
    const cells = line.split('|').slice(1, -1).map((c) => c.trim());
    for (let i = 0; i < cells.length - 1; i++) if (SECRET_NAME_CELL.test(cells[i]) && looksLikeSecretValue(cells[i + 1])) return 'secret-looking name with a value';
  }
  return null;
}

function scanSecrets(file, text) {
  const found = scanFileContent(file, text);
  text.split('\n').forEach((line, i) => {
    if (line.includes(ALLOW_MARKER) || found.some((f) => f.line === i + 1)) return;
    const rule = secretRuleFor(line);
    if (rule) found.push({ file, line: i + 1, rule });
  });
  return found.sort((a, b) => a.line - b.line);
}

const cellsOf = (line) => line.trim().replace(/^\||\|$/g, '').split('|').map((c) => c.trim());

/**
 * Environment file names listed in the index table, or null when the index has no Environments table. The name is the
 * stem of the File column's link (`deployment/web-production.md`); without a link it is the Environment column, prefixed
 * with the Component column when there is one (`<component>-<env>`).
 */
function tableEnvironments(text) {
  const rows = text.split('\n');
  const start = rows.findIndex((l) => /^##\s+Environments\s*$/.test(l));
  if (start < 0) return null;
  const table = [];
  for (const line of rows.slice(start + 1)) {
    if (/^##\s/.test(line)) break;
    if (line.trim().startsWith('|')) table.push(line);
  }
  if (table.length < 2 || !/^\|[\s:|-]+\|?\s*$/.test(table[1])) return null;
  const head = cellsOf(table[0]).map((h) => h.toLowerCase());
  const col = (name) => head.indexOf(name);
  const envCol = Math.max(col('environment'), 0);
  const fileCol = col('file');
  const componentCol = col('component');
  const unwrap = (c) => c.replace(/^`|`$/g, '');
  return table.slice(2).map((line) => {
    const cells = cellsOf(line);
    const link = fileCol >= 0 && cells[fileCol] ? /\(([^)\s]*\.md)\)/.exec(cells[fileCol]) : null;
    if (link) return path.posix.basename(link[1]).slice(0, -3);
    const env = unwrap(cells[envCol] || '');
    const component = componentCol >= 0 ? unwrap(cells[componentCol] || '') : '';
    return component && env && !env.toLowerCase().startsWith(`${component.toLowerCase()}-`) ? `${component}-${env}` : env;
  }).filter(Boolean);
}

function checkHeadings(text, required, rel, errors) {
  const found = [...text.matchAll(/^##\s+(.+?)\s*$/gm)].map((m) => m[1]);
  let at = -1;
  for (const heading of required) {
    const index = found.indexOf(heading);
    if (index < 0) errors.push(`${rel}: heading "${heading}" is missing`);
    else if (index < at) errors.push(`${rel}: heading "${heading}" is out of order`);
    else at = index;
  }
}

function checkEnvFile(name, text, rel, errors) {
  const fm = parseFrontmatter(text);
  const local = name === 'local' || name.endsWith('-local');
  if (!fm.description) errors.push(`${rel}: front matter "description" is missing`);
  if (fm.environment !== name) errors.push(`${rel}: front matter "environment" must be "${name}"`);
  if (!local && !fm.url) errors.push(`${rel}: front matter "url" is missing (a URL or per-deploy)`);
  const date = fm.last_verified;
  if (typeof date !== 'string' || (!FILL_RE.test(date) && date !== 'never' && !/^\d{4}-\d{2}-\d{2}$/.test(date))) errors.push(`${rel}: "last_verified" must be YYYY-MM-DD or never`);
  checkHeadings(text, local ? LOCAL_HEADINGS : REMOTE_HEADINGS, rel, errors);
}

const MIGRATE = 'The index has no Environments table: migrate to the per-environment layout (add the table from .claude/templates/docs/conventions/deployment.md and one deployment/<env>.md per environment, then run check again).';

/**
 * @param {{ docsDir: string, root: string }} opts absolute docs root and project root
 * @returns {{ needed: boolean, errors: string[], warnings: string[], secrets: object[] }}
 */
function checkDeploymentDocs({ docsDir, root }) {
  const result = { needed: true, errors: [], warnings: [], secrets: [] };
  const conv = path.join(docsDir, 'conventions');
  const indexPath = path.join(conv, 'deployment.md');
  const index = readHead(indexPath, DOC_HEAD_BYTES);
  if (index === null) {
    if (hasDeploySignals(root).found) result.errors.push('conventions/deployment.md is missing, but the repo has deploy signals');
    else result.needed = false;
    return result;
  }
  const texts = new Map([['conventions/deployment.md', index]]);
  const listed = tableEnvironments(index);
  if (listed === null) result.warnings.push(MIGRATE);
  let present = [];
  const envDir = path.join(conv, 'deployment');
  // A symlinked folder is not followed: it could point outside the repo
  try { present = !isRealDir(envDir) ? [] : fs.readdirSync(envDir, { withFileTypes: true }).filter((e) => e.isFile() && e.name.endsWith('.md')).map((e) => e.name.slice(0, -3)).sort(); } catch { /* no folder */ }
  for (const name of listed || []) {
    const file = safeEnvPath(docsDir, name);
    if (!file) { result.errors.push(`conventions/deployment.md: environment "${name.slice(0, 40)}" is not a valid file name`); continue; }
    const text = present.includes(name.toLowerCase()) ? readHead(file, DOC_HEAD_BYTES) : null;
    if (text === null) result.errors.push(`conventions/deployment/${name.toLowerCase()}.md is listed in the index but missing`);
    else { texts.set(`conventions/deployment/${name.toLowerCase()}.md`, text); checkEnvFile(name.toLowerCase(), text, `conventions/deployment/${name.toLowerCase()}.md`, result.errors); }
  }
  for (const name of present) {
    const rel = `conventions/deployment/${name}.md`;
    if (listed && !listed.map((n) => n.toLowerCase()).includes(name)) result.errors.push(`${rel} is not in the index table`);
    if (!texts.has(rel)) texts.set(rel, readHead(path.join(conv, 'deployment', `${name}.md`), DOC_HEAD_BYTES) || '');
  }
  for (const [rel, text] of texts) {
    const lines = text.split('\n').flatMap((l, i) => (FILL_RE.test(l) ? [i + 1] : []));
    if (lines.length > 0) result.errors.push(`${rel}: ${lines.length} FILL: placeholder(s) left, first at line ${lines[0]}`);
    result.secrets.push(...scanSecrets(rel, text));
  }
  return result;
}

module.exports = { checkDeploymentDocs, REMOTE_HEADINGS, LOCAL_HEADINGS, tableEnvironments, looksLikeSecretValue };

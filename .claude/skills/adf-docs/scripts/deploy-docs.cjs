#!/usr/bin/env node
'use strict';

// Lists the deployment environments a repo has (detect) and checks its deployment docs (check).
// Exit codes: 0 clean or warnings only, 1 errors, 2 usage, 3 a secret finding (wins over 1).

const fs = require('node:fs');
const path = require('node:path');
const { resolveDocsRoot } = require('../../_shared/lib/resolve-docs-root.cjs');
const { detectEnvironments } = require('./lib/deploy-environments.cjs');
const { checkDeploymentDocs } = require('./lib/deploy-docs-check.cjs');

const USAGE = `Usage: deploy-docs.cjs detect [--root <dir>] [--json]
       deploy-docs.cjs check [--root <dir>] [--docs <dir>] [--json]

detect  environments named by CI, platform and container files (names are validated; odd ones are listed as rejected)
check   deployment docs: index table, per-environment files, headings, front matter, FILL: left, secrets`;

function parseArgs(argv) {
  const args = { command: argv[0], json: false, root: null, docs: null };
  for (let i = 1; i < argv.length; i++) {
    if (argv[i] === '--json') args.json = true;
    else if (argv[i] === '--root' || argv[i] === '--docs') {
      if (!argv[i + 1]) return null;
      args[argv[i].slice(2)] = argv[++i];
    } else return null;
  }
  return ['detect', 'check'].includes(args.command) ? args : null;
}

function isDir(dir) {
  try { return fs.statSync(dir).isDirectory(); } catch { return false; }
}

function main(argv, out = console, env = process.env) {
  const args = parseArgs(argv);
  if (!args) { out.error(USAGE); return 2; }
  const root = path.resolve(args.root || env.CLAUDE_PROJECT_DIR || process.cwd());
  const missing = [root, args.command === 'check' && args.docs ? path.resolve(args.docs) : null].find((d) => d && !isDir(d));
  if (missing) { out.error(`Not a directory: ${missing}`); return 2; }
  const docsDir = args.docs ? path.resolve(args.docs) : resolveDocsRoot({ projectDir: root, env });

  if (args.command === 'detect') {
    const result = detectEnvironments(root, { docsDir });
    if (args.json) out.log(JSON.stringify(result, null, 2));
    else {
      // Repo-supplied strings are printed JSON-quoted, which escapes control characters
      out.log(`Environments: ${result.environments.map((e) => e.name).join(', ') || 'none'}`);
      out.log(`Deployment docs required: ${result.required ? 'yes' : 'no (no deploy signals)'}`);
      for (const d of result.dynamic) out.log(`dynamic: ${JSON.stringify(d.file)}: ${JSON.stringify(d.expression)}`);
      for (const r of result.rejected) out.log(`rejected: ${JSON.stringify(r.file)}: ${JSON.stringify(r.raw)}`);
    }
    return 0;
  }

  const result = checkDeploymentDocs({ docsDir, root });
  const code = result.secrets.length > 0 ? 3 : result.errors.length > 0 ? 1 : 0;
  if (args.json) out.log(JSON.stringify({ ...result, exit: code }, null, 2));
  else if (!result.needed) out.log('no deployment docs needed');
  else {
    for (const s of result.secrets) out.log(`SECRET ${s.file}:${s.line} ${s.rule} (value not shown; move it to the secret store and rotate it)`);
    for (const e of result.errors) out.log(`error: ${e}`);
    for (const w of result.warnings) out.log(`warning: ${w}`);
    if (code === 0) out.log('deployment docs ok');
  }
  return code;
}

if (require.main === module) process.exitCode = main(process.argv.slice(2));

module.exports = { main, parseArgs };

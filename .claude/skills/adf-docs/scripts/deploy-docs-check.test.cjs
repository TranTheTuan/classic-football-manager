'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { checkDeploymentDocs, REMOTE_HEADINGS, LOCAL_HEADINGS } = require('./lib/deploy-docs-check.cjs');
const { main } = require('./deploy-docs.cjs');

const TEMPLATES = path.join(__dirname, '..', '..', '..', 'templates', 'docs', 'conventions');
const headingsOf = (file) => [...fs.readFileSync(file, 'utf8').matchAll(/^##\s+(.+?)\s*$/gm)].map((m) => m[1]);

function tmp(t) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-deploy-check-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  return dir;
}

/** A project whose docs hold the seeded templates; `fill` answers every placeholder and leaves the template's own prose alone. */
function seeded(t, { fill = false } = {}) {
  const root = tmp(t);
  const conv = path.join(root, 'docs', 'conventions');
  fs.mkdirSync(path.join(conv, 'deployment'), { recursive: true });
  const put = (rel) => {
    let text = fs.readFileSync(path.join(TEMPLATES, rel), 'utf8');
    if (fill) text = text.replace(/"FILL: date[^"]*"/, '2026-11-25').replace(/"FILL: staging URL[^"]*"/, 'per-deploy').replace(/"FILL: production URL[^"]*"/, 'https://example.dev').replace(/(?<!`)FILL:[^|\n]*/g, 'answered');
    fs.writeFileSync(path.join(conv, rel), text);
  };
  for (const rel of ['deployment.md', 'deployment/local.md', 'deployment/staging.md', 'deployment/production.md']) put(rel);
  return { root, docsDir: path.join(root, 'docs'), env: (name) => path.join(conv, 'deployment', `${name}.md`), index: path.join(conv, 'deployment.md') };
}

const check = (p) => checkDeploymentDocs({ docsDir: p.docsDir, root: p.root });
const edit = (file, fn) => fs.writeFileSync(file, fn(fs.readFileSync(file, 'utf8')));

function run(p, extra = [], env = {}) {
  const lines = [];
  const code = main(['check', '--root', p.root, ...extra], { log: (m) => lines.push(m), error: (m) => lines.push(m) }, env);
  return { code, text: lines.join('\n') };
}

describe('heading lists match the seeded templates', () => {
  it('remote and local', () => {
    assert.deepEqual(REMOTE_HEADINGS, headingsOf(path.join(TEMPLATES, 'deployment', 'staging.md')));
    assert.deepEqual(REMOTE_HEADINGS, headingsOf(path.join(TEMPLATES, 'deployment', 'production.md')));
    assert.deepEqual(LOCAL_HEADINGS, headingsOf(path.join(TEMPLATES, 'deployment', 'local.md')));
  });
});

describe('check', () => {
  it('fails the unfilled templates with FILL: errors in every file', (t) => {
    const result = check(seeded(t));
    assert.equal(result.errors.filter((e) => /FILL: placeholder/.test(e)).length, 4);
  });

  it('passes a filled set, including url: per-deploy and last_verified: never', (t) => {
    const p = seeded(t, { fill: true });
    edit(p.env('local'), (s) => s.replace(/last_verified: .*/, 'last_verified: never'));
    const result = check(p);
    assert.deepEqual(result, { needed: true, errors: [], warnings: [], secrets: [] });
    assert.equal(run(p).code, 0);
  });

  it('passes the shipped templates once only their placeholders are filled, prose kept', (t) => {
    const p = seeded(t, { fill: true });
    assert.match(fs.readFileSync(p.index, 'utf8'), /Read this file, then only the target environment's file\./);
    assert.deepEqual(check(p).errors, []);
  });

  it('reads a monorepo index with a Component column and component-env files', (t) => {
    const p = seeded(t, { fill: true });
    const row = (c, e) => `| ${c} | ${e} | [${c}-${e}.md](deployment/${c}-${e}.md) | https://x.dev | manual | ci | nobody |`;
    fs.writeFileSync(p.index, `---\ndescription: d\n---\n\n# Deployment\n\n## Environments\n\n| Component | Environment | File | URL | Trigger | Deploys via | Approves |\n|---|---|---|---|---|---|---|\n${row('web', 'production')}\n${row('api', 'staging')}\n`);
    for (const [name, env] of [['web-production', 'production'], ['api-staging', 'staging']]) {
      fs.writeFileSync(p.env(name), fs.readFileSync(p.env(env), 'utf8').replace(`environment: ${env}`, `environment: ${name}`));
    }
    for (const env of ['local', 'staging', 'production']) fs.rmSync(p.env(env));
    assert.deepEqual(check(p).errors, []);
    fs.rmSync(p.env('api-staging'));
    assert.match(check(p).errors.join('\n'), /api-staging\.md is listed in the index but missing/);
  });

  it('builds the file name from Component and Environment when the table has no File link', (t) => {
    const p = seeded(t, { fill: true });
    fs.writeFileSync(p.index, '---\ndescription: d\n---\n\n## Environments\n\n| Component | Environment |\n|---|---|\n| web | production |\n| web | web-staging |\n');
    const errors = check(p).errors.join('\n');
    assert.match(errors, /web-production\.md is listed in the index but missing/);
    assert.match(errors, /web-staging\.md is listed in the index but missing/);
  });

  it('does not follow a symlinked deployment folder', (t) => {
    const p = seeded(t, { fill: true });
    const outside = tmp(t);
    fs.cpSync(path.join(p.docsDir, 'conventions', 'deployment'), outside, { recursive: true });
    fs.rmSync(path.join(p.docsDir, 'conventions', 'deployment'), { recursive: true });
    fs.symlinkSync(outside, path.join(p.docsDir, 'conventions', 'deployment'));
    const errors = check(p).errors.join('\n');
    assert.match(errors, /staging\.md is listed in the index but missing/);
  });

  it('reports a listed file that is missing and a file the index does not list', (t) => {
    const p = seeded(t, { fill: true });
    fs.rmSync(p.env('staging'));
    fs.writeFileSync(p.env('preview'), '---\ndescription: d\nenvironment: preview\nurl: x\nlast_verified: never\n---\n');
    const errors = check(p).errors.join('\n');
    assert.match(errors, /staging\.md is listed in the index but missing/);
    assert.match(errors, /preview\.md is not in the index table/);
  });

  it('reports a heading out of order and a missing heading', (t) => {
    const p = seeded(t, { fill: true });
    edit(p.env('staging'), (s) => s.replace('## Access', '## TEMP').replace('## Deploy', '## Access').replace('## TEMP', '## Deploy').replace('## Rollback\n', ''));
    const errors = check(p).errors.join('\n');
    assert.match(errors, /staging\.md: heading "Deploy" is out of order/);
    assert.match(errors, /heading "Rollback" is missing/);
  });

  it('reports an environment mismatch, a bad date and a missing url on a remote environment', (t) => {
    const p = seeded(t, { fill: true });
    edit(p.env('production'), (s) => s.replace('environment: production', 'environment: prod').replace(/last_verified: .*/, 'last_verified: 25/11/2026').replace(/url: .*\n/, ''));
    const errors = check(p).errors.join('\n');
    assert.match(errors, /"environment" must be "production"/);
    assert.match(errors, /"last_verified" must be YYYY-MM-DD or never/);
    assert.match(errors, /"url" is missing/);
  });

  it('warns, with exit 0, about an index that has no Environments table', (t) => {
    const p = seeded(t, { fill: true });
    fs.rmSync(path.join(p.docsDir, 'conventions', 'deployment'), { recursive: true });
    fs.writeFileSync(p.index, '---\ndescription: d\n---\n\n# Deployment\n\nWe deploy with a script.\n');
    const result = check(p);
    assert.deepEqual(result.errors, []);
    assert.match(result.warnings[0], /migrate to the per-environment layout/);
    assert.equal(run(p).code, 0);
  });

  it('needs nothing when there is no index and no deploy signal, and errors when there is a signal', (t) => {
    const root = tmp(t);
    fs.mkdirSync(path.join(root, 'docs'));
    assert.equal(run({ root }).text, 'no deployment docs needed');
    fs.writeFileSync(path.join(root, 'fly.toml'), '');
    assert.equal(run({ root }).code, 1);
  });

  it('rejects an index row whose name is not a file name', (t) => {
    const p = seeded(t, { fill: true });
    edit(p.index, (s) => s.replace('| staging | [staging.md](deployment/staging.md) |', '| ../../x | none |'));
    assert.match(check(p).errors.join('\n'), /not a valid file name/);
  });
});

describe('secrets', () => {
  const leaks = {
    'backticked name with a backticked value': '- `API_KEY` = `a1b2c3d4e5f6`',
    'quoted letters-only value': 'export SESSION_SECRET="lettersonly"',
    'password inside a database URL': 'DATABASE_URL=postgres://admin:hunter2pass@db.internal:5432/app',
    'password inside a URL under a plain name': 'Connect with mongodb+srv://svc:s3cretpw@cluster0.example.net/app',
    'lowercase name': 'api_token: ab12cd34ef56',
    'name and value split by a space': 'AWS_SECRET_ACCESS_KEY wJalrXUtnFEMI7K7MDENGbPxRfiCY',
    'JSON style': '"client_secret": "ab12cd34ef56gh78"',
    'test key': 'STRIPE_SECRET_KEY=sk_test_abc123',
    'DSN with credentials': 'DATABASE_DSN: postgres://u:p@h/db',
    'JWT in a table cell': '| TOKEN | eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.sig |',
    'value in a name cell row': '| API_TOKEN | abc123def456 |',
  };
  for (const [label, line] of Object.entries(leaks)) {
    it(`exit 3 for ${label} and the value is never printed`, (t) => {
      const p = seeded(t, { fill: true });
      edit(p.env('staging'), (s) => `${s}\n${line}\n`);
      const { code, text } = run(p);
      assert.equal(code, 3);
      assert.match(text, /^SECRET conventions\/deployment\/staging\.md:\d+ /m);
      for (const part of line.split(/[=:| ]+/).filter((x) => x.length > 8)) assert.ok(!text.includes(part), `printed ${part}`);
    });
  }

  it('wins over other errors', (t) => {
    const p = seeded(t);
    edit(p.env('staging'), (s) => `${s}\nSTRIPE_SECRET_KEY=sk_test_abc123\n`);
    assert.equal(run(p).code, 3);
  });

  it('allows names, placeholders and store references', (t) => {
    const p = seeded(t, { fill: true });
    edit(p.env('staging'), (s) => `${s}\nSTRIPE_SECRET_KEY: Vercel project env\nAPI_TOKEN=<token>\nDB_PASSWORD: \${DB_PASSWORD}\nSIGNING_KEY: changeme\nAUTH_TOKEN: doppler\nSESSION_SECRET: see-vault\nDATABASE_URL=postgres://user:\${DB_PASSWORD}@host/db\nDATABASE_URL=postgres://user:<password>@host/db\nRotate the token every 90 days; the key is in the vault.\nconfig \`TOKEN\` required\n| API_KEY | Vercel |\n`);
    assert.deepEqual(check(p).secrets, []);
  });
});

describe('docs root', () => {
  it('follows paths.docs in the config', (t) => {
    const p = seeded(t, { fill: true });
    fs.renameSync(p.docsDir, path.join(p.root, 'handbook'));
    fs.mkdirSync(path.join(p.root, '.claude', 'config'), { recursive: true });
    fs.writeFileSync(path.join(p.root, '.claude', 'config', 'adf-config.json'), '{"paths":{"docs":"handbook"}}');
    assert.equal(run(p).text, 'deployment docs ok');
  });

  it('honours --docs and the session ADF_DOCS_PATH', (t) => {
    const p = seeded(t, { fill: true });
    assert.equal(run(p, ['--docs', p.docsDir]).code, 0);
    assert.equal(run(p, [], { ADF_PROJECT_ROOT: p.root, ADF_DOCS_PATH: p.docsDir }).text, 'deployment docs ok');
  });

  it('ignores an ADF_DOCS_PATH set for another project', (t) => {
    const p = seeded(t, { fill: true });
    const elsewhere = tmp(t);
    assert.equal(run({ root: elsewhere }, [], { ADF_PROJECT_ROOT: p.root, ADF_DOCS_PATH: p.docsDir }).text, 'no deployment docs needed');
  });
});

describe('usage', () => {
  it('exits 2 for an unknown command or option', () => {
    const quiet = { log() {}, error() {} };
    assert.equal(main(['nope'], quiet), 2);
    assert.equal(main(['check', '--bogus'], quiet), 2);
    assert.equal(main(['check', '--docs'], quiet), 2);
  });
});

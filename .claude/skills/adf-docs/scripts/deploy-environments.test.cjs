'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { detectEnvironments, stripJsonc } = require('./lib/deploy-environments.cjs');
const { main } = require('./deploy-docs.cjs');

function project(t, files) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'adf-deploy-env-'));
  t.after(() => fs.rmSync(root, { recursive: true, force: true }));
  for (const [rel, content] of Object.entries(files)) {
    fs.mkdirSync(path.join(root, path.dirname(rel)), { recursive: true });
    fs.writeFileSync(path.join(root, rel), content);
  }
  return root;
}

const detect = (root) => detectEnvironments(root, { docsDir: path.join(root, 'docs') });
const names = (result) => result.environments.map((e) => e.name);

describe('detectEnvironments by format', () => {
  const cases = {
    'wrangler.toml': [{ 'wrangler.toml': 'name = "x"\n[env.staging]\nname = "x-s"\n[env.staging.vars]\nA = "1"\n' }, ['production', 'staging']],
    'wrangler.jsonc': [{ 'wrangler.jsonc': '{ // c\n "name": "https://x.dev", /* b */ "env": { "qa": {}, }, }' }, ['production', 'qa']],
    'vercel.json': [{ 'vercel.json': '{}' }, ['preview', 'production']],
    '.vercel/project.json': [{ '.vercel/project.json': '{}' }, ['preview', 'production']],
    'netlify.toml': [{ 'netlify.toml': '[context.branch-deploy]\ncommand = "x"\n' }, ['branch-deploy', 'deploy-preview', 'production']],
    'workflow string': [{ '.github/workflows/d.yml': 'jobs:\n  a:\n    environment: staging # note\n' }, ['staging']],
    'workflow name': [{ '.github/workflows/d.yaml': 'jobs:\n  a:\n    environment:\n      name: "prod"\n      url: x\n' }, ['prod']],
    'workflow inline': [{ '.github/workflows/d.yml': 'jobs:\n  a:\n    environment: { name: qa, url: x }\n' }, ['qa']],
    kustomize: [{ 'k8s/overlays/prod/kustomization.yaml': '', 'k8s/overlays/dev/kustomization.yml': '' }, ['dev', 'prod']],
    helm: [{ 'helm/values-staging.yaml': '', 'helm/values.yaml': '' }, ['staging']],
    compose: [{ 'docker-compose.dev.yml': '' }, ['local']],
    '.env.example': [{ '.env.example': 'A=\n' }, ['local']],
    fly: [{ 'fly.toml': '', 'fly.staging.toml': '' }, ['production', 'staging']],
    'render preview': [{ 'render.yaml': 'previewsEnabled: true\n' }, ['preview', 'production']],
    'render plain': [{ 'render.yaml': 'services: []\n' }, ['production']],
    railway: [{ 'railway.toml': '' }, ['production']],
    heroku: [{ Procfile: 'web: x', 'heroku.yml': 'build: {}' }, ['production']],
  };
  for (const [label, [files, expected]] of Object.entries(cases)) {
    it(label, (t) => assert.deepEqual(names(detect(project(t, files))), expected));
  }

  it('records the source file and kind', (t) => {
    const env = detect(project(t, { 'fly.toml': '' })).environments[0];
    assert.deepEqual(env.sources, [{ file: 'fly.toml', kind: 'fly' }]);
  });

  it('ignores a Procfile without a Heroku marker and a library workflow', (t) => {
    const result = detect(project(t, { Procfile: 'web: x', '.github/workflows/publish.yml': 'on: push\n' }));
    assert.deepEqual(result.environments, []);
  });
});

describe('component naming', () => {
  it('prefixes the folder that holds the file in a monorepo', (t) => {
    const result = detect(project(t, { 'apps/web/vercel.json': '{}' }));
    assert.deepEqual(names(result), ['web-preview', 'web-production']);
    assert.equal(result.environments[0].component, 'web');
  });

  it('uses the system map component when there is one', (t) => {
    const map = { version: 1, components: [{ name: 'storefront', path: 'apps/web', role: 'frontend' }], contracts: [] };
    const root = project(t, { 'apps/web/vercel.json': '{}', 'docs/architecture/system-map.json': JSON.stringify(map) });
    assert.deepEqual(names(detect(root)), ['storefront-preview', 'storefront-production']);
  });

  it('does not take a component from CI or infra folders', (t) => {
    const result = detect(project(t, { '.github/workflows/d.yml': 'environment: production\n', 'k8s/overlays/prod/kustomization.yaml': '' }));
    assert.deepEqual(names(result), ['prod', 'production']);
  });
});

describe('untrusted names', () => {
  it('lowercases a GitHub environment name', (t) => {
    assert.deepEqual(names(detect(project(t, { '.github/workflows/d.yml': 'environment: Production\n' }))), ['production']);
  });

  it('lists an expression as dynamic and not as an environment', (t) => {
    const result = detect(project(t, { '.github/workflows/d.yml': 'environment: ${{ inputs.env }}\n' }));
    assert.deepEqual(result.environments, []);
    assert.deepEqual(result.dynamic, [{ file: '.github/workflows/d.yml', expression: '${{ inputs.env }}' }]);
  });

  it('rejects names that are not file names and never turns them into a path', (t) => {
    const result = detect(project(t, { '.github/workflows/d.yml': 'a:\n  environment: ../../.claude/rules/x\nb:\n  environment: "`id`"\n' }));
    assert.deepEqual(result.environments, []);
    assert.deepEqual(result.rejected.map((r) => r.raw), ['../../.claude/rules/x', '`id`']);
  });
});

describe('required and workflow forms', () => {
  it('requires deployment docs only when deploy signals exist; local stays listed', (t) => {
    const local = detect(project(t, { '.env.example': 'A=\n', 'docker-compose.yml': '' }));
    assert.deepEqual(names(local), ['local']);
    assert.equal(local.required, false);
    const deploys = detect(project(t, { '.env.example': 'A=\n', 'fly.toml': '' }));
    assert.equal(deploys.required, true);
    assert.deepEqual(names(deploys), ['local', 'production']);
  });

  it('does not count a package-publishing environment as a deploy', (t) => {
    for (const env of ['pypi', 'NPM', 'testpypi', 'crates', 'rubygems', 'release']) {
      const result = detect(project(t, { '.github/workflows/p.yml': `jobs:\n  a:\n    environment: ${env}\n` }));
      assert.deepEqual(result.signals, [], env);
      assert.deepEqual(result.environments, [], env);
      assert.equal(result.required, false, env);
    }
    const mixed = detect(project(t, { '.github/workflows/p.yml': 'jobs:\n  a:\n    environment: pypi\n  b:\n    environment: production\n' }));
    assert.deepEqual(names(mixed), ['production']);
    assert.equal(mixed.required, true);
  });

  it('prints repo-supplied strings without control characters in text mode', (t) => {
    const root = project(t, { '.github/workflows/d.yml': 'environment: ${{ inputs.env }}\x1b[31mINJECTED\n' });
    const lines = [];
    main(['detect', '--root', root], { log: (m) => lines.push(m), error: (m) => lines.push(m) }, {});
    const text = lines.join('\n');
    assert.match(text, /dynamic: /);
    assert.doesNotMatch(text, /[\x00-\x08\x0b-\x1f\x7f]/);
  });
});

describe('walk limits', () => {
  it('skips junk folders', (t) => {
    const root = project(t, { 'node_modules/p/vercel.json': '{}', 'plans/x/fly.toml': '', '.claude/templates/render.yaml': '' });
    assert.deepEqual(detect(root).environments, []);
  });

  it('reports signals alongside environments', (t) => {
    assert.deepEqual(detect(project(t, { 'fly.toml': '' })).signals, ['fly.toml']);
  });
});

describe('stripJsonc', () => {
  it('keeps comment-like text inside strings', () => {
    assert.deepEqual(JSON.parse(stripJsonc('{"u": "http://x/*y*/", // c\n "a": [1,],}')), { u: 'http://x/*y*/', a: [1] });
  });
});

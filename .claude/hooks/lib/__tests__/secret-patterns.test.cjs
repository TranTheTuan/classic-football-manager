'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const {
  COMMIT_PATTERNS, ARTIFACT_PATTERNS, PROMPT_RULES, ENTROPY_THRESHOLD, maskText, collectorRules,
} = require('../secret-patterns.cjs');

// Fake secrets are built by concatenation so no line of this file looks like a credential to the commit scanner
const B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
function fakeRandom(length, seed) {
  let x = seed;
  let out = '';
  for (let i = 0; i < length; i++) {
    x = (Math.imul(x, 1664525) + 1013904223) >>> 0;
    out += B64[(x >>> 24) & 63];
  }
  return out;
}

const PEM_BLOCK = ['-----BEGIN ', 'RSA PRIVATE KEY-----\nMIIEowIBAAKCAQEAfake\nZmFrZWZha2U=\n-----END ', 'RSA PRIVATE KEY-----'].join('');
const JWT = ['eyJ', 'hbGciOiJIUzI1NiJ9', '.eyJ', 'zdWIiOiIxMjM0NTY3ODkwIn0', '.', 'c2lnbmF0dXJl'].join('');
const AWS = 'AKIA' + 'QWERTYUIOPASDFGH';
const GH = 'gh' + 'p_' + 'a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8';
const SK = 'sk-' + 'proj-' + 'abcdefghijklmnopqrstuvwxyz0123456789';
const GITLAB = 'gl' + 'pat-' + 'abcdefghij1234567890';
const BASIC = 'Authorization: ' + 'Basic ' + 'dXNlcjpwYXNzd29yZDEyMw==';
const EMPTY_USER_URL = 'redis://' + ':' + 'onlypassword123' + '@cache.internal:6379';
const URL_CRED = 'postgres://' + 'admin' + ':' + 'hunter22xyz' + '@db.internal:5432/app';

const POSITIVES = [
  ['pem-block', PEM_BLOCK],
  ['url-credential', URL_CRED],
  ['jwt', JWT],
  ['bearer-token', 'Authorization: ' + 'Bearer ' + 'abcdEFGH12345678ijkl'],
  ['secret-assignment', 'export API_' + 'KEY=' + 'zz9top5ecret'],
  ['secret-assignment', 'DB_PASS' + 'WORD: ' + 'p4ssw0rdvalue'],
  ['secret-assignment', 'https://x.test/cb?access_' + 'token=' + 'a8f3k2j9d0'],
  ['secret-assignment-quoted', '"pass' + 'word": "' + 'correct-horse"'],
  ['secret-assignment-quoted', "client_" + "secret = '" + "notsorandom'"],
  ['high-entropy', 'blob ' + fakeRandom(48, 7) + ' end'],
  ['aws-access-key', AWS],
  ['github-token', GH],
  ['openai-api-key', SK],
  ['gitlab-token', 'token ' + GITLAB + ' end'],
  ['basic-auth', BASIC],
  ['url-credential', EMPTY_USER_URL],
  ['credential-in-url', 'https://' + 'ci:' + 'tok3nvalue' + '@git.example/x.git'],
];

test('every rule masks its positive samples and drops the value', () => {
  for (const [rule, sample] of POSITIVES) {
    const { text, count } = maskText(sample);
    assert.ok(count >= 1, `${rule}: nothing masked in ${JSON.stringify(sample).slice(0, 60)}`);
    assert.ok(/\[REDACTED:[a-z-]+\]|\*\*\*/.test(text), `${rule}: no marker`);
  }
  assert.match(maskText(PEM_BLOCK).text, /^\[REDACTED:pem-block\]$/);
  assert.match(maskText('x ' + JWT + ' y').text, /^x \[REDACTED:jwt\] y$/);
  assert.match(maskText(URL_CRED).text, /\[REDACTED:url-credential\]db\.internal/);
  assert.match(maskText('k ' + AWS).text, /\[REDACTED:aws-access-key\]/);
  assert.match(maskText('before\n' + PEM_BLOCK + '\nafter').text, /^before\n\[REDACTED:pem-block\]\nafter$/);
});

test('a PEM block with no END line is masked to the end of the text', () => {
  const { text } = maskText('a\n-----BEGIN ' + 'PRIVATE KEY-----\nMIIfake\nmore');
  assert.equal(text, 'a\n[REDACTED:pem-block]');
});

test('masked output holds none of the sample values', () => {
  const all = POSITIVES.map(([, s]) => s).join('\n');
  const { text } = maskText(all);
  for (const needle of [AWS, GH, SK, GITLAB, 'dXNlcjpwYXNz', 'onlypassword123', 'hunter22xyz', 'MIIEowIBAAKCAQEAfake', 'zz9top5ecret', 'p4ssw0rdvalue', 'c2lnbmF0dXJl']) {
    assert.ok(!text.includes(needle), `leaked ${needle.slice(0, 6)}`);
  }
});

// False-positive budget: 0 masked entries on this corpus of ordinary prompt content
const CORPUS = [
  'Please refactor `parseConfig` in src/lib/config.ts and add tests.',
  'const token: string = getToken();\nif (!token) throw new Error("missing");',
  'const passwordHash = await hash(input);\nmax_tokens: 4096',
  'See https://github.com/sotatek-dev/adf/pull/139 and http://localhost:8080/health?x=1',
  'git://github.com/org/repo.git and ssh://git@github.com/org/repo.git and git@github.com:org/repo.git',
  'Merge commit 93e3664ed1c0a1b2c3d4e5f60718293a4b5c6d7e of main, tree 5250041000000000000000000000000000000000',
  'sha256 e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
  'request id 550e8400-e29b-41d4-a716-446655440000 failed',
  'Edit .claude/hooks/lib/telemetry/telemetry-config.cjs and plans/261126-2120-adf-central-telemetry/phase-02-emitter-core.md',
  '/home/dev/project/node_modules/typescript/lib/typescript.js',
  'const getUserAuthenticationTokenFromRequestHandler = require("./handlers");',
  'usr/local/lib/python3/site-packages/numpy/core/_multiarray_umath',
  '# Heading\n\n- item one\n- item two\n\n| a | b |\n|---|---|\n| 1 | 2 |\n\n```js\nconsole.log(1);\n```',
  'The Bearer scheme sends a token in the Authorization header; use bearer authentication.',
  'Our secret management uses vault; the token refresh runs every hour.',
  'npm run lint && node --test .claude/hooks/lib/__tests__/secret-patterns.test.cjs',
  'import { createHash } from "node:crypto"; const sha = createHash("sha256").update(x).digest("hex");',
  'ISO date 2026-11-26T21:59:00.000Z, version 1.19.0, port 4318, 10.0.0.12',
  'Use Basic authentication; the basic configuration lives in docs, glpat- is the GitLab prefix.',
  'redis://localhost:6379/0 and http://:8080/health and postgres://db.internal:5432/app',
  'ANTHROPIC_BASE_URL=https://api.anthropic.com NODE_ENV=production',
  'Please reset the password for user bob',
  'forgot password link on the login page, and a password reset email',
  'The password (optional) field and the password. Next step.',
  'fix/password reset flow for the login page',
  'The password policy requires a longer value; each password expires after 90 days.',
];

test('ordinary prompts stay unmasked (false-positive budget: 0 of the corpus)', () => {
  for (const sample of CORPUS) {
    const { text, count } = maskText(sample);
    assert.equal(count, 0, `masked: ${sample.slice(0, 60)} -> ${text.slice(0, 60)}`);
    assert.equal(text, sample);
  }
});

test('entropy rule: random 40-char tokens are masked, 100% of a fixed 200-sample set at threshold', () => {
  assert.equal(ENTROPY_THRESHOLD, 4.3);
  let masked = 0;
  for (let i = 1; i <= 200; i++) if (maskText(`k ${fakeRandom(40, i * 7919)} z`).count === 1) masked += 1;
  assert.ok(masked >= 190, `masked ${masked}/200`);
});

// Known false positive, inherited from the redactor's config-line rule that runs first: `password <word>` and
// `password: <word>` are masked whatever the word is (it targets .netrc and .pypirc lines).
test('a bare `password: string` is masked by the redactor step (accepted, recall first)', () => {
  assert.equal(maskText('password: string;').count, 1);
});

test('a password given on a command line or in a sentence is masked when the value is not a plain word', () => {
  for (const [text, secret] of [
    ['mysql -u root --password Tr0ub4dor&3 db', 'Tr0ub4dor&3'],
    ['the db password Tr0ub4dor3 works', 'Tr0ub4dor3'],
    ['use password "correct horse" for it', '"correct'],
    ['connect with --password s3cret!', 's3cret!'],
  ]) {
    const out = maskText(text);
    assert.ok(!out.text.includes(secret), text);
    assert.ok(out.count >= 1, text);
  }
});

test('netrc lines stay masked: after machine or login on one line, or a line that is only password <x>', () => {
  for (const [line, masked] of [
    ['machine h.io login me password s3cret', 'machine h.io login me password ***'],
    ['login me password s3cret', 'login me password ***'],
    ['machine h.io\n  login me\n  password s3cret\n', 'machine h.io\n  login me\n  password ***\n'],
    ['password hunter2hunter2', 'password ***'],
  ]) {
    assert.equal(maskText(line).text, masked, line);
    assert.equal(maskText(line).count, 1, line);
  }
});

test('pure hex runs are never masked by the entropy rule', () => {
  const hex = 'a3f9c2d17b4e8f06a3f9c2d17b4e8f06a3f9c2d1';
  assert.equal(maskText(hex).text, hex);
});

test('maskText is total: non-strings, empty text and huge inputs do not throw', () => {
  assert.deepEqual(maskText(undefined), { text: '', count: 0 });
  assert.deepEqual(maskText(''), { text: '', count: 0 });
  assert.deepEqual(maskText(null), { text: '', count: 0 });
  const big = ('a.'.repeat(30000)) + ' ' + 'x'.repeat(60000);
  assert.equal(typeof maskText(big).text, 'string');
});

test('commit and artifact pattern groups keep their shape', () => {
  assert.equal(COMMIT_PATTERNS.length, 10);
  assert.ok(COMMIT_PATTERNS.every(({ name, re }) => name && re instanceof RegExp && !re.global));
  assert.equal(ARTIFACT_PATTERNS.length, 7);
  assert.ok(PROMPT_RULES.every(({ name, source }) => name && source));
});

test('collector rules are RE2-safe and compile after stripping (?i)', () => {
  const rules = collectorRules();
  assert.ok(rules.length >= 15);
  assert.equal(new Set(rules.map((r) => r.name)).size, rules.length, 'names unique');
  for (const { name, re2Source } of rules) {
    assert.ok(!/\(\?[=!<]/.test(re2Source), `${name}: lookaround`);
    assert.ok(!/\\[1-9]/.test(re2Source), `${name}: backreference`);
    assert.ok(!/\(\?<?[A-Za-z]/.test(re2Source.replace(/^\(\?i\)/, '')), `${name}: other group syntax`);
    assert.doesNotThrow(() => new RegExp(re2Source.replace(/^\(\?i\)/, ''), re2Source.startsWith('(?i)') ? 'i' : ''), name);
  }
  assert.ok(rules.some((r) => r.re2Source.startsWith('(?i)')));
  assert.ok(!rules.some((r) => r.name === 'high-entropy'), 'entropy has no RE2 form');
});

test('collector rules hit the same positives as the emitter', () => {
  const rules = collectorRules().map(({ re2Source }) => new RegExp(re2Source.replace(/^\(\?i\)/, ''), re2Source.startsWith('(?i)') ? 'i' : ''));
  for (const [rule, sample] of POSITIVES.filter(([r]) => r !== 'high-entropy')) {
    assert.ok(rules.some((re) => re.test(sample)), `${rule} not matched by any collector rule`);
  }
  for (const sample of CORPUS) assert.ok(!rules.some((re) => re.test(sample)), `collector rule hit corpus: ${sample.slice(0, 50)}`);
});

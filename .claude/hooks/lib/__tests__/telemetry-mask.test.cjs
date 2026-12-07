'use strict';

const { describe, it, mock } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { maskAttrs, truncateUtf8, MAX_TEXT_BYTES } = require('../telemetry/telemetry-mask.cjs');
const { redactText } = require('../manifest-credential-redactor.cjs');
const { maskText } = require('../secret-patterns.cjs');

const GH = 'ghp_' + 'a1B2c3D4e5F6g7H8i9J0k1L2m3N4o5P6q7R8'; // adf-allow-secret
const JWT = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dBjftJeZ4CVPmB92K27uhbUJU1p1r_wW1gFWFOEjXk'; // adf-allow-secret

describe('telemetry-mask', () => {
  it('masks every string attribute, nested and in arrays', () => {
    const { obj, count } = maskAttrs({
      text: `use ${GH} here`,
      branch: `fix/${GH}`,
      slash_command: `/x password=hunter2hunter2`,
      pr_links: ['https://u' + ':p4ss@github.com/a/b/pull/1'],
      nested: { rule: `Bearer ${JWT}` },
      length: 5,
    });
    const out = JSON.stringify(obj);
    for (const secret of [GH, 'hunter2hunter2', 'p4ss@', JWT]) assert.ok(!out.includes(secret), secret);
    assert.ok(count >= 5, String(count));
    assert.strictEqual(obj.length, 5);
  });

  it('keeps long structured identifiers whole: PR links and branch names are not free text', () => {
    const link = 'https://github.com/acme/payments_service_backend_v2/pull/1234';
    const branch = 'feature/JIRA1234_add_user_authentication_flow';
    const { obj, count } = maskAttrs({ pr_links: [link], branch, text: 'see them', description: 'short' });
    assert.deepStrictEqual([obj.pr_links, obj.branch, count], [[link], branch, 0]);
  });

  it('still masks a high-entropy run in free text keys, and a real token inside a structured value', () => {
    const random = 'Zk3Qp9Xw2Lm8Vb7Nc4Rt6Yh1Js5Df0Ga2Kq8Wz'; // adf-allow-secret
    const { obj } = maskAttrs({ text: `key ${random} end`, description: random, branch: `fix/${GH}`, pr_links: [`https://github.com/a/b/pull/1?t=${GH}`] });
    const out = JSON.stringify(obj);
    for (const secret of [random, GH]) assert.ok(!out.includes(secret), secret);
  });

  it('masks a credential url', () => {
    const { obj } = maskAttrs({ text: 'clone postgres://admin:s3cretpw@db.example:5432/app now' });
    assert.ok(!obj.text.includes('s3cretpw'));
  });

  it('keeps id-like fields verbatim', () => {
    const attrs = { head_sha: 'a94a8fe5ccb19ba61c4c0873d391e987982fbbd3', usage: [{ message_id: 'msg_01XFDUDYJgAACzvnptvVoYELabcdef0123456789', model: 'claude-sonnet-4-5' }] };
    assert.deepStrictEqual(maskAttrs(attrs).obj, attrs);
  });

  it('keeps join ids verbatim, Bedrock and Vertex tool ids too', () => {
    const bdrk = 'toolu_bdrk_01Xy7Gk3mN9pQ2rS8tV4wZ6a';
    const attrs = {
      agent_tool_use_id: bdrk,
      prompt_id: 'toolu_vrtx_01Kd8Hj2mP5qR9sT3vW6xY1z',
      skill_starts: [{ id: bdrk }, { id: '3f2b8c1e-9a4d-4e7f-b2c6-1d5e8f9a0b3c' }],
    };
    assert.deepStrictEqual(maskAttrs(attrs).obj, attrs);
  });

  it('still masks a bare id that is not a tool_use id or uuid', () => {
    const { obj } = maskAttrs({ skill_starts: [{ id: GH }] });
    assert.ok(!JSON.stringify(obj).includes(GH));
  });

  it('truncates multi-byte text at 64 KB without splitting a character', () => {
    const text = 'é'.repeat(MAX_TEXT_BYTES); // 2 bytes each
    const { obj, truncated } = maskAttrs({ text });
    assert.strictEqual(truncated, true);
    assert.ok(Buffer.byteLength(obj.text) <= MAX_TEXT_BYTES);
    assert.ok(!obj.text.includes('�'));
    assert.strictEqual(Buffer.byteLength(obj.text), MAX_TEXT_BYTES);
  });

  it('truncateUtf8 backs up over a partial character', () => {
    const cut = truncateUtf8('a€€', 5); // a(1) €(3) → 4 bytes; next € would end at 7
    assert.deepStrictEqual(cut, { text: 'a€', truncated: true });
    assert.deepStrictEqual(truncateUtf8('abc', 10), { text: 'abc', truncated: false });
  });

  it('masks before cutting, so a secret at the boundary never stays half visible', () => {
    const { obj } = maskAttrs({ text: `${'x '.repeat(MAX_TEXT_BYTES / 2 - 10)}${GH}` });
    assert.ok(!obj.text.includes('ghp_'));
  });

  it('hands the masking rules at most the cap plus a margin, however long the input', () => {
    const patterns = require('../secret-patterns.cjs');
    const seen = [];
    const real = patterns.maskText;
    const spy = mock.method(patterns, 'maskText', (text) => { seen.push(Buffer.byteLength(text)); return real(text); });
    const maskPath = require.resolve('../telemetry/telemetry-mask.cjs');
    const cached = require.cache[maskPath];
    delete require.cache[maskPath];
    try {
      const fresh = require('../telemetry/telemetry-mask.cjs');
      const small = fresh.maskAttrs({ text: 'token='.repeat(1000) });
      const huge = fresh.maskAttrs({ text: 'token='.repeat(200000), other: 'x'.repeat(500000) });
      assert.ok(Math.max(...seen) <= MAX_TEXT_BYTES + 4096, `rules saw ${Math.max(...seen)} bytes`);
      assert.strictEqual(small.truncated, false);
      assert.strictEqual(huge.truncated, true, 'the flag survives masking that shrinks the text');
      assert.ok(Buffer.byteLength(huge.obj.text) <= MAX_TEXT_BYTES);
    } finally {
      spy.mock.restore();
      require.cache[maskPath] = cached;
    }
  });

  describe('a secret broken by the input cut', () => {
    const LIMIT = MAX_TEXT_BYTES + 4096; // the input is cut here before masking
    // Built at run time, so the source never holds a whole key block (the commit secret scanner would refuse it)
    const KEY_LABEL = ['RSA', 'PRIVATE', 'KEY'].join(' ');
    const pem = (bytes) => `-----BEGIN ${KEY_LABEL}-----\n${'A'.repeat(bytes)}\n-----END ${KEY_LABEL}-----\n`;
    // Deterministic generator, so a failing case can be rebuilt
    const rng = (seed) => () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 2 ** 32; };
    const ALPHABET = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    const body = (next, n) => Array.from({ length: n }, () => ALPHABET[Math.floor(next() * ALPHABET.length)]).join('');
    // The token that starts `offset` bytes before the cut, after a block the masking shrinks by about `shrink` bytes
    const build = (shrink, offset, token) => {
      const head = pem(shrink);
      return head + ' '.repeat(LIMIT - head.length - offset) + token + ' tail';
    };

    it('does not emit the fragment when an earlier mask shrinks the text back under the cap', () => {
      const secret = 'ghp_' + 'Q1w2E3r4T5y6U7i8O9p0'.repeat(3);
      const { obj, truncated } = maskAttrs({ text: build(10000, 30, secret) });
      assert.strictEqual(truncated, true);
      assert.ok(!obj.text.includes('ghp_'), 'no part of the token');
      assert.ok(!obj.text.includes('Q1w2E3r4T5'), 'no part of the token body');
    });

    it('never emits a token or a piece of one, whatever the shrink and the position', () => {
      const next = rng(20240607);
      for (const shrink of [0, 800, 5000, 10000, 30000, 60000]) {
        for (const offset of [200, 90, 66, 40, 20, 1, -1000, -4096 + 70, -4096 + 20, -4096 - 20]) {
          const token = `ghp_${body(next, 40)}`;
          const { obj } = maskAttrs({ text: build(shrink, offset, token) });
          for (let i = 0; i + 10 <= token.length; i += 3) {
            assert.ok(!obj.text.includes(token.slice(i, i + 10)), `shrink ${shrink} offset ${offset}: piece ${i} of the token`);
          }
          assert.ok(Buffer.byteLength(obj.text) <= MAX_TEXT_BYTES);
        }
      }
    });

    it('keeps an ordinary text whole up to the cap when nothing shrinks', () => {
      const { obj, truncated } = maskAttrs({ text: 'word '.repeat(MAX_TEXT_BYTES) });
      assert.strictEqual(truncated, true);
      assert.strictEqual(Buffer.byteLength(obj.text), MAX_TEXT_BYTES);
    });
  });

  it('tolerates non-object input', () => assert.deepStrictEqual(maskAttrs(null), { obj: {}, count: 0, truncated: false }));

  // Rows: input, the redactor's output (`masked`), the telemetry mask's output when it differs (`mask`), and `gap` for a
  // secret that stays visible on purpose.
  describe('password masking table', () => {
    const rows = JSON.parse(fs.readFileSync(path.join(__dirname, 'fixtures', 'password-masking-cases.json'), 'utf8'));
    it('has prose and secrets in English, Vietnamese and Japanese', () => {
      assert.ok(rows.length >= 40);
      for (const lang of ['en', 'vi', 'ja']) {
        assert.ok(rows.some((r) => r.group === `prose-${lang}`), `prose row in ${lang}`);
        assert.ok(rows.some((r) => r.group === `secret-${lang}` && !r.gap), `masked secret row in ${lang}`);
      }
    });
    // Time grows with the input: 4x the input must cost well under 16x (a quadratic rule would). Best of three runs per size.
    const bestMs = (text) => {
      let best = Infinity;
      for (let i = 0; i < 3; i += 1) {
        const start = process.hrtime.bigint();
        maskText(text);
        best = Math.min(best, Number(process.hrtime.bigint() - start) / 1e6);
      }
      return best;
    };
    for (const unit of ['password="a"', 'token=a', 'password="', "api_key='", 'PGPASSWORD=a', 'password:\\"', '{\\"api_key\\":\\"', 'password: |\n  x\n', 'curl -u "a:', 'curl -u "a:b" ', "curl -u 'a:b' ", 'curl -ua:b ']) {
      it(`scans ${JSON.stringify(unit)} repeated in linear time`, () => {
        maskText(unit.repeat(2000));
        const small = bestMs(unit.repeat(8000));
        const large = bestMs(unit.repeat(32000));
        assert.ok(large < small * 8, `4x input took ${(large / small).toFixed(1)}x (${small.toFixed(1)} ms -> ${large.toFixed(1)} ms)`);
      });
    }
    for (const row of rows) {
      it(`${row.group}: ${JSON.stringify(row.input)} (${row.reason})`, () => {
        assert.strictEqual(redactText(row.input, { configLines: true }).text, row.masked, 'redactor');
        const viaMask = maskAttrs({ text: row.input });
        assert.strictEqual(viaMask.obj.text, row.mask ?? row.masked, 'telemetry mask');
        assert.strictEqual(viaMask.count > 0, viaMask.obj.text !== row.input, 'count follows the change');
        if (row.gap) assert.strictEqual(row.masked, row.input, 'a gap row keeps its text');
      });
    }
  });
});

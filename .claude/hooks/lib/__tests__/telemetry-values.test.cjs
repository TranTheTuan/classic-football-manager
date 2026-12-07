'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert');
const { PROMPT_ID, str } = require('../telemetry-values.cjs');

describe('telemetry values', () => {
  it('a prompt id is 1-64 word characters or dashes', () => {
    for (const ok of ['a', '5861c26e-f70c-4e68-b15b-f8114a07ee2a', 'x'.repeat(64)]) assert.ok(PROMPT_ID.test(ok), ok);
    for (const bad of ['', 'x'.repeat(65), 'not an id; drop', 'a/b']) assert.ok(!PROMPT_ID.test(bad), bad);
  });

  it('str keeps only non-empty strings', () => {
    assert.deepStrictEqual([str('a'), str(''), str(7), str(null), str(undefined)], ['a', null, null, null, null]);
  });
});

#!/usr/bin/env node

/**
 * Tests for fetch-docs.js
 */

const { buildContext7Url, getUrlVariations, libraryFromQuery, searchedUrls, resolveVersion, pickSearchHit } = require('../fetch-docs');

// Test counter
let passed = 0;
let failed = 0;

function assert(condition, message) {
  if (condition) {
    console.log(`✓ ${message}`);
    passed++;
  } else {
    console.error(`✗ ${message}`);
    failed++;
  }
}

function assertEqual(actual, expected, message) {
  if (actual === expected) {
    console.log(`✓ ${message}`);
    passed++;
  } else {
    console.error(`✗ ${message}`);
    console.error(`  Expected: ${expected}`);
    console.error(`  Actual: ${actual}`);
    failed++;
  }
}

console.log('Running fetch-docs.js tests...\n');

// Test buildContext7Url
console.log('## Testing buildContext7Url()');

assertEqual(
  buildContext7Url('vercel/next.js'),
  'https://context7.com/vercel/next.js/llms.txt',
  'Build URL for GitHub repo'
);

assertEqual(
  buildContext7Url('vercel/next.js', 'cache'),
  'https://context7.com/vercel/next.js/llms.txt?topic=cache',
  'Build URL with topic parameter'
);

assertEqual(
  buildContext7Url('shadcn-ui/ui', 'date'),
  'https://context7.com/shadcn-ui/ui/llms.txt?topic=date',
  'Build URL for shadcn with topic'
);

// Test getUrlVariations
console.log('\n## Testing libraryFromQuery()');
assertEqual(libraryFromQuery('docs for better-auth'), 'better-auth', 'Should read "docs for X"');
assertEqual(libraryFromQuery('next.js documentation'), 'next.js', 'Should read "X documentation"');
assertEqual(libraryFromQuery('better-auth'), 'better-auth', 'Should take a bare library name');
assertEqual(libraryFromQuery('tanstack/router'), 'tanstack/router', 'Should take a bare org/repo');
assertEqual(libraryFromQuery('how do I sign in'), null, 'Should return null for a sentence that names no library');

console.log('\n## Testing searchedUrls() and pickSearchHit()');
const zod = { id: '/colinhacks/zod', versions: ['v3.24.2', 'v4.6.7'] };
assertEqual(searchedUrls(zod, null, 'v4.6.7')[0], 'https://context7.com/colinhacks/zod/v4.6.7/llms.txt', 'Should put the given version first');
assertEqual(searchedUrls(zod, null, null).length, 1, 'Should use only the latest docs without a version');
const zodVersions = ['v3.24.2', 'v4.0.1', 'v4.3.6', 'v4.6.7', 'v3.25.76'];
assertEqual(resolveVersion(zodVersions, '4.6.7').version, 'v4.6.7', 'Should match an exact version');
assertEqual(resolveVersion(zodVersions, '4.6.7').exact, true, 'Should mark an exact match');
assertEqual(resolveVersion(zodVersions, '^4.1.0').version, 'v4.6.7', 'Should read a range and pick the newest same-major version');
assertEqual(resolveVersion(zodVersions, '4.1.12').exact, false, 'Should mark a same-major fallback as not exact');
assertEqual(resolveVersion(zodVersions, '3.0.0').version, 'v3.25.76', 'Should compare versions numerically, not as text');
assertEqual(resolveVersion(zodVersions, '9.0.0'), null, 'Should return null when no version shares the major');
assertEqual(resolveVersion(zodVersions, 'latest'), null, 'Should return null for a tag that is not a version');
assertEqual(searchedUrls(zod, 'refine')[0], 'https://context7.com/colinhacks/zod/llms.txt?topic=refine', 'Should keep the topic');
assertEqual(pickSearchHit([{ id: '/other/thing', title: 'Thing' }, { id: '/colinhacks/zod', title: 'Zod' }], 'zod').id, '/colinhacks/zod', 'Should skip results that do not name the library');
assertEqual(pickSearchHit([{ id: '/other/thing', title: 'Thing' }], 'nonexistent-lib'), null, 'Should return null when no result names the library');
assertEqual(pickSearchHit([{ id: '/ged/ruby-pg', title: 'pg' }, { id: '/brianc/node-postgres', title: 'node-postgres' }], 'pg'), null, 'Should refuse a title-only or partial name match');
assertEqual(pickSearchHit([{ id: '/vercel/next.js', title: 'Next.js' }], 'nextjs').id, '/vercel/next.js', 'Should ignore punctuation when matching');
assertEqual(pickSearchHit([{ id: '/a/zod', stars: 3 }, { id: '/colinhacks/zod', stars: 37520 }], 'zod').id, '/colinhacks/zod', 'Should prefer the most-starred exact match');

console.log('\n## Testing getUrlVariations()');

async function testUrlVariations() {
  const urls1 = await getUrlVariations('next.js', 'cache');
  assert(urls1.length >= 2, 'Returns multiple URL variations with topic');
  assert(urls1[0].includes('?topic=cache'), 'First URL has topic parameter');
  assert(!urls1[1].includes('?topic='), 'Second URL has no topic parameter');

  const urls2 = await getUrlVariations('shadcn/ui');
  assert(urls2.length >= 1, 'Returns URL variations without topic');
  assert(!urls2[0].includes('?topic='), 'URL has no topic parameter');

  const urls3 = await getUrlVariations('astro', 'routing');
  assert(urls3.length >= 2, 'Returns variations for known library');
  assertEqual(urls3[0], 'https://context7.com/withastro/astro/llms.txt?topic=routing', 'Maps Astro correctly');
}

testUrlVariations().then(() => {
  // Summary
  console.log('\n## Test Summary');
  console.log(`Passed: ${passed}`);
  console.log(`Failed: ${failed}`);
  console.log(`Total: ${passed + failed}`);

  process.exit(failed > 0 ? 1 : 0);
});

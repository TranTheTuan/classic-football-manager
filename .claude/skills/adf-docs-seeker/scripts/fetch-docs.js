#!/usr/bin/env node

/**
 * Documentation Fetcher Script
 * Fetches documentation from context7.com with topic support and fallback chain
 */

const https = require('https');
const { loadEnv } = require('./utils/env-loader');
const { detectTopic } = require('./detect-topic');

// Load environment
const env = loadEnv();
const DEBUG = env.DEBUG === 'true';
const API_KEY = env.CONTEXT7_API_KEY;
const REQUEST_TIMEOUT_MS = 15000;

/**
 * Make HTTPS GET request
 * @param {string} url - URL to fetch
 * @returns {Promise<string>} Response body
 */
function httpsGet(url) {
  return new Promise((resolve, reject) => {
    const options = {
      headers: API_KEY ? { 'Authorization': `Bearer ${API_KEY}` } : {},
    };

    const req = https.get(url, options, (res) => {
      let data = '';

      res.on('data', (chunk) => {
        data += chunk;
      });

      res.on('end', () => {
        if (res.statusCode === 200) {
          resolve(data);
        } else if (res.statusCode === 404) {
          resolve(null);
        } else {
          reject(new Error(`HTTP ${res.statusCode}: ${data}`));
        }
      });
    });
    req.on('error', reject);
    req.setTimeout(REQUEST_TIMEOUT_MS, () => req.destroy(new Error(`timed out after ${REQUEST_TIMEOUT_MS} ms`)));
  });
}

/**
 * Construct context7.com URL
 * @param {string} library - Library name (e.g., "next.js", "shadcn/ui")
 * @param {string} topic - Optional topic keyword
 * @returns {string} context7.com URL
 */
function buildContext7Url(library, topic = null) {
  // Determine if GitHub repo or website
  let basePath;

  if (library.includes('/')) {
    // GitHub repo format: org/repo
    const [org, repo] = library.split('/');
    basePath = `${org}/${repo}`;
  } else {
    // Try common patterns
    const normalized = library.toLowerCase().replace(/[^a-z0-9-]/g, '');
    basePath = `websites/${normalized}`;
  }

  const baseUrl = `https://context7.com/${basePath}/llms.txt`;

  if (topic) {
    return `${baseUrl}?topic=${encodeURIComponent(topic)}`;
  }

  return baseUrl;
}

/**
 * Try multiple URL variations for a library
 * @param {string} library - Library name
 * @param {string} topic - Optional topic
 * @returns {Promise<Array>} Array of URLs to try
 */
async function getUrlVariations(library, topic = null) {
  const urls = [];

  // Known repo mappings
  const knownRepos = {
    'next.js': 'vercel/next.js',
    'nextjs': 'vercel/next.js',
    'remix': 'remix-run/remix',
    'astro': 'withastro/astro',
    'shadcn': 'shadcn-ui/ui',
    'shadcn/ui': 'shadcn-ui/ui',
    'better-auth': 'better-auth/better-auth',
  };

  const normalized = library.toLowerCase();
  const repo = knownRepos[normalized] || library;

  // Primary: Try with topic if available
  if (topic) {
    urls.push(buildContext7Url(repo, topic));
  }

  // Fallback: Try without topic
  urls.push(buildContext7Url(repo));

  return urls;
}

/**
 * Library named by a general query: "docs for X", "X documentation", or a bare name such as "better-auth" or "tanstack/router".
 * @param {string} query - User query
 * @returns {string|null} Library name, or null when the query names none
 */
function libraryFromQuery(query) {
  const q = query.trim();
  const named = q.match(/(?:documentation|docs|guide) (?:for |of )?(\S.*)$/i) || q.match(/^(\S+) (?:documentation|docs|guide)$/i);
  if (named) return named[1].trim();
  if (/^[\w.@-]+(?:\/[\w.-]+)?$/.test(q)) return q;
  return null;
}

/**
 * Fetch documentation from context7.com
 * @param {string} query - User query
 * @returns {Promise<Object>} Documentation result
 */
async function fetchDocs(query, options = {}) {
  const topicInfo = detectTopic(query);

  if (DEBUG) {
    console.error('[DEBUG] Topic detection result:', topicInfo);
  }

  let urls = [];
  let library = null;
  let topic = null;

  if (topicInfo && topicInfo.isTopicSpecific) {
    library = topicInfo.library;
    topic = topicInfo.topic;
    // Topic-specific search
    urls = await getUrlVariations(topicInfo.library, topicInfo.topic);

    if (DEBUG) {
      console.error('[DEBUG] Topic-specific URLs:', urls);
    }
  } else {
    library = libraryFromQuery(query);
    if (library) {
      urls = await getUrlVariations(library);

      if (DEBUG) {
        console.error('[DEBUG] General library URLs:', urls);
      }
    }
  }

  // Ask context7's search for the library id when the guessed paths are not enough
  const tried = [];
  const tryUrls = async (list) => {
    for (const url of list) {
      tried.push(url);
      if (DEBUG) console.error(`[DEBUG] Trying URL: ${url}`);
      try {
        const content = await httpsGet(url);
        if (content) return { success: true, source: 'context7.com', url, content, topicSpecific: url.includes('?topic=') };
      } catch (error) {
        if (DEBUG) console.error(`[DEBUG] Failed to fetch ${url}:`, error.message);
      }
    }
    return null;
  };

  let versionInfo = null;
  let searchedLibrary = null;
  const describe = (result) => (searchedLibrary && result.url.includes(searchedLibrary.id)
    ? { ...result, library: { id: searchedLibrary.id, title: searchedLibrary.title, description: searchedLibrary.description,
      check: 'Found by name search: confirm this is the library in the lockfile (same language and package) before using it' } }
    : result);
  if (options.version && library) {
    const found = await searchLibrary(library);
    const matched = found ? resolveVersion(found.versions, options.version) : null;
    versionInfo = { requested: options.version, matched: matched ? matched.version : null, exact: Boolean(matched && matched.exact) };
    if (found) urls.unshift(...searchedUrls(found, topic, matched && matched.version));
    if (found) searchedLibrary = found;
  }
  const withVersion = (result) => {
    if (!versionInfo) return result;
    const served = result.url.match(/\/(v?\d[^/]*)\/llms\.txt/);
    return { ...result, version: { ...versionInfo, served: served ? served[1] : 'latest' } };
  };
  const first = await tryUrls(urls);
  if (first) return describe(withVersion(first));
  if (library && !options.version) {
    const found = await searchLibrary(library);
    if (found) {
      searchedLibrary = found;
      const second = await tryUrls(searchedUrls(found, topic));
      if (second) return describe(second);
    }
  }

  return {
    success: false,
    source: 'context7.com',
    error: 'Documentation not found on context7.com',
    urls: tried,
    suggestion: "Try the vendor's own https://<docs-site>/llms.txt, repository analysis or web search",
  };
}

/**
 * First context7 search result for a library name.
 * @param {string} library - Library name
 * @returns {Promise<{id: string, versions: string[]}|null>}
 */
async function searchLibrary(library) {
  const name = library.split('/').pop();
  try {
    const body = await httpsGet(`https://context7.com/api/v1/search?query=${encodeURIComponent(name)}`);
    const results = (body && JSON.parse(body).results) || [];
    const hit = pickSearchHit(results, name);
    return hit ? { id: hit.id, title: hit.title || '', description: hit.description || '', versions: hit.versions || [] } : null;
  } catch (error) {
    if (DEBUG) console.error('[DEBUG] context7 search failed:', error.message);
    return null;
  }
}

/**
 * The search result whose repository name is exactly the library name (ignoring case and punctuation).
 * Titles and partial names are refused: the Ruby gem "pg" lives in "ged/ruby-pg" and must not answer a Node "pg"
 * lookup. Among exact matches the most-starred wins, and the caller is told which library it got so it can reject a namesake.
 * @param {Array<{id: string, title?: string}>} results - context7 search results
 * @param {string} name - Library name
 * @returns {object|null}
 */
function pickSearchHit(results, name) {
  const norm = (v) => String(v || '').toLowerCase().replace(/[^a-z0-9]/g, '');
  const want = norm(name);
  if (!want) return null;
  const exact = results.filter((r) => r && r.id && norm(r.id.split('/').pop()) === want);
  return exact.sort((a, b) => (b.stars || 0) - (a.stars || 0))[0] || null;
}

/**
 * The context7 version to fetch for a version from the lockfile or package.json: the exact one, else the newest
 * with the same major version. Range prefixes (^, ~, >=) and a leading "v" are ignored.
 * @param {string[]} versions - Versions context7 has, e.g. ["v3.24.2", "v4.6.7"]
 * @param {string} requested - e.g. "4.6.7", "^4.1.0", "v4.6.7"
 * @returns {{version: string, exact: boolean}|null}
 */
function resolveVersion(versions, requested) {
  const bare = String(requested || '').trim().replace(/^[\^~>=<\s]+/, '').replace(/^v/, '');
  const parts = (v) => v.replace(/^v/, '').split(/[.-]/).map((x) => parseInt(x, 10) || 0);
  const exact = versions.find((v) => v.replace(/^v/, '') === bare);
  if (exact) return { version: exact, exact: true };
  const major = parts(bare)[0];
  if (!/^\d/.test(bare)) return null;
  const sameMajor = versions.filter((v) => /^v?\d/.test(v) && parts(v)[0] === major)
    .sort((a, b) => { const x = parts(a); const y = parts(b); for (let i = 0; i < 3; i++) if (x[i] !== y[i]) return y[i] - x[i]; return 0; });
  return sameMajor.length ? { version: sameMajor[0], exact: false } : null;
}

/**
 * llms.txt URLs for a searched library id: the given context7 version first, then the latest docs.
 * @param {{id: string, versions: string[]}} found - Search hit
 * @param {string|null} topic - Optional topic
 * @param {string|null} [version] - A version from found.versions (see resolveVersion)
 * @returns {string[]}
 */
function searchedUrls(found, topic, version) {
  const suffix = topic ? `?topic=${encodeURIComponent(topic)}` : '';
  const urls = [];
  if (version) urls.push(`https://context7.com${found.id}/${version}/llms.txt${suffix}`);
  urls.push(`https://context7.com${found.id}/llms.txt${suffix}`);
  return urls;
}

/**
 * CLI entry point
 */
async function main() {
  const args = process.argv.slice(2);

  if (args.length === 0) {
    console.error('Usage: node fetch-docs.js "<user query>" [--version <version from the lockfile>]');
    process.exit(1);
  }

  let version;
  const vi = args.findIndex((a) => a === '--version' || a.startsWith('--version='));
  if (vi !== -1) {
    const inline = args[vi].startsWith('--version=');
    version = inline ? args[vi].slice('--version='.length) : args[vi + 1];
    args.splice(vi, inline ? 1 : 2);
    if (!version || version.startsWith('--')) {
      console.error('--version needs a value, for example --version 4.6.7');
      process.exit(1);
    }
  }
  const query = args.join(' ');

  try {
    const result = await fetchDocs(query, { version });
    console.log(JSON.stringify(result, null, 2));
    process.exit(result.success ? 0 : 1);
  } catch (error) {
    console.error('Error:', error.message);
    process.exit(1);
  }
}

// Run if called directly
if (require.main === module) {
  main();
}

module.exports = {
  fetchDocs,
  buildContext7Url,
  getUrlVariations,
  libraryFromQuery,
  searchedUrls,
  resolveVersion,
  pickSearchHit,
  httpsGet,
};

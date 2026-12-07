'use strict';

/**
 * The one place that defines secret patterns for the commit scanner, the artifact gate, the telemetry
 * masker and the collector config. Pure string logic, zero dependencies.
 *
 *   COMMIT_PATTERNS    precision first: a hit blocks a commit (moved verbatim from commit-secret-scanner)
 *   ARTIFACT_PATTERNS  workflow artifact gate (moved verbatim from workflow-artifact-gate/validator)
 *   PROMPT_RULES       recall first, used only to mask text before it leaves the machine
 */

const { CREDENTIAL_URL_SOURCE, QUOTED_VALUE, ENV_PASSWORD_NAME, CLI_PASSWORD_RULES, redactText } = require('./manifest-credential-redactor.cjs');
const { KEY_END } = require('./password-masking-rules.cjs');

const COMMIT_PATTERNS = [
  // First, so a token inside a URL is reported as the URL credential it is. Non-global copy: a global
  // regex keeps lastIndex between .test calls and would skip lines.
  { name: 'credential in URL', re: new RegExp(CREDENTIAL_URL_SOURCE) },
  { name: 'private key', re: /-----BEGIN (?:RSA |EC |DSA |OPENSSH |PGP |ENCRYPTED )?PRIVATE KEY(?: BLOCK)?-----/ },
  { name: 'AWS access key', re: /\b(?:AKIA|ASIA)[0-9A-Z]{16}\b/ },
  { name: 'GitHub token', re: /\b(?:gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{60,})\b/ },
  { name: 'Slack token', re: /\bxox[abposr]-[A-Za-z0-9-]{10,}/ },
  { name: 'Stripe live key', re: /\b[sr]k_live_[A-Za-z0-9]{20,}\b/ },
  { name: 'Google API key', re: /\bAIza[0-9A-Za-z_-]{35}\b/ },
  { name: 'Anthropic API key', re: /\bsk-ant-[A-Za-z0-9_-]{20,}/ },
  { name: 'OpenAI API key', re: /\bsk-(?:proj-)?[A-Za-z0-9_-]{32,}/ },
  { name: 'npm token', re: /\bnpm_[A-Za-z0-9]{36}\b/ },
];

const ARTIFACT_PATTERNS = [
  /\bAuthorization\s*:\s*Bearer\s+[A-Za-z0-9._~+/=-]{12,}/i,
  /\bCookie\s*:\s*[^;\n]{12,}/i,
  /\b(?:API[_-]?KEY|TOKEN|SECRET|PASSWORD)\s*=\s*["']?[^\s"']{8,}/i,
  /\b(?:ghp|gho|ghu|ghs|github_pat)_[A-Za-z0-9_]{20,}/,
  /\bsk-[A-Za-z0-9]{20,}/,
  /\bAKIA[0-9A-Z]{16}\b/,
  /-----BEGIN [A-Z ]*PRIVATE KEY-----/,
];

// Entropy rule: a run of >= 32 base64 characters is masked when its Shannon entropy (bits per character)
// is at least ENTROPY_THRESHOLD, it holds a digit and a letter, and it is not pure hex. Random base64 of
// 32+ characters measures about 4.6-5.0; identifiers, paths and prose runs measure 3.0-4.0. Pure hex is
// skipped on purpose: git SHAs (40, 64) and md5 look the same as a random hex key and cannot be told apart.
const ENTROPY_THRESHOLD = 4.3;
const ENTROPY_MIN_LENGTH = 32;

function shannonEntropy(token) {
  const counts = new Map();
  for (const ch of token) counts.set(ch, (counts.get(ch) || 0) + 1);
  let bits = 0;
  for (const n of counts.values()) bits -= (n / token.length) * Math.log2(n / token.length);
  return bits;
}

function looksRandom(token) {
  return !/^[0-9a-fA-F]+$/.test(token) && /[0-9]/.test(token) && /[A-Za-z]/.test(token) && shannonEntropy(token) >= ENTROPY_THRESHOLD;
}

// Key names that mark a value as secret. Bounded prefix keeps matching linear on long inputs.
const KEY = '\\b[A-Za-z0-9_.-]{0,40}(?:passwords?|passphrase|passwd|secret|token|api[_-]?key|apikey|access[_-]?key|private[_-]?key|client[_-]?secret|credentials?)' + KEY_END + '[ \\t]*[:=][ \\t]*';

// A value in escaped quotes (`\"abc\"`, or one level deeper): a run of 6 to 256 characters ended by the next escaped quote
const ESCAPED_QUOTED = ['"', "'"].map((q) => `\\\\{1,3}${q}(?:[^${q}\\\\\\n]|\\\\[^${q}\\n]){6,256}\\\\{1,3}${q}`).join('|');

// source is RE2-safe unless `jsOnly`. `i` marks case-insensitive (written as a `(?i)` prefix for RE2).
const PROMPT_RULES = [
  { name: 'pem-block', i: false, source: '-----BEGIN [A-Z ]*PRIVATE KEY(?: BLOCK)?-----[\\s\\S]*?(?:-----END [A-Z ]*PRIVATE KEY(?: BLOCK)?-----|$)' },
  { name: 'url-credential', i: false, source: '\\b[A-Za-z][A-Za-z0-9+.-]{1,20}://[^\\s/:@"\']*:[^\\s/@"\']+@' },
  { name: 'jwt', i: false, source: '\\beyJ[A-Za-z0-9_-]{5,}\\.eyJ[A-Za-z0-9_-]{5,}\\.[A-Za-z0-9_-]*' },
  { name: 'gitlab-token', i: false, source: '\\bgl(?:pat|cbt|dt|rt|oas|ft|imt|agent)-[A-Za-z0-9_-]{20,}' },
  { name: 'basic-auth', i: true, source: '\\bAuthorization[ \\t]*:[ \\t]*Basic[ \\t]+[A-Za-z0-9+/=]{8,}' },
  { name: 'bearer-token', i: true, source: '\\bBearer[ \\t]+[A-Za-z0-9._~+/=-]{16,}' },
  // Quoted value of any content, or an unquoted value that holds a digit (`password: string` stays readable)
  // A terminated quoted value is masked whole, spaces included (capped, so a stray quote cannot make the scan quadratic);
  // `\` escapes the next character. A value that never closes, or is longer than the cap, is masked up to its next quote
  // or the end of its line.
  { name: 'secret-assignment-quoted', i: true, source: `${KEY}(?:"(?:[^"\\\\\\n]|\\\\.){6,256}"|'(?:[^'\\\\\\n]|\\\\.){6,256}'|${ESCAPED_QUOTED}|\\\\{0,3}["'][^"'\\n]{6,})` },
  // An upper-case env name that ends in PASSWORD, PASSWD or _PWD takes any value, a plain word included. A placeholder
  // (`${X}`, `<x>`, an already masked `***`) stays.
  { name: 'env-password', i: false, source: `${ENV_PASSWORD_NAME}[ \\t]*[:=][ \\t]*(?:${QUOTED_VALUE}|[^\\s$<{*]\\S*)` },
  ...CLI_PASSWORD_RULES.map(({ name, source }) => ({ name, i: false, source })),
  // The run before the first digit is capped, so a long run without a digit costs one bounded scan per key
  { name: 'secret-assignment', i: true, source: `${KEY}[^\\s"',;()&0-9]{0,256}[0-9][^\\s"',;()&]*` },
  // No RE2 form: the entropy test needs code. The collector gets no backstop for this one.
  { name: 'high-entropy', i: false, jsOnly: true, source: `[A-Za-z0-9+/_=]{${ENTROPY_MIN_LENGTH},}`, accept: looksRandom },
];

const slug = (name) => name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
const globalOf = (re) => new RegExp(re.source, re.flags.includes('g') ? re.flags : `${re.flags}g`);

// Order matters: a whole PEM block before the header-only commit pattern, specific shapes before the entropy sweep
const [PEM, ...OTHER_PROMPT_RULES] = PROMPT_RULES;
const MASK_STEPS = [
  { name: PEM.name, re: new RegExp(PEM.source, 'g') },
  ...COMMIT_PATTERNS.map(({ name, re }) => ({ name: slug(name), re: globalOf(re) })),
  ...OTHER_PROMPT_RULES.map(({ name, source, i, accept }) => ({ name, re: new RegExp(source, i ? 'gi' : 'g'), accept })),
];

/**
 * Masks secrets in free text. Never throws: on an internal error the whole text is replaced.
 * @param {string} text
 * @param {{ entropy?: boolean }} [opts] `entropy: false` skips the high-entropy sweep, for structured values (URLs, branch
 *   names) whose long identifiers look random; every pattern rule still runs
 * @returns {{ text: string, count: number }}
 */
function maskText(text, { entropy = true } = {}) {
  if (typeof text !== 'string') return { text: '', count: 0 };
  if (text === '') return { text, count: 0 };
  try {
    const first = redactText(text, { configLines: true });
    let out = first.text;
    let count = first.count;
    for (const { name, re, accept } of MASK_STEPS) {
      if (!entropy && name === 'high-entropy') continue;
      out = out.replace(re, (match) => {
        if (accept && !accept(match)) return match;
        count += 1;
        return `[REDACTED:${name}]`;
      });
    }
    return { text: out, count };
  } catch {
    return { text: '[REDACTED:error]', count: 1 };
  }
}

/**
 * Rules for the OTel collector's redaction processor. RE2: no lookaround, no backreference.
 * @returns {Array<{ name: string, re2Source: string }>}
 */
function collectorRules() {
  const fromRe = (name, re) => ({ name, re2Source: `${re.flags.includes('i') ? '(?i)' : ''}${re.source}` });
  return [
    fromRe(PEM.name, new RegExp(PEM.source)),
    ...COMMIT_PATTERNS.map(({ name, re }) => fromRe(slug(name), re)),
    ...OTHER_PROMPT_RULES.filter((rule) => !rule.jsOnly).map(({ name, source, i }) => fromRe(name, new RegExp(source, i ? 'i' : ''))),
  ];
}

module.exports = { COMMIT_PATTERNS, ARTIFACT_PATTERNS, PROMPT_RULES, ENTROPY_THRESHOLD, maskText, collectorRules, shannonEntropy };

'use strict';

/**
 * Password masking rules: the keyword list in several languages, quoted values, config/env/flag/netrc shapes and
 * `looksSecret`. Pure string logic, no file access. `manifest-credential-redactor.cjs` runs `maskPasswords`;
 * `secret-patterns.cjs` reuses QUOTED_VALUE and ENV_PASSWORD_NAME for the collector rules, which must stay RE2-safe
 * (no lookaround, no backreference), so those two carry none.
 */

const MASK = '***';

// Quote pairs a value can be wrapped in: ASCII, curly, German low-high, French guillemets, Japanese corner brackets.
// [opening mark, closing marks]
const QUOTE_PAIRS = [
  ['"', '"'], ["'", "'"], ['\u201c', '\u201d'], ['\u2018', '\u2019'], ['\u201e', '\u201c\u201d'],
  ['\u00ab', '\u00bb'], ['\u300c', '\u300d'], ['\u300e', '\u300f'],
];
const QUOTE_OPENING = QUOTE_PAIRS.map(([open]) => open).join('');

// A quote that is itself escaped (`\"`, or `\\\"` one level deeper), as in a JSON body inside a JSON string or a shell
// argument. Up to three backslashes cover two levels of escaping.
const escapedQuote = (q) => `\\\\{1,3}${q}`;
// What a key name may be followed by before its `:`/`=`: nothing, a closing quote, or an escaped closing quote.
const KEY_END = '(?:\\\\{0,3}["\'])?';

// A quoted value, for both the redactor and the collector (so no lookaround, no backreference). A terminated run of up to
// 256 characters is masked whole, spaces included; a `\` escapes the next character, so `\"` does not end it. An escaped
// opening quote (`\"abc\"`) starts a run of its own, ended by the next escaped quote. An opening quote with no closing one
// within that cap masks the rest of its line. Each match consumes what it scanned, so the scan stays linear.
const QUOTED_VALUE = [
  ...QUOTE_PAIRS.map(([open, close]) => `${open}(?:[^${close}\\\\\\n]|\\\\.){0,256}[${close}]`),
  ...['"', "'"].map((q) => `${escapedQuote(q)}(?:[^${q}\\\\\\n]|\\\\[^${q}\\n]){0,256}${escapedQuote(q)}`),
  `[${QUOTE_OPENING}][^\\n]*`,
  `${escapedQuote('["\']')}[^\\n]*`,
].join('|');
// A secret value: a quoted run or the next whitespace-free word.
const SECRET_VALUE = `${QUOTED_VALUE}|\\S+`;

// The word for "password" in the languages the keyword rules know (case-insensitive, with and without diacritics).
// A word boundary is a lookbehind on letters and digits, since `\b` ignores non-ASCII letters.
const PASSWORD_WORDS = 'passwords?|passphrase|passwort|contrase\u00f1a|mot[ \\t]+de[ \\t]+passe|m\u1eadt[ \\t]+kh\u1ea9u|mat[ \\t]+khau|\u30d1\u30b9\u30ef\u30fc\u30c9';
// "is" between the keyword and its value, in the languages above
const COPULA = '(?:is|was|ist|es|est|l\u00e0)';

// npm `_authToken=`/`_auth=`/`_password=` and pypirc/env `password = <x>`, `PASSWORD=<x>`, `DB_PASSWORD: <x>`,
// `password is: <x>`: group 1 is kept, group 2 masked. A `=` or `>` right after the assignment sign is a comparison or an
// arrow (`password === x`), not an assignment.
// The value stays on the keyword's line (`[ \t]*`, not `\s*`), so `Password:` then a new line is an empty value; only a YAML
// block marker (`|`, `>`, `|-`, `>-`) alone on its line takes the indented lines below it.
const BLOCK_SCALAR = '[|>][+-]?\\d?[ \\t]*(?:\\r?\\n[ \\t]+\\S[^\\n]*){1,16}';
// A bracketed list on one line (`"passwords": ["a", "b"]`) is one secret value.
const LIST_VALUE = '\\[[^\\]\\n]{0,256}\\]';
const CONFIG_SECRET_LINE = new RegExp(
  `((?:_auth(?:Token)?|_password)[ \\t]*=[ \\t]*|(?<![\\p{L}\\p{N}])(?:passwd|${PASSWORD_WORDS})${KEY_END}(?:[ \\t]+${COPULA})?[ \\t]*[:=\uff1a](?![=>])[ \\t]*)(${BLOCK_SCALAR}|${LIST_VALUE}|${SECRET_VALUE})`, 'giu');
// An upper-case env name that ends in PASSWORD, PASSWD, PASSPHRASE, PASS or _PWD (`PGPASSWORD`, `DB_PASS`, `MYSQL_PWD`).
// Shared with the collector rule, so it uses `\b` and no lookbehind. `PWD` alone is the working directory and a bare
// `PASS` is test output; a name that merely ends in PASS (`BYPASS`) is masked too, the safe side.
const ENV_PASSWORD_NAME = '\\b[A-Z][A-Z0-9_]*(?:PASSWORD|PASSWD|PASSPHRASE|PASS|_PWD)';
const ENV_PASSWORD = new RegExp(`(${ENV_PASSWORD_NAME}[ \\t]*[:=][ \\t]*)(${SECRET_VALUE})`, 'gu');
// netrc `password <x>`. Only the shapes a netrc file has: after `machine <host>` / `login <name>` on the same line, or a
// line that is just `password <x>`. A `password` followed by a word inside a sentence ("reset the password for bob") is prose.
const NETRC_PASSWORD = [
  new RegExp(`(\\b(?:machine|login)[ \\t]+\\S+[ \\t]+(?:login[ \\t]+\\S+[ \\t]+)?password[ \\t]+)(${SECRET_VALUE})`, 'giu'),
  new RegExp(`(^[ \\t]*password[ \\t]+)(${SECRET_VALUE})`, 'gimu'),
];
const [, PASSWORD_LINE] = NETRC_PASSWORD;
// Checked after a match of PASSWORD_LINE, from lastIndex: nothing but blanks until the end of the line. A lookahead in the
// pattern itself would make the engine fall back to the open-ended quote alternative and mask the whole line.
const BLANK_REST_OF_LINE = /[ \t]*$/my;
// `--password <x>` / `--passwd <x>`: a flag never appears in prose, so <x> is a secret even when it is a plain word.
const FLAG_PASSWORD = new RegExp(`(--(?:password|passwd)[ \\t]+)(?![:=\uff1a])(${SECRET_VALUE})`, 'giu');
// A `password <x>` or `password is <x>` anywhere else. A quoted <x> is masked whole. An unquoted <x> is masked only when
// looksSecret says it is not a plain word, so 'reset the password for bob' and 'the password is wrong' stay prose.
const LOOSE_PASSWORD = new RegExp(`((?<![\\p{L}\\p{N}])(?:${PASSWORD_WORDS})[ \\t]+(?:${COPULA}[ \\t]+)?)(?![:=\uff1a])(${SECRET_VALUE})`, 'giu');

// Credentials given as command-line flags. Each source holds a lead (kept) and a value (masked); the value does not start
// with a placeholder mark or `*`, so `${X}` and an already masked value stay. Shared with the collector rules, so no
// lookaround and no backreference; `{0,300}` bounds the scan from the command word to its flag.
const FLAG_VALUE = `(?:${QUOTED_VALUE}|[^\\s$<{*]\\S*)`;
const CLI_PASSWORD_RULES = [
  // curl -u user:password / -uuser:password / --user user:password; a user without a colon makes curl prompt. The unquoted
  // form takes one word. A quoted `"user:pass word"` keeps the user and masks the rest of the quoted run (closing quote
  // included), or the rest of the line when it never closes; an empty or placeholder password stays.
  { name: 'curl-user', source: `(\\bcurl\\b[^\\n]{0,300}?[ \\t](?:-u[ \\t]*|--user[ \\t=]+)[^\\s:"']+:)(${FLAG_VALUE})` },
  ...['"', "'"].map((q) => ({
    name: `curl-user-${q === '"' ? 'double' : 'single'}-quoted`,
    source: `(\\bcurl\\b[^\\n]{0,300}?[ \\t](?:-u[ \\t]*|--user[ \\t=]+)${q}[^\\s:"']+:)`
      + `((?:[^${q}\\\\\\n$<{*]|\\\\.)(?:[^${q}\\\\\\n]|\\\\.){0,255}${q}|[^${q}\\n$<{*][^\\n]*)`,
  })),
  // mysql -uroot -pSECRET: the value is attached to the flag; a bare -p prompts and `--port`/`-P` are other flags
  { name: 'mysql-password', source: `(\\bmysql\\w*[ \\t][^\\n]{0,300}?[ \\t]-p)(${FLAG_VALUE})` },
  // sshpass -p SECRET
  { name: 'sshpass-password', source: `(\\bsshpass[ \\t]+(?:-[A-Za-oq-z]\\S*[ \\t]+){0,3}-p[ \\t]*)(${FLAG_VALUE})` },
];
const CLI_PASSWORD = CLI_PASSWORD_RULES.map(({ source }) => new RegExp(source, 'gu'));

const QUOTE_OPENERS = new RegExp(`^(?:[${QUOTE_OPENING}]|\\\\{1,3}["'])`, 'u');
// Letters of any script (with their combining marks), joined by an apostrophe or by CJK punctuation, which has no
// space after it: "doesn't", "không", "が違う。再入力"
const PLAIN_WORD = /^[\p{L}\p{M}]+(?:(?:['\u2019]|[\u3001\u3002\uff0c\uff01\uff1f])[\p{L}\p{M}]+)*$/u;
const TRAILING_PUNCTUATION = /[.,;:!?)\u3002\u3001\uff0c\uff01\uff1f\u2026]+$/u;

/**
 * Whether the word after `password` reads as a secret and not as prose. A quoted value always does. An unquoted one does
 * unless it is a plain word: letters of any script, joined by an apostrophe or CJK punctuation at most, once opening
 * parentheses and trailing punctuation are dropped ("(optional)" is prose, "(secret1)" is not). A digit, a symbol or an
 * opening quote makes it a secret. A bare word like "hunter" is an accepted gap.
 * @param {string} value
 */
const looksSecret = (value) => {
  if (QUOTE_OPENERS.test(value)) return true;
  const bare = value.replace(TRAILING_PUNCTUATION, '').replace(/^\(+/, '');
  return bare.length > 0 && !PLAIN_WORD.test(bare);
};

const isPlaceholder = (value) => /^[$<{]/.test(value) || value.startsWith(MASK);

/**
 * Replaces the password values in a string with `***`, keeping the keyword and separator.
 * @param {string} text
 * @returns {{ text: string, count: number }}
 */
function maskPasswords(text) {
  let count = 0;
  let out = text;
  for (const re of [CONFIG_SECRET_LINE, ENV_PASSWORD, ...NETRC_PASSWORD, FLAG_PASSWORD, ...CLI_PASSWORD, LOOSE_PASSWORD]) {
    out = out.replace(re, (match, lead, value, offset, whole) => {
      if (isPlaceholder(value)) return match;
      if (re === PASSWORD_LINE) {
        BLANK_REST_OF_LINE.lastIndex = offset + match.length;
        if (!BLANK_REST_OF_LINE.test(whole)) return match;
      }
      if (re === LOOSE_PASSWORD && !looksSecret(value)) return match;
      count += 1;
      return `${lead}${MASK}`;
    });
  }
  return { text: out, count };
}

module.exports = { MASK, QUOTED_VALUE, CLI_PASSWORD_RULES, KEY_END, ENV_PASSWORD_NAME, CONFIG_SECRET_LINE, looksSecret, maskPasswords };

/**
 * git-settings-doc-refresh.cjs - What to do with the settings block of a project's git-workflow.md:
 * the decision the installer and `git-flow.cjs refresh-settings` share. Callers keep their own IO and
 * messages.
 *
 * No writes. The only read is adf-workspace.json (through workspace-manifest.cjs) when the project is a
 * workspace root, so its members are listed in the block.
 *
 * @module git-settings-doc-refresh
 */

'use strict';

const fs = require('fs');
const path = require('path');
const block = require('./git-settings-doc-block.cjs');
const manifest = require('./workspace-manifest.cjs');
const { readBlock } = require('./managed-text-block.cjs');

const MANIFEST_FILE = 'adf-workspace.json';

// Same test as findWorkspaceRoot: a directory or a dangling link is no manifest
const isFile = (p) => { try { return fs.statSync(p).isFile(); } catch { return false; } };

/**
 * The lines to write: `{ lines }`, or `{ error }` (a message naming the key, never the value) when a
 * value cannot be written safely or the workspace manifest does not load.
 * @param {string} projectDir
 * @param {object} [rawGit] the `git` section of the project's config, as written
 */
function renderLines(projectDir, rawGit) {
  let members;
  if (isFile(path.join(projectDir, MANIFEST_FILE))) {
    const loaded = manifest.loadManifest(projectDir);
    if (!loaded.manifest) return { error: `${MANIFEST_FILE} does not load (${loaded.errors.join('; ') || 'unreadable'})` };
    members = loaded.manifest.members;
  }
  try { return { lines: block.deriveLines(rawGit, { members }) }; }
  catch (err) { return { error: err.message }; }
}

/**
 * @param {string} text content of git-workflow.md
 * @param {string} projectDir
 * @param {object} [rawGit]
 * @returns {{ action: 'malformed'|'error'|'edited'|'current'|'filled'|'updated', text?: string, reason?: string }}
 *   `text` is the new content for `filled` and `updated`; `reason` explains `error`.
 */
function planRefresh(text, projectDir, rawGit) {
  if (readBlock(text, block.MARKERS).state === 'malformed') return { action: 'malformed' };
  const rendered = renderLines(projectDir, rawGit);
  if (rendered.error) return { action: 'error', reason: rendered.error };
  const state = block.blockState(text, rendered.lines);
  if (state === 'edited') return { action: 'edited' };
  if (state === 'current') return { action: 'current' };
  return { action: state === 'missing' ? 'filled' : 'updated', text: block.withSettingsBlock(text, rendered.lines) };
}

module.exports = { renderLines, planRefresh };

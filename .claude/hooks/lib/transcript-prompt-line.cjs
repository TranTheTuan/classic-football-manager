'use strict';

/**
 * transcript-prompt-line.cjs - the one rule for "is this transcript user line a prompt of the developer".
 * Used by the skill-start tracker, the context tracker (`prompt_contexts`) and the request facts (`usage[].prompt_id`),
 * so a line that cannot start a prompt for one cannot start it for another.
 *
 * A prompt line is a `user` line that is not meta, a compaction summary or visible only in the transcript, whose origin
 * is human (or unset), that carries no tool result, and whose text is not something the harness wrote for another
 * party: a task notification, bash or local-command output, a system reminder, a wakeup, a teammate message, or
 * another Claude session's message (these start turns of their own, with promptIds no `prompt.submit` has).
 * `isSyntheticLine` is the matching rule for assistant lines that are not model requests.
 * A typed command (`<command-name>/x</command-name>`) is a line of kind `command`; built-ins such as /init count as
 * prompts for `prompt_contexts` and request facts, while skill starts keep only skills and custom commands.
 * @module transcript-prompt-line
 */

// A typed command is the whole line content: optional <command-message>, then <command-name>
const COMMAND_NAME = /^\s*(?:<command-message>[^<]*<\/command-message>\s*)?<command-name>\s*\/?([^<\s]+)\s*<\/command-name>/;
// User lines the harness writes that are not something the developer typed (other `<command-` tags are not prompts either)
const NOT_A_PROMPT = /^\s*(?:<(?:task-notification|bash-|local-command|command-|system-reminder|wake|teammate-message)|Another Claude session sent a message)/;

/** Text of a user line; '' when it has none (an image only); null for a tool result or content of another shape. */
function userText(content) {
  if (typeof content === 'string') return content;
  if (!Array.isArray(content)) return null;
  if (content.some((b) => b && b.type === 'tool_result')) return null;
  return content.filter((b) => b && b.type === 'text' && typeof b.text === 'string').map((b) => b.text).join('\n');
}

/**
 * @returns {{ kind: 'prompt'|'command', text: string, command: string|null }|null} null when the line is not a prompt line.
 *   `command` is the typed command name (no slash) of a `command` line.
 */
function promptLine(entry) {
  if (!entry || entry.type !== 'user' || entry.isMeta || entry.isCompactSummary || entry.isVisibleInTranscriptOnly) return null;
  if (entry.origin && typeof entry.origin === 'object' && entry.origin.kind && entry.origin.kind !== 'human') return null;
  const text = userText(entry.message && entry.message.content);
  if (text === null) return null;
  const command = COMMAND_NAME.exec(text);
  if (command) return { kind: 'command', text, command: command[1] };
  return NOT_A_PROMPT.test(text) ? null : { kind: 'prompt', text, command: null };
}

/**
 * A line Claude Code writes itself in place of a model answer (for example "API Error: Can't reach the API server"):
 * `message.model` is '<synthetic>' or `isApiErrorMessage` is true, usage is all zero. No model request happened, so the
 * line has no usage row, no request facts, does not answer a prompt and its content (a tool call included) is not read.
 */
function isSyntheticLine(entry) {
  if (!entry || entry.type !== 'assistant') return false;
  return entry.isApiErrorMessage === true || (!!entry.message && entry.message.model === '<synthetic>');
}

module.exports = { promptLine, userText, isSyntheticLine, COMMAND_NAME };

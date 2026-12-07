'use strict';

/**
 * transcript-agent-tasks.cjs - the task a model gave to a subagent (the Agent/Task tool call `prompt`), for the
 * `agent.task` event. The one piece of tool input that leaves the machine: only `subagent_type`, `description` and
 * `prompt` are read, nothing else of the call or its result. Masking and the size cap are applied when the event is built.
 * @module transcript-agent-tasks
 */

const MAX_DESCRIPTION = 1000;
const MAX_SENT = 200;
const MAX_AGENT_TYPE = 64;

const { PROMPT_ID, str } = require('./telemetry-values.cjs');

/**
 * @param {{ id?: string, input?: object }} block an assistant `tool_use` block of an Agent/Task call
 * @param {{ promptId?: string|null, parentSkill?: string|null }} ctx
 * @returns {object|null} attrs of the `agent.task` event, or null when the call has no id or no task text
 */
function buildAgentTask(block, ctx) {
  const input = block && block.input && typeof block.input === 'object' ? block.input : {};
  const id = str(block && block.id);
  const text = str(input.prompt);
  if (!id || !text) return null;
  const task = { agent_tool_use_id: id, text };
  if (str(input.subagent_type)) task.agent_type = input.subagent_type.slice(0, MAX_AGENT_TYPE);
  if (str(input.description)) task.description = input.description.slice(0, MAX_DESCRIPTION);
  if (ctx && typeof ctx.promptId === 'string' && PROMPT_ID.test(ctx.promptId)) task.prompt_id = ctx.promptId;
  if (ctx && ctx.parentSkill) task.parent_skill = ctx.parentSkill;
  return task;
}

/** Remember an id as sent; keeps the newest MAX_SENT. */
function markSent(sent, id) {
  sent.push(id);
  if (sent.length > MAX_SENT) sent.splice(0, sent.length - MAX_SENT);
}

module.exports = { buildAgentTask, markSent };

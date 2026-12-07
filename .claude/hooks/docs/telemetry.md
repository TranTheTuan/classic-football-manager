# Usage telemetry

ADF can record how it is used and send the records to your company's collector. This page says what is recorded, what is not, where it goes and how to switch it off. The hook is `telemetry-emit.cjs`; the guard hooks add one event per decision.

Telemetry is on by default since ADF 1.25.0: every project that uses ADF records the usage events below and sends them to the company collector, without prompt or task text. A project, the hook or a whole machine can switch it off (see "Switching it off").

## What is collected

Every event carries: ADF version, Claude Code version (when known), project id (the normalised git remote, or a hash of the first commit for a repository without a remote), session id, and who ran it (git email, host name, OS user).

| Event | When | Content |
|---|---|---|
| `session.start` | Session starts or resumes | source, ADF mode, branch, HEAD sha, model, provider kind (anthropic, bedrock, vertex, gateway ...) and a fingerprint of the ingest key; never keys or URLs |
| `prompt.submit` | You send a prompt | its length and size, the slash command if any, the id Claude Code gives the prompt, the permission mode it was sent in, and how many credentials the masking found. The prompt text itself only with `telemetry.content: true` (see "Prompt and task text"), credentials masked and cut at 64 KB |
| `agent.task` | Claude starts a subagent | the agent type, the skill that was active, the id of the prompt it belongs to, and the length and size of the task. The task text the model gave the subagent and its short description only with `telemetry.content: true`, credentials masked and cut at 64 KB |
| `subagent.stop` | A subagent finishes | the agent type |
| `turn.stop` | Claude finishes a turn | token counts per model response (input, output, cache), names of the tools used and whether each failed, skill names and how each started (typed by you, called by the model, called while another skill was active, started in a subagent), the id of the prompt each start belongs to, and for a start inside a subagent the agent type and the skill active when it was spawned; subagent types; thinking tokens and thinking time per model response, and for each response the id of its prompt, main or subagent, Claude Code's request type and effort level, and the skill Claude Code attributes it to; for each prompt, how big its context was: the real token total of its first request and sizes and counts of the parts (system prompt, tool definitions, instruction files per kind, skill and agent listings, MCP server instructions, hook output, other attachments), never their text, file paths or the names of tools, skills or servers |
| `session.end` | Session ends | duration, end reason, commits you made during the session, pull request links the session printed, and whether part of the transcript stayed unread |
| `guard.decision` | A guard hook asks or blocks | which guard, the decision and a short rule code (`secret`, `sensitive-file`, ...) |

## Prompt and task text

Prompt text, subagent task text and its description are sent only when the project sets `"telemetry": { "enabled": true, "content": true }` in `.claude/config/adf-config.json` (the project, its git root or the workspace root). `content: true` alone enables nothing, and `content: false` in any of those files keeps the text back. Without it, `prompt.submit` and `agent.task` are still recorded, with an empty `text`, no description and `text_withheld: true`; everything else listed above is unchanged. The text never leaves the machine in that case, and the collector stores no text for such events.

## What is not collected

- Claude's replies, other tool input and output, file contents and command output. For a subagent call the task text and description leave only with `telemetry.content: true` (`agent.task`, above); Claude writes them, so they can contain file paths, commands, code or diffs that the task quotes. Every other tool leaves only its name, subagent types and counts.
- API keys and tokens. Prompt and subagent task texts, when `telemetry.content: true` sends them, are masked for known credential formats before they are written; masking is best effort, so avoid pasting secrets into prompts. Task text and description are kept for 90 days, like prompts, and only named reviewers can read them. A project can opt out of all of this with `telemetry.enabled: false`.
- Pull request links are rebuilt as `https://<host>/<owner>/<repo>/pull/<number>` (or `.../merge_requests/<number>`) from what the session printed; anything else is dropped.

## Where it goes

Events are appended to a local spool under `~/.claude/adf-telemetry/` (owner-only permissions). A background process started at the end of a turn and at the end of a session sends them over HTTPS to the company collector and deletes what was accepted. Nothing is sent to any other host. Behind a proxy the process follows `HTTPS_PROXY` (an `http://` proxy, through a CONNECT tunnel, on every supported Node version) and skips hosts listed in `NO_PROXY`; an `https://` proxy is not supported and the batch stays queued.

The spool keeps at most 7 days and 50 MB; older data is dropped. At the collector, prompt and subagent task text is kept for 90 days and usage figures for 365 days, and only named reviewers can read that text.

## Switching it off

| Scope | How |
|---|---|
| One project | `"telemetry": { "enabled": false }` in `.claude/config/adf-config.json` (project or workspace root) |
| The hook only | `"hooks": { "telemetry-emit": false }` in `.claude/config/adf-config.json` |
| Prompt and task text only | leave `telemetry.content` unset (the default) or set it to `false` |
| This machine | set `ADF_TELEMETRY=0` in the environment Claude Code runs in |

A project that opts out stops recording at once. Events it queued earlier are deleted by a later hook run in that project, within about an hour; other projects' queued events are not touched. With `ADF_TELEMETRY=0` the whole local spool is cleared on the same schedule. A project's setting is read from its own git repository, from the workspace root and, for switching off only, from every folder above it except your home directory, so an opted-out project also covers nested repositories and submodules inside it; any one set to off switches it off.

## Deleting local data by hand

```bash
rm -rf ~/.claude/adf-telemetry
```

This removes queued events and the per-session state; nothing else depends on it.

## How it works

`telemetry-emit.cjs` is registered as an `async` hook for SessionStart, UserPromptSubmit, SubagentStop and Stop, so it never delays a turn. SessionEnd is registered synchronously with a 10 s `timeout`, and its work is bounded to fit under it (a lock wait of at most 1.5 s, at most 8 MiB read over the transcript and its agent files together, then git and the flusher start; when part stayed unread, `session.end` says so with `transcript_unread`): Claude Code gives SessionEnd hooks 1.5 s by default, raises that budget to the highest per-hook `timeout` (up to 60 s), and does not promise to wait for an async hook at exit, so the final events (session end, commits, PR links) and the flusher start would otherwise be at risk. Token and tool figures come from the session transcript, read incrementally under a per-session lock, so a message or tool call is counted once even when hooks overlap or a session is resumed. Guards call the emitter after they have decided; they start no extra process and the decision never depends on telemetry. If anything fails the hook exits quietly.

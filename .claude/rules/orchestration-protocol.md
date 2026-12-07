---
trigger: model_decision
description: "Use this file when spawning subagents, coordinating parallel work, or running background jobs."
---
# Orchestration Protocol

Use this file when spawning subagents, coordinating parallel work, or running background jobs.

## Delegation Context

Every subagent prompt should include:

- task
- files to read
- files it may modify
- acceptance criteria
- constraints
- work context path
- reports path, normally `{work_context}/plans/reports/`

If the shell CWD differs from the primary project, use the primary project paths.

## Context Isolation

- Do not pass full conversation history.
- Summarize only decisions needed for the subtask.
- Give exact file paths instead of "look around the repo" unless scouting is the task.
- Keep coordination, merge decisions, and user approvals in the controller session.

## Parallel Work

Use parallel subagents only when file ownership is clear and integration points are known. Avoid parallel edits to the same file, generated artifact, database migration sequence, or shared config.

## Status Protocol

Ask subagents to end with:

```text
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
```

Handle `BLOCKED` and `NEEDS_CONTEXT` by changing context, scope, or approach. Do not retry the same failing prompt repeatedly.

## Messages Between Agents

Messages between running agents cross and get missed. Before acting on a reply, check that it answers the latest head or decision, not an older one. When a decision must not be missed, write it to a handoff file the agent can read and ask for an explicit `ACK <file>`.

## Background Runs

- Never wait on a single completion notice for a background run: write its output to a log file and read the log directly. If nothing has changed for a while, check the process and rerun once.

## Agent Teams

With `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1`, an `Agent` call with a `name` starts a teammate. As a teammate: edit only the files your spawn prompt gives you, never commit or push unless the lead says so, and message the lead or peers by name with `SendMessage`. Going idle after a message is normal; idle is not done.

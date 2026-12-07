---
trigger: model_decision
description: "Use this file when editing code, tests, scripts or configuration, or when committing, running tests, handling secrets, or running processes on a shared machine."
---
# Development Rules

Use this file when editing code, tests, scripts or configuration, or when committing, running tests, handling secrets, or running processes on a shared machine.

## Baseline

- Follow project docs in `docs/` and existing local patterns.
- Prefer YAGNI, KISS, and DRY in that order.
- Implement real behavior. Do not add fake data, mocks, or temporary shortcuts just to satisfy a check.
- Keep changes scoped to the request and the affected contracts.
- Use descriptive kebab-case file names for new files, even if long so Grep and Glob find them, when the repo has no stronger convention.
- Split a code file past about 200 lines along real boundaries (functions, classes, concerns) when it reduces real complexity; check existing modules first. Not for Markdown, plain text, shell scripts, config or env files.
- Before asking the user to choose between approaches, show the options and your reasoning in the response first; never ask about analysis the user has not seen.
- Work in the current project. Do not edit `~/.claude/skills` or other global config unless the user explicitly asks.

## Quality Gates

- Run the narrowest useful test first, then broaden when shared behavior or public contracts changed.
- Do not hide failing tests, lint, type, build, or syntax errors.
- Preserve public contracts unless the change intentionally updates them and the user accepted that scope.
- Review every change before calling it done: review your own diff for small changes; use the `code-reviewer` agent for multi-file, cross-module or public-contract changes.
- Report a check as passing only after actually running it.
- For a bug: prove the cause before changing behavior (`file:line` evidence, not a guess) and add a regression test that fails without the fix; for a lint, type, config or merge blocker, the failing check itself is the test.
- A test written to guard a fix must be shown to fail with the fix removed (revert it locally, run once, restore) before the fix counts as done.
- Tests do not depend on wall-clock budgets: inject the clock, and bound performance by growth ratio or operation counts, never by a fixed number of seconds that load can break.
- In shell scripts, clean up in an `EXIT` trap only; a `HUP`, `INT` or `TERM` trap must end with `exit`. A long child runs in the background with `wait`, so a signal stops it at once instead of after it finishes.
- No stress testing while developing: never run the same tests repeatedly or in parallel to provoke a flaky failure. Find the cause by reading the code (wall-clock time, retries, locks, shared temp files) and prove the fix with one run plus the normal gates.
- Run heavy work (full test suites, mutation runs, browser layout checks) on the designated CI or build host, one run at a time per machine. Keep the developer's own machine to compile checks and single targeted tests.
- Git: commit or push only when the user asks, stage files by name, keep commits focused, never force-push the main or a release branch.
- Commits use the conventional shape (`type(scope): description`), which ADF's changelog and release tooling read, and carry no AI references; in Claude Code, unless `git.enforcement` is off, the commit hook checks both. Types, scopes, header length, ticket ids and body rules: the "Commits" section of `docs/conventions/git-workflow.md`; without that file, header at most 72 characters and no plan or phase ids.
- Never commit secrets, dotenv files, tokens, private keys, database credentials, or personal data.

## Processes and shared machines

- On a shared host, each agent gets its own folder and each run its own temp dir (`mktemp -d` inside that folder, set as `TMPDIR`). Delete only inside your own folders, and never `rm -rf` a temp dir a run of yours might still be using.
- Stop only processes you started: record their PID, or start them with `setsid` and stop the group with `kill -- -<pgid>`. Never use a user-wide `pkill -f <pattern>`: on a shared account it kills other agents' runs.

## Tooling

- Use `gh` for GitHub operations when needed.
- Before writing code against a library or platform API, follow `stack-docs.md`: pinned version first, then that version's docs.
- Use relevant skills by reading their descriptions first, then opening only the needed `SKILL.md`.

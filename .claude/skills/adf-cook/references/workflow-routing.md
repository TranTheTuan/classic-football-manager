# Workflow Routing

Use this file when choosing the sequence for multi-step work. It is a routing
map only; load the owning `SKILL.md` before executing details.

## Core Sequences

| User intent | Sequence |
|---|---|
| Implement a feature | `/adf-plan` -> `/adf-cook` (cook tests and reviews) |
| Execute an existing plan | `/adf-cook <plan-path>` |
| Quick implementation | `/adf-cook --fast` |
| Bug, error, failed test, or CI failure | Fix directly, following `development-rules.md`; the `debugger` agent first when the cause is unclear |
| Investigate before deciding | `Explore` agent -> `debugger` agent -> `/adf-brainstorm` -> `/adf-plan` |
| Review a GitHub PR | `/adf-code-review <PR>` |
| Review a diff, commits or local changes | `/adf-code-review` |
| Fix review feedback | `/adf-code-review <PR> --fix` |
| Ship a completed branch | `/adf-git ship` |
| Explain work visually | Explain in text; `/adf-tech-graph` for a diagram |
| Update project docs | `/adf-docs update` |

## Implementation Owner

- Use `/adf-cook` for known feature scope after requirements are clear.
- Fix concrete bugs, errors, test failures and CI failures directly, following
  `development-rules.md`; no skill is needed.
- Use `/adf-plan` when work needs architecture, phases, file ownership, or TDD
  structure.
- Use `/adf-test` for verification-only work, and `/adf-code-review` for code
  that `/adf-cook` did not write.
- Use `/adf-git ship` only after implementation, tests, and review are done.

## Handoff Rules

- Domain skill first, workflow skill second. Example: for a React feature,
  use the `frontend-design@claude-plugins-official` plugin for visual UI, or plan and build through
  `/adf-plan` and `/adf-cook`, checking the stack's APIs per `.claude/rules/stack-docs.md`.
- For a diagram, use `/adf-tech-graph` (Mermaid or SVG).
- For documentation changes, load
  `../../adf-docs/references/documentation-management.md` or invoke
  `/adf-docs update`.
- For ambiguous skill choice, use the intent table in `skill-routing.md`; if
  no row fits, pick the skill whose `when_to_use` matches the request.

## Post-Implementation

- Review high-risk, cross-module, or public-contract changes before shipping.
- Update docs only when behavior, setup, commands, architecture, security
  posture, public contracts, or future maintainer decisions changed.
- Journal only when the user asks or the work hit a notable setback.

---
trigger: model_decision
description: "Use this file when creating plans, changing project documentation, writing a journal entry, or answering how much work something is or when it will be done."
---
# Project Documentation Management

Use this file when creating plans, changing project documentation, writing a journal entry, or answering how much work something is or when it will be done.

## Layout

`docs/` is the project's living truth; `plans/` holds dated working artifacts. Test: when it stops being true, must someone fix it? Yes → `docs/`; no → `plans/`. `docs/README.md` is the map.

- `requirements/`: prd.md, srs.md, brd.md (optional), roadmap.md, usecases/{module}/
- `design/`: design-system/, mockups/{flow}/, wireframes/
- `architecture/`: system-architecture.md, codebase-summary.md, decisions/ (ADRs); in a workspace also system-map.json and services/<name>.md
- `testing/`: testcases/{module}/, test-summary.md, test-config.md, exports/
- `conventions/`: code-standards.md, deployment.md, deployment/<env>.md, `<topic>.md`; each file has a front matter `description:` line and is listed at session start as an index, so read the ones that match the task
- `guides/`: user-facing guides
- Outside `docs/`: `CHANGELOG.md`, `assets/` (generated media), `plans/journals/`

Create a folder only when it has content. Project rules go in `docs/conventions/<topic>.md`.

This list is the one source for the layout. Skills and agents name only the folder they write to and point here; they do not copy the tree. `docs/README.md` is the project's map: who owns each folder and where ambiguous content goes.

## When To Update Docs

Update docs only when the change affects user-visible behavior, setup, commands, architecture, security posture, public contracts, or future maintainer decisions. Never edit `CHANGELOG.md` by hand on a feature branch: `git-flow.cjs changelog --write` writes it on the release branch.

Before updating docs, read the existing document. After updating, verify dates, links, and claims match the actual change.

## Plan Location

Save plans under `plans/<timestamp>-<descriptive-slug>/`.

Use:

```text
plans/<slug>/
  plan.md
  phase-01-<name>.md
  reports/
```

Keep `plan.md` short: status, phases, dependencies, acceptance criteria, and links to phase files.

Phase files should include only the detail needed to execute safely:

- context links
- requirements
- files to modify/create/delete
- implementation steps
- tests or validation
- risks and rollback notes

## Journal Entries

Write one only when the user asks or the work hit a real setback or a hard decision; routine completions need none. Save it in `plans/journals/` with the `## Naming` pattern, and keep it short: what happened, the cause, the decision and rejected options, the lesson, next steps. State only what was checked; mark anything still unknown (data loss, a backup, a threshold) as open instead of writing it as fact. For a decision record, keep the agreed revisit triggers as they were agreed and label any you add as your own.

## Estimates

When someone asks how much work something is or when it will be done, answer with `size` and `human_effort` (the hours a person spends clarifying, deciding, reviewing and testing) and the unknowns that could grow it. Take them from the plan when one exists. Do not convert those hours into working days, dates or a promise, and do not call them coding hours: agent run time is not the limit, and the team adds its own buffer and sets the date. Sizing rules: `.claude/skills/adf-plan/references/output-standards.md#estimates`.

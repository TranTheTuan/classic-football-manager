# Documentation Management Routing

Use this file when another skill needs to decide whether docs should be created
or updated. For full doc operations, use `/adf-docs init`, `/adf-docs update`, or
`/adf-docs summarize`.

## When To Update Docs

The criteria for when docs need an update, and when they do not, are in `.claude/rules/documentation-management.md`.

## Common Docs

- `docs/requirements/prd.md`
- `docs/architecture/codebase-summary.md`
- `docs/conventions/code-standards.md`
- `docs/architecture/system-architecture.md`
- `docs/requirements/roadmap.md`

`CHANGELOG.md` is not edited by hand: `git-flow.cjs changelog --write` writes it on the release branch.

## Plan and Report Locations

Save plans under `plans/<timestamp>-<descriptive-slug>/`.

```text
plans/<slug>/
  plan.md
  phase-01-<name>.md
  reports/
  visuals/
```

Keep `plan.md` short: status, phases, dependencies, acceptance criteria, and
links to phase files. Put execution detail in phase files.

## Cross-Skill Handoffs

- `/adf-cook`: invoke docs update during finalize only when docs
  are warranted by the criteria above.
- `/adf-plan`: read existing docs before creating architecture or phase plans.
- `/adf-tech-graph`: use for publish-grade architecture diagrams before adding
  diagrams to docs.

Before updating a doc, read it first. After updating, verify dates, links, and
claims match the actual change.


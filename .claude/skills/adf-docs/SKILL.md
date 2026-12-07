---
name: adf-docs
description: "Analyze codebase and manage project documentation. Use for doc initialization, updates, summaries, codebase analysis."
user-invocable: true
when_to_use: "Invoke to create, refresh, or audit project documentation."
category: utilities
keywords: [documentation, init, update, summarize, migrate]
argument-hint: "init|update|summarize|migrate"
metadata:
  author: adf
  version: "1.3.0"
---

# Documentation Management

Analyze codebase and manage project documentation through scouting, analysis, and structured doc generation.

Save outputs to the paths in the `## Naming` block.

## Default (No Arguments)

If invoked without arguments, use `AskUserQuestion` to present available documentation operations:

| Operation | Description |
|-----------|-------------|
| `init` | Analyze codebase & create initial docs |
| `update` | Analyze changes & update docs |
| `summarize` | Quick codebase summary |
| `migrate` | Move legacy docs into the current layout |

Present as options via `AskUserQuestion` with header "Documentation Operation", question "What would you like to do?".

## Subcommands

| Subcommand | Reference | Purpose |
|------------|-----------|---------|
| `/adf-docs init` | `references/init-workflow.md` | Analyze codebase and create initial documentation |
| `/adf-docs update` | `references/update-workflow.md` | Analyze codebase and update existing documentation |
| `/adf-docs summarize` | `references/summarize-workflow.md` | Quick analysis and update of codebase summary |
| `/adf-docs migrate` | (below) | Move a legacy docs layout into the current one |

When another workflow needs to decide whether docs should change, load
`references/documentation-management.md` before invoking a docs update.

## Routing

Parse `$ARGUMENTS` first word:
- `init` → Load `references/init-workflow.md`
- `update` → Load `references/update-workflow.md`
- `summarize` → Load `references/summarize-workflow.md`
- `migrate` → Run the migrate steps below
- empty/unclear → AskUserQuestion (do not auto-run `init`)

## Migrate

For projects whose docs predate the current layout:

1. Run `node .claude/skills/adf-docs/scripts/migrate-docs-layout.cjs --dry-run` and show the planned moves and link rewrites.
2. Ask the user (`AskUserQuestion`) whether to apply them.
3. On approval, run the same command without `--dry-run`, then report what moved.

Options (pass the same ones to the dry run and the real run):
- `--include-rules` also moves `.claude/rules/project-*.md` into `docs/conventions/`. They then stop loading in every session and are listed as conventions instead; ask before using it, and suggest keeping always-on rules in the root `CLAUDE.md`.
- `--allow-dirty` runs even with uncommitted changes in files it would move or edit.
- `--allow-no-git` runs outside a git work tree; `--allow-doc-site` runs when `docs/` is a documentation site (better: set `paths.docs` to another folder).

The script checks every move before the first one and undoes the moves if one fails. Never move files without the user's approval.

## Shared Context

The docs layout (folders, key files, `docs/` versus `plans/`) is defined once, in the "Layout" section of `.claude/rules/documentation-management.md`. `docs/README.md` is the project's map of it: owners, and where ambiguous content goes. Follow both; do not invent folders.

Deployment docs: `conventions/deployment.md` (index) plus one `deployment/<env>.md` per environment. They are required when the repo has deploy signals (platform config, workflows with `environment:`, Kubernetes or Helm files). `node .claude/skills/adf-docs/scripts/deploy-docs.cjs detect --json` lists the environments the repo names (invalid names are listed as rejected, `${{ }}` names as dynamic) and `check` validates the docs. Exit codes: 0 clean, 1 errors, 2 usage, 3 a secret found (file:line and rule only; the value is never printed). Docs hold names and the secret store, never values.

Use the docs directory as the source of truth for documentation. `docs/` in this skill and its references means the Docs path from session context (`paths.docs`; `node "${ADF_PROJECT_ROOT:-.}/.claude/skills/_shared/lib/resolve-docs-root.cjs"` prints it and ignores a Docs path set for another project); use that path in every write, `find` and `validate-docs` command when it is not `docs`.

When authoring or refreshing diagrams in `architecture/system-architecture.md`, apply the universal SVG layout rules from `/adf-tech-graph` at `.claude/skills/adf-tech-graph/references/svg-layout-best-practices.md` (component spacing, arrow routing, label placement, z-index ordering). Use `/adf-tech-graph` directly for publish-grade output.

**Do not** start implementing code.

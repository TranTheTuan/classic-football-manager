# Init Workflow

## Phase 1: Parallel Codebase Scouting

1. Scan the codebase and calculate the number of files with LOC in each directory (skip credentials, cache or external modules directories, such as `.claude`, `.git`, `tests`, `node_modules`, `__pycache__`, `secrets`, etc.)
2. Target directories **that actually exist** - adapt to project structure, don't hardcode paths
3. Use the built-in `Explore` agent to explore the code base and return detailed summary reports to the main agent
4. Merge scout reports into context summary

## Phase 2: Documentation Creation (docs-manager Agent)

You must spawn `docs-manager` agent via Agent tool with merged reports. Do not wait for user input.

Pass the gathered context to docs-manager agent to create initial documentation:
- `README.md`: Update README with initial documentation (keep it under 300 lines)
(`docs/` below is the configured `paths.docs`.)

- `docs/requirements/prd.md`: Project overview, business goals and PRD (Product Requirements Document)
- `docs/architecture/codebase-summary.md`: Codebase summary
- `docs/conventions/code-standards.md`: Codebase structure and code standards (start with front matter `description: <one line>`; it feeds the conventions index at session start)
- `docs/architecture/system-architecture.md`: System architecture. In a workspace or monorepo it stays system-wide: the component list and how components interact, taken from the system map
- `docs/architecture/services/<name>.md`: one per component, only in a workspace or a monorepo with a system map (see below)
- `docs/requirements/roadmap.md`: Project roadmap
- `docs/conventions/deployment.md` and `docs/conventions/deployment/<env>.md`: required when `detect` reports `required: true` (deploy signals found), else optional (see "Deployment docs" below)
- `docs/design/design-system/design-principles.md` [optional]: Design principles
- `docs/README.md`: fill the map seeded by the installer (from `.claude/templates/docs/README.md`) with what now exists; keep it as the map, not a copy of the docs

### Deployment docs

1. Run `node .claude/skills/adf-docs/scripts/deploy-docs.cjs detect --json`. When it reports `required: true`, the deployment docs are required; a `local` environment alone does not require them.
2. docs-manager fills the index row and one env file per detected environment from the repo only: CI files, platform config, package scripts and the variable names in `.env.example`. Never write a value. A detected environment without a file gets one with the headings of `.claude/templates/docs/conventions/deployment/staging.md` (`local.md` for a local one).
3. A seeded starter for an environment the repo does not have: list it for the user and never delete it unasked. Show the `dynamic` and `rejected` entries to the user; do not turn them into files.
4. Run `deploy-docs.cjs check`. Secrets come first: remove the value and tell the user to rotate it. Fix what the repo answers; leave `FILL:` with a question for the rest. An index with no Environments table is an old format: offer the migration, do not rewrite it unasked.

### Workspace or monorepo with a system map

When `docs/architecture/system-map.json` exists (workspace, or monorepo after `seed-map`), scaffold the per-component files first. This step asks the user; the rest of Phase 2 does not.

1. Run `node .claude/skills/adf-workspace/scripts/workspace.cjs scaffold --dry-run` and show the user which component `AGENTS.md` and `CLAUDE.md` files and service docs it would write. It lists only files that are missing and never touches an existing one.
2. After the user confirms, run it again with `--yes`.
3. Pass the scout reports and the written `docs/architecture/services/<name>.md` files to docs-manager, which fills Purpose, Data stores, Run and deploy and Owners from the code.

Never create a `docs/` folder inside a component or member. A component's own `CLAUDE.md` stays short and points to the root docs.

## Phase 3: Size Check (Post-Generation)

After docs-manager completes:
1. Run `find "$(node "${ADF_PROJECT_ROOT:-.}/.claude/skills/_shared/lib/resolve-docs-root.cjs")" -name '*.md' -type f -exec wc -l {} + | sort -rn` to check LOC (recursive; never scan `plans/`)
2. Use `docs.maxLoc` from session context (default: 800)
3. For files exceeding limit:
   - Report which files exceed and by how much
   - docs-manager should have already split proactively
   - If still oversized, ask user: split now or accept as-is?

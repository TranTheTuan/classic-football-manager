# Update Workflow

## Phase 1: Parallel Codebase Scouting

1. Scan the codebase and calculate the number of files with LOC in each directory (skip `.claude`, `.git`, `tests`, `node_modules`, `__pycache__`, `secrets`, etc.)
2. Target directories **that actually exist** - adapt to project structure
3. Use the built-in `Explore` agent to explore the code base and return detailed summary reports
4. Merge scout reports into context summary

## Phase 1.5: Parallel Documentation Reading

**You (main agent) spawn the readers** so the reports reach `docs-manager` as one merged context.

1. Count docs: `find "$(node "${ADF_PROJECT_ROOT:-.}/.claude/skills/_shared/lib/resolve-docs-root.cjs")" -name '*.md' -type f | wc -l`
2. Get LOC: `find "$(node "${ADF_PROJECT_ROOT:-.}/.claude/skills/_shared/lib/resolve-docs-root.cjs")" -name '*.md' -type f -exec wc -l {} + | sort -rn` (recursive; never scan `plans/`)
3. Strategy:
   - 1-3 files: Skip parallel reading, docs-manager reads directly
   - 4-6 files: Spawn 2-3 `Explore` agents
   - 7+ files: Spawn 4-5 `Explore` agents (max 5)
4. Distribute files by LOC (larger files get dedicated agent)
5. Each agent prompt: "Read these docs, extract: purpose, key sections, areas needing update. Files: {list}"
6. Merge results into context for docs-manager

## Phase 2: Documentation Update (docs-manager Agent)

You must spawn `docs-manager` agent via Agent tool with merged reports and doc readings.

Pass the gathered context to docs-manager agent to update documentation:
- `README.md`: Update README (keep it under 300 lines)
(`docs/` below is the configured `paths.docs`.)

- `docs/requirements/prd.md`: Update project overview, business goals and PRD
- `docs/architecture/codebase-summary.md`: Update codebase summary
- `docs/conventions/code-standards.md`: Update codebase structure and code standards
- `docs/architecture/system-architecture.md`: Update system architecture
- `docs/requirements/roadmap.md`: Update project roadmap
- `docs/conventions/deployment.md` and `deployment/<env>.md`: required when `node .claude/skills/adf-docs/scripts/deploy-docs.cjs detect --json` reports `required: true` (deploy signals found), else optional. Add a file per detected environment without one (headings of `.claude/templates/docs/conventions/deployment/staging.md`), fill from the repo only (CI files, platform config, `.env.example` names, never values), list seeded starters for environments the repo lacks instead of deleting them, and show `dynamic` and `rejected` entries to the user
- `docs/README.md`: keep the map in sync with the folders and files that exist
- `docs/design/design-system/design-principles.md` [optional]: Update design principles
- `docs/requirements/srs.md` [if exists]: Check SRS staleness — if new modules/features in code lack SRS coverage, flag and suggest running `/adf-specs update`
- `docs/requirements/usecases/` [if exists]: Check for orphaned use cases or missing coverage

## Additional requests
<additional_requests>
  $ARGUMENTS
</additional_requests>

## Phase 3: Size Check (Post-Update)

After docs-manager completes:
1. Run `find "$(node "${ADF_PROJECT_ROOT:-.}/.claude/skills/_shared/lib/resolve-docs-root.cjs")" -name '*.md' -type f -exec wc -l {} + | sort -rn` (recursive; never scan `plans/`) to check LOC
2. Use `docs.maxLoc` from session context (default: 800)
3. For files exceeding limit: report and ask user

## Phase 4: Documentation Validation (Post-Update)

Run validation to detect potential hallucinations:
1. Run: `node .claude/scripts/validate-docs.cjs "$(node "${ADF_PROJECT_ROOT:-.}/.claude/skills/_shared/lib/resolve-docs-root.cjs")"`
2. Display validation report (warnings only, non-blocking)
3. Checks: code references, internal links, config keys
4. Run `node .claude/skills/adf-docs/scripts/deploy-docs.cjs check`. Secrets (exit 3) come first: remove the value and tell the user to rotate it. Errors: fix what the repo answers and leave `FILL:` with a question for the rest. An index with no Environments table is an old format: offer the migration, do not rewrite it unasked.

## Important
- Use the docs directory (`paths.docs`) as the source of truth.
- **Do not** start implementing.

---
name: adf-test-cases
description: "Generate test cases from use cases, update when requirements change, export to CSV/JSON."
when_to_use: "Invoke when test cases must be generated from use cases, refreshed after requirement changes, or exported for QA."
user-invocable: true
argument-hint: "generate [module[/uc]]|update|export csv|json"
category: utilities
keywords: [qa, test-cases, coverage, csv, export]
metadata:
  author: adf
  version: "1.0.0"
---

# Test Case Management

Generate, update, and export test cases from use case documentation.

## Default (No Arguments)

If invoked without arguments, use `AskUserQuestion` to present available operations:

| Operation | Description |
|-----------|-------------|
| `generate` | Generate test cases from use cases |
| `update` | Sync test cases with use case changes |
| `export` | Export test cases to CSV or JSON |

Present as options via `AskUserQuestion` with header "Test Case Management", question "What would you like to do?".

## Subcommands

| Subcommand | Reference | Purpose |
|------------|-----------|---------|
| `/adf-test-cases generate` | `references/generate-workflow.md` | Generate TCs for all use cases |
| `/adf-test-cases generate {module}` | `references/generate-workflow.md` | Generate TCs for specific module |
| `/adf-test-cases generate {module}/{uc}` | `references/generate-workflow.md` | Generate TCs for specific use case |
| `/adf-test-cases update` | `references/update-workflow.md` | Sync TCs with use case changes |
| `/adf-test-cases export csv` | `references/export-workflow.md` | Export all TCs to CSV |
| `/adf-test-cases export json` | `references/export-workflow.md` | Export all TCs to JSON |

## Routing

Parse `$ARGUMENTS`:
- Starts with `generate` → Load `references/generate-workflow.md`, pass remaining args as scope
- `update` → Load `references/update-workflow.md`
- Starts with `export` → Load `references/export-workflow.md`, pass format (csv/json) as arg
- empty/unclear → AskUserQuestion

## Conventions

The generate, update and export workflows hand the writing to a subagent; its prompt tells it to follow this section.

- **Coverage per use case:** positive (main flow), negative (invalid input, unauthorized, missing data), edge (boundaries, empty states, concurrency) and security (auth bypass, injection, data leakage) where they apply. No duplicate scenarios, no padding.
- **IDs:** `TC-{MOD}-{NNN}-{NN}` (TC-AUTH-001-01). One TC file per use case, several scenarios per file; keep existing IDs and append the next number.
- **Priority:** Critical for core business flows, payment and auth; High for primary journeys and data integrity; Medium for secondary flows and UI states; Low for edge cases with little business impact.
- **Quality:** each case runs on its own, steps are specific, expected results are verifiable.
- **Exports:** CSV columns `ID,Module,Related UC,Title,Type,Priority,Precondition,Steps,Expected Result`, starting with a UTF-8 BOM; JSON `[{id, module, relatedUC, title, type, priority, precondition, steps[], expectedResult}]`. `references/export-workflow.md` has the commands.

## Shared Context

- TC template: `references/templates/test-case-template.md`
- Summary template: `references/templates/test-summary-template.md`
- Input UCs: `docs/requirements/usecases/{module}/*.md`
- Input SRS: `docs/requirements/srs.md`
- Output TCs: `docs/testing/testcases/{module}/tc-{module}-{nnn}-{slug}.md`
- Output summary: `docs/testing/test-summary.md`
- Output config: `docs/testing/test-config.md` (created once on first generate, manually maintained after)
- Config template: `references/templates/test-config-template.md`
- Output exports: `docs/testing/exports/`

**Do not** start implementing code. This skill produces test case documentation only.

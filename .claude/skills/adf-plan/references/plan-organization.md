# Plan Creation & Organization

## Directory Structure

### Plan Location

Use `Plan dir:` from `## Naming` section injected by hooks. This is the full computed path.

Plans live under the project `./plans/`, e.g. `plans/251101-1505-authentication/`.

### File Organization

In the active scope root:
```
{plan-dir}/                                    # From `Plan dir:` in ## Naming
├── research/
│   ├── researcher-XX-report.md
│   └── ...
├── reports/
│   ├── scout-report.md
│   ├── researcher-report.md
│   └── ...
├── assets/                                    # Generated image sources for plan.html
├── plan.md                                    # Overview access point
├── plan.html                                  # Primary artifact when --html is used
├── wiki-publish.md                            # Optional combined doc when --wiki publishes Markdown
├── phase-01-setup-environment.md              # Setup environment
├── phase-02-implement-database.md             # Database models
├── phase-03-implement-api-endpoints.md        # API endpoints
├── phase-04-implement-ui-components.md        # UI components
├── phase-05-implement-authentication.md       # Auth & authorization
├── phase-06-implement-profile.md              # Profile page
└── phase-07-write-tests.md                    # Tests
```

### Task Hydration

After creating plan.md and phase files, hydrate tasks (unless `--no-tasks`).
When `--html` is present, hydrate tasks only from the companion `plan.md`
index if it contains actionable checkboxes; otherwise skip hydration and state
that `plan.html` is the authoritative artifact.
1. TaskCreate per phase with `addBlockedBy` dependency chain
2. Add critical step tasks for high-risk items
3. See `task-management.md` for patterns and cook handoff protocol

### HTML Artifact Layout

When `--html` is present:
- Keep `plan.html` as the primary user-facing artifact.
- Keep `plan.md` as a concise index for metadata, GitHub links, and cook handoff
  compatibility when needed.
- Keep every `phase-*.md` as the detailed implementation contract when Markdown
  phase files are generated.
- Put generated image source files under `assets/`, then embed selected images
  in `plan.html` as data URIs.
- Verify the main page exposes every phase outline and that each outline opens
  a rendered markdown detail modal.
- Verify `plan.html` opens as a portable single file with no missing local asset
  paths.

### AgentWiki Publish Layout

When `--wiki` is present:
- Publish after final plan gates and after `plan.html` exists when `--html`
  is also present.
- For Markdown output, publish `plan.md` when it is complete enough to stand
  alone. If phase details are split across files, create `wiki-publish.md` as
  a concise combined document or index before publishing.
- For HTML output, publish the portable `plan.html` through AgentWiki hosted
  static sites.
- Record returned AgentWiki document/share/site URLs in `plan.md` when a
  companion Markdown index exists. If `--github` is active, add the URL to the
  GitHub issue.
- Do not publish secrets, raw logs, private env values, or local-only absolute
  paths.

### Active Plan State Tracking

See SKILL.md "Active Plan State" section for full rules. Key points:
- Check `## Plan Context` injected by hooks for active/suggested/none state
- After creating plan: `node .claude/scripts/set-active-plan.cjs {plan-dir}`
- Active plans use plan-specific reports path; suggested plans use default path

## Plan Creation

After determining phases from research/design:

1. **Create the plan directory** using the `Plan dir:` from `## Naming` and write `plan.md` plus one `phase-XX-*.md` per phase (planner subagent).

2. **Fill plan.md**: `## Overview`, `## Requirements` (R1..Rn), `## Cross-Plan Dependencies` when any, the phases table, `## Decisions`, `## Out of scope` when any (example below).

3. **Fill each phase-XX.md** from the phase template in `SKILL.md`.

4. **Keep the Phases table in plan.md in sync** with phase files when status or structure changes (edit directly).

5. **If `--html`, generate `plan.html` after final plan gates:**
   - Re-read `plan.md` and every `phase-*.md` that exists.
   - Extract visible phase outline summaries for the main page.
   - Render full phase markdown into click-open detail modals.
   - Embed generated watercolor technical sketch images when available.
   - Verify `plan.html` opens without missing local assets.
6. **If `--wiki`, publish final artifacts after gates:**
   - Use `agentwiki doc upload`/`doc publish`/`doc share` for Markdown docs.
   - Use `agentwiki sites upload` for `plan.html`.
   - Use AgentWiki MCP only when equivalent document/share/site capabilities
     are exposed in the active session.
   - Capture and report the returned URL, or report the exact skip reason.

In `--html` mode, write the primary `plan.html` after planning gates finish so
the HTML reflects the reviewed plan. If `--github` is also present, keep a
concise Markdown `plan.md` index for the requested repo-relative link.

## File Structure

### Overview Plan (plan.md)

All plan.md files must include YAML frontmatter. See `output-standards.md` for schema.
When `--html` is active, `plan.md` may be a concise index instead of the full
plan body. It should link to `plan.html`, summarize phases, and keep GitHub
issue metadata stable.

**Example plan.md structure:**
```markdown
---
title: "Session cache"
status: pending
priority: P1
size: M
human_effort: 3-5h
blocks: [260115-0900-user-dashboard]
sources:
  - "tracker: github-issue:acme/app#123"
authoritative: "tracker: github-issue:acme/app#123"
---

# Session cache

## Overview

What this plan delivers, and the current code it builds on (`file:line`).

## Requirements

- R1: `getSession(id)` returns the cached session for 300 s after it was loaded; after that it reloads from the store.
- R2: an unknown id returns `null` and is not cached.
- R3: `invalidate(id)` drops the entry at once; the next call reloads.

## Cross-Plan Dependencies

| Relationship | Plan | Status |
|-------------|------|--------|
| Blocks | `260115-0900-user-dashboard` | pending |

## Phases

| Phase | Name | Status |
|-------|------|--------|
| 1 | [Cache store](./phase-01-store.md) | Pending |
| 2 | [Wire the cache into sessions](./phase-02-wiring.md) | Pending |

<!-- Link text must be human-readable names (not filenames).
     Bad:  [phase-01-setup.md](./phase-01-setup.md)
     Good: [Setup Environment](./phase-01-setup.md)
     Status cell: Pending | In Progress | Completed | Cancelled, the phase front matter's value in title case. -->

## Out of scope

- Changes to existing behavior the request did not ask for, noted for later.

## Decisions

### Session store
- Chosen: in-process LRU
- Alternatives: Redis; no cache
- Why: the issue asks for no new infrastructure
- Review later: yes
```

A phase file carries `touches` and `acceptance` in its front matter (field rules in [plan-contract.md](./plan-contract.md)):

```yaml
---
phase: 1
title: "Cache store"
status: pending
dependencies: []
touches:
  - src/session-cache.js
  - test/session-cache.test.js
acceptance:
  - npm test
  - npm run lint
---
```

Reference rules:
- Reference plans by directory name under `./plans/`.

**Guidelines:**
- Keep generic and under 80 lines
- List each phase with status/progress
- Link to detailed phase files
- Key dependencies

### Phase Files (phase-XX-name.md)
Fully respect the `./docs/conventions/code-standards.md` file.
Use the phase template in `SKILL.md` ("Canonical Phase File Template"). Add `## Context Links`, `## Key Insights` or `## Security Considerations` when the phase needs them.

### Deep / TDD Extensions

When `--deep` is used, add:
- a file inventory table with action, rough size, and test impact
- a test scenario matrix for critical, high, and medium paths
- a dependency map that calls out links to other phases

When `--tdd` is used, add:
- a **Tests Before** section for regression coverage written first
- a **Refactor** section describing the protected code changes
- a **Tests After** section for new behavior introduced in that phase
- a regression gate listing the compile/test command that must pass

## Cross-Plan Dependency Detection

During the pre-creation scan, detect and mark blocking relationships between plans:

1. **Scan** — Read `plan.md` frontmatter of each unfinished plan (status != `completed`/`cancelled`)
2. **Compare scope** — Check overlapping files, shared dependencies, same feature area
3. **Classify relationship:**
   - New plan needs output of existing plan → new plan `blockedBy: [existing-plan-dir]`
   - New plan changes something existing plan depends on → existing plan `blockedBy: [new-plan-dir]`, new plan `blocks: [existing-plan-dir]`
   - Mutual dependency → both plans reference each other in `blockedBy`/`blocks`
4. **Bidirectional update** — When relationship detected, update BOTH `plan.md` files' frontmatter
5. **Ambiguous?** → Use `AskUserQuestion` with header "Plan Dependency", present detected overlap, ask user to confirm relationship type (blocks/blockedBy/none)

**Frontmatter fields**:
```yaml
blockedBy: [260301-1200-auth-system]            # Same-scope dependency
blocks: [260228-0900-user-dashboard]       # Plan(s) this one blocks
```

**Status interaction:** Bare refs resolve inside `./plans/`. Missing refs should warn and show `not found`, not hard-fail the plan.

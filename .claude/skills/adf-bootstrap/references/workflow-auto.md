# Auto Workflow (`--auto`) — Explicit Opt-In

**Thinking level:** Ultrathink
**User gates:** Design approval only. All other phases proceed automatically because the user explicitly selected `--auto`.

## Step 1: Research

Spawn multiple `researcher` subagents in parallel:
- Explore request, idea validation, challenges, best solutions
- Keep every report ≤150 lines

No user gate — proceed automatically.

## Step 2: Tech Stack

1. Use `planner` + multiple `researcher` subagents in parallel for best-fit stack
2. Write tech stack to `./docs` directory

No user gate — auto-select best option.

## Step 3: Wireframe & Design

1. Use `ui-ux-designer` + `researcher` subagents in parallel:
   - Research style, trends, fonts (predict Google Fonts name, NOT just Inter/Poppins), colors, spacing, positions
   - List the assets the design needs (logo, icons, images) and where each comes from
2. `ui-ux-designer` creates:
   - Design system at `./docs/design/design-system/` (design principles, tokens, catalog, themes)
   - Wireframes in HTML at `./docs/design/wireframes/`
3. If no logo provided: draft an SVG logo as a hand-written SVG file or ask the user for one
4. Screenshot wireframes with Playwright (`npx playwright install chromium` once, then `npx playwright screenshot <url> <file>`) → save to `./docs/design/wireframes/`

**Gate:** Ask user to approve design. Repeat if rejected.

**Image tools:** open images and screenshots with `Read` to check them; logos and icons are SVG written by hand or come from the user.

## Step 4: Planning

Activate **adf-plan** skill: `/adf-plan --auto <requirements>`
- Planning skill auto-detects complexity and picks appropriate mode
- Creates plan directory using `## Naming` pattern
- Overview at `plan.md` (<80 lines) + `phase-XX-*.md` files

No user gate after planning in explicit auto mode — proceed to implementation.

## Step 5: Implementation → Final Report

Load `references/shared-phases.md` for remaining phases.

Activate **adf-cook** skill: `/adf-cook --auto <plan-path>`
- Skips cook review gates because `--auto` was explicitly requested
- Auto-approves if score≥9.5 and 0 critical issues
- Continues through all phases without stopping

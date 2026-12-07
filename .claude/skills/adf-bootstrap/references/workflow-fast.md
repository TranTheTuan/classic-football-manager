# Fast Workflow (`--fast`)

**Thinking level:** Think hard
**User gates:** Fast pre-planning path, then normal cook review gates.

## Step 1: Combined Research & Planning

All research happens in parallel, then feeds into planning:

**Parallel research batch** (spawn these simultaneously):
- 2 `researcher` subagents (max 5 sources each): explore request, validate idea, find solutions
- 2 `researcher` subagents (max 5 sources each): find best-fit tech stack
- 2 `researcher` subagents (max 5 sources each): research design style, trends, fonts, colors, spacing, positions
  - Predict Google Fonts name (NOT just Inter/Poppins)
  - List the assets the design needs (logo, icons, images) and where each comes from

Keep all reports ≤150 lines.

## Step 2: Design

1. `ui-ux-designer` subagent analyzes research, creates:
   - Design system at `./docs/design/design-system/` (design principles, tokens, catalog, themes)
   - Wireframes in HTML at `./docs/design/wireframes/`
2. If no logo provided: draft an SVG logo as a hand-written SVG file or ask the user for one
3. Screenshot wireframes with Playwright (`npx playwright install chromium` once, then `npx playwright screenshot <url> <file>`) → save to `./docs/design/wireframes/`

**Image tools:** open images and screenshots with `Read` to check them; logos and icons are SVG written by hand or come from the user.

No design gate in fast mode — proceed directly to planning.

## Step 3: Planning

Activate **adf-plan** skill: `/adf-plan --fast <requirements>`
- Skip research (already done above)
- Read codebase docs → create plan directly
- Plan directory using `## Naming` pattern
- Overview at `plan.md` (<80 lines) + `phase-XX-*.md` files

No pre-implementation gate here — hand off to cook, which keeps review gates unless the user separately asked for `--auto`.

## Step 4: Implementation → Final Report

Load `references/shared-phases.md` for remaining phases.

Activate **adf-cook** skill: `/adf-cook <plan-path>`
- Skips redundant research because planning already happened
- Keeps cook review gates; add `--auto` only when the user explicitly asked for autonomous bootstrap
- Continues according to normal cook mode

**Note:** Fast mode optimizes setup speed, not approval bypass. Use `git-manager` only after normal cook completion.

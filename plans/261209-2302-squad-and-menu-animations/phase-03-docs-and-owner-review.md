---
phase: 03
title: "Docs and owner review"
status: in-review
size: S
human_effort: 1h
dependencies: [02]
touches:
  - docs/design/design-system/design-principles.md
  - docs/design/design-system/component-catalog.md
acceptance:
  - cd app && flutter test
---

# Phase 03: Docs and owner review

## Overview
Docs describe the motion rules; the owner tries the build. Size S: text only.

## Requirements
Covers R1-R9 (documentation).

## Architecture
None.

## Changes
- `design-principles.md`: a principle "Motion" with the R1 durations and curves, R2 reduced motion, and where motion is used (menu, lineup).
- `component-catalog.md`: rows for `Shake` and the motion tokens; update the NavRail and FormationPitch rows.

## Implementation Steps
- [x] 1. Principles and catalog.
- [ ] 2. Ask the owner to run the app (`flutter run`), open the menu and swap players; record timing changes as a follow-up. Phase stays `in-review` until they answer.

## Tests
- Docs only; the acceptance command confirms no regression.

## Success Criteria
- [ ] Docs match the build; owner has tried it.

## Risk Assessment
None.

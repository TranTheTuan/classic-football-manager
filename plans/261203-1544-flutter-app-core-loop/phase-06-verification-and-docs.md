---
phase: 06
title: "Verification and docs"
status: in-review
priority: P1
size: S
human_effort: 2h
dependencies:
  - 05
touches:
  - app/test/**
  - app/README.md
  - README.md
  - docs/**
  - docs/design/design-system/component-catalog.md
acceptance:
  - cd core && dart analyze
  - cd core && dart test
  - cd app && flutter analyze
  - cd app && flutter test
  - cd app && flutter build web
---

# Phase 06: Verification and docs

## Overview
End-to-end check, owner design review against the mockups, docs and catalog update. Size S.

## Requirements
Covers R19, R20 and the plan-level acceptance.

## Architecture
No new code except a season smoke test and fixes found in review.

## Changes
- `app/test/flow/season_flow_test.dart` (create): drives the controller (and one widget flow) through a full 30-round season and end-of-season.
- `app/README.md` (create): how to run (`export PATH=$HOME/flutter/bin:$PATH`, `flutter run -d chrome`), structure.
- `README.md`, `docs/architecture/system-architecture.md`, `docs/architecture/codebase-summary.md`, `docs/requirements/roadmap.md`, `docs/requirements/srs.md` (modify): app layer, UI status, FR-UI-001 progress.
- `docs/design/design-system/component-catalog.md` (modify): statuses `beta` to `stable` for built components, real source paths.
- `docs/conventions/stack-notes.md` (modify): Flutter pitfalls found.

## Implementation Steps
- [x] 1. Season smoke test; fix what it finds.
- [x] 2. Run in Chrome at 844 x 390 and at a larger size; take screenshots of each screen next to its mockup for the owner.
- [ ] 3. Owner review: list differences from the mockups, fix or record them as accepted. (Screenshots are in docs/design/mockups/core-loop/app/; waiting for the owner.)
- [x] 4. Update docs and the catalog; run the full acceptance list.

## Tests
Season flow test (R17, R19): 30 rounds, then next season; table points total equals 3 x decisive + 2 x draws each season; user lineup stays valid before each round.

## Success Criteria
- [x] All acceptance commands pass.
- [ ] Owner has seen each screen running and approved or listed changes.
- [x] Docs match the code (commands, structure, status).

## Risk Assessment
Visual review may add rounds of tweaks: batch them into one pass. Anything bigger than a tweak (new screen, new interaction) is a new plan.

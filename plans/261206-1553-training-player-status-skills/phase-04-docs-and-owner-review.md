---
phase: 04
title: "Docs and owner review"
status: in-review
size: S
human_effort: 1h
dependencies: [03]
touches:
  - docs/requirements/**
  - docs/design/design-system/component-catalog.md
  - docs/architecture/**
  - app/README.md
acceptance:
  - cd core && dart test
  - cd app && flutter test
---

# Phase 04: Docs and owner review

## Overview
Bring the living docs in line with the feature and hand the screenshots to the owner. Size S: text only.

## Requirements
Covers R21.

## Architecture
None; documentation only.

## Changes
- `docs/requirements/prd.md` (modify): move training out of the out-of-scope list; add chips and player care to scope.
- `docs/requirements/srs.md` (modify): new FR rows `FR-TRAIN-*` and `FR-CARE-*` mapped to R2-R20; Player data model notes morale tiers; SeasonState schema v2.
- `docs/requirements/usecases/training/uc-train-001-run-training-session.md`, `docs/requirements/usecases/squad/uc-squad-00N-player-care.md` (create).
- `docs/design/design-system/component-catalog.md` (modify): ChipBar, player detail dialog, training screens.
- `docs/architecture/codebase-summary.md` (modify if present): new core modules and data file.
- `app/README.md` (modify): `training.json` asset.

## Implementation Steps
- [x] 1. Update PRD and SRS; continue existing ID series.
- [x] 2. Write the two use cases.
- [x] 3. Catalog and architecture notes.
- [ ] 4. Ask the owner to review `docs/design/mockups/training/app/`; set this phase `in-review` until they answer.

## Tests
- Docs only; the acceptance commands confirm nothing regressed.

## Success Criteria
- [x] No doc still says training is out of scope.
- [ ] Owner has the screenshot paths.

## Risk Assessment
None beyond keeping IDs stable.

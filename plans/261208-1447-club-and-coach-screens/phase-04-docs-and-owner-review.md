---
phase: 04
title: "Docs and owner review"
status: in-review
size: S
human_effort: 1h
dependencies: [03]
touches:
  - docs/requirements/**
  - docs/design/design-system/**
  - docs/architecture/**
  - app/README.md
acceptance:
  - cd core && dart test
  - cd app && flutter test
---

# Phase 04: Docs and owner review

## Overview
Living docs follow the feature; the owner reviews screenshots. Size S: text only.

## Requirements
Covers R24.

## Architecture
None; documentation only.

## Changes
- `docs/requirements/prd.md`: saved game, club identity, club and coach screens in scope.
- `docs/requirements/srs.md`: new `FR-SAVE-*`, `FR-CLUB-*`, `FR-COACH-*` rows (continue ID series), `SeasonState` schema 4, save file format, business rules for R4, R9, R13, R17.
- `docs/requirements/usecases/club/` (create): `uc-club-001-edit-club-and-kits.md`, `uc-club-002-view-club-statistics.md`.
- `docs/design/design-system/component-catalog.md` and `design-principles.md`: 7-item menu, Club and Coach screens, store cards, stats table.
- `docs/architecture/codebase-summary.md`: save store, stats and history in core.
- `app/README.md`: where the save lives, New game.

## Implementation Steps
- [x] 1. PRD and SRS.
- [x] 2. Use cases.
- [x] 3. Catalog, principles, architecture, README.
- [ ] 4. Give the owner `docs/design/mockups/club-manager/app/`; phase stays `in-review` until they answer.

## Tests
- Docs only; acceptance commands confirm no regression.

## Success Criteria
- [x] Docs describe saving, Club and Coach screens.
- [ ] Owner has the screenshot paths.

## Risk Assessment
None.

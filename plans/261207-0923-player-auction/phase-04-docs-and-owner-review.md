---
phase: 04
title: "Docs and owner review"
status: completed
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
Living docs follow the feature; owner reviews screenshots. Size S: text only.

## Requirements
Covers R17.

## Architecture
None; documentation only.

## Changes
- `docs/requirements/prd.md`: remove "auctions" from out of scope; add auction, cash and sell/release to scope.
- `docs/requirements/srs.md`: `FR-MONEY-*`, `FR-AUCT-*`, `FR-SQUAD-*` rows (continue ID series), SeasonState schema 3, business rules for R9, R10, R13, R16.
- `docs/requirements/usecases/transfer/uc-transfer-001-bid-in-auction.md`, `uc-transfer-002-sell-or-release-player.md` (create).
- `docs/design/design-system/component-catalog.md`: money tile, auction list, lot dialog, won popup, Offers tab.
- `docs/architecture/codebase-summary.md`: `transfer/` module, replay model.

## Implementation Steps
- [x] 1. PRD and SRS.
- [x] 2. Use cases.
- [x] 3. Catalog and architecture.
- [x] 4. Give the owner `docs/design/mockups/auction/app/`; phase stays `in-review` until they answer.

## Tests
- Docs only; acceptance commands confirm no regression.

## Success Criteria
- [x] No doc says auctions are out of scope.
- [x] Owner has the screenshot paths.

## Risk Assessment
None.

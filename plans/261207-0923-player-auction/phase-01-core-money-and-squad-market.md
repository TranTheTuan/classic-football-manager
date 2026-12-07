---
phase: 01
title: "Core money and squad market"
status: completed
size: M
human_effort: 1-2h
dependencies: []
touches:
  - data/balance.json
  - core/lib/src/model/balance.dart
  - core/lib/src/season/season_state.dart
  - core/lib/src/season/season_runner.dart
  - core/lib/src/transfer/squad_market.dart
  - core/lib/src/transfer/money_format.dart
  - core/lib/cfm_core.dart
  - core/test/**
acceptance:
  - cd core && dart analyze
  - cd core && dart test
---

# Phase 01: Core money and squad market

## Overview
Cash in the save, round prizes, sign/sell/release rules and the money formatter. Size M: schema bump plus a new module.

## Requirements
Covers R1, R2, R3 (formatter only), R13 (pendingSignings field, cap), R14 (sign rule), R15, R16.

## Architecture
- `SeasonState` schema 3: fields `cash` and `pendingSignings` (the `auction` field is added in phase 02 with its class). `fromJson` accepts 1, 2, 3; missing fields → `cash = startCash` (needs Balance, so take `startCash` as a named param `defaultCash` in `fromJson`, default 0, and the app passes it), `pendingSignings = []`. `start(..., cash:)`. `copyWith` covers new fields. `nextSeason` carries them.
- `season_runner._apply`: for the user club in `userClubs` add the prize by its result in that round. With several user clubs (tests only) use the first in `choices` order; document that cash belongs to one user club.
- `squad_market.dart`: enum `SquadCheck {ok, squadFull, tooFew, lastGoalkeeper, notFound}`; `canSign`, `signPending`, `canRemove`, `sellPlayer`, `releasePlayer`, all pure, returning a new `SeasonState`, and throwing `StateError` when the check is not ok.
- `money_format.dart`: `String formatMoney(int)` per R3 (shared by app).

## Changes
- `data/balance.json`, `balance.dart` (modify): `finance` and `squad` blocks (and `auction` block keys can be added now) as in plan Contracts; required-key list updated.
- `season_state.dart`, `season_runner.dart` (modify).
- `transfer/squad_market.dart`, `transfer/money_format.dart` (create); export from `cfm_core.dart`.

## Implementation Steps
- [x] 1. Balance keys and validation.
- [x] 2. Schema 3 fields, JSON, copyWith, nextSeason.
- [x] 3. Round prize in `_apply`.
- [x] 4. Squad market functions and money formatter.
- [x] 5. Tests, analyze.

## Tests
- `core/test/season/season_state_test.dart` (modify): v2 JSON loads with default cash and empty pending; v3 round-trip.
- `core/test/transfer/squad_market_test.dart` (create): sell adds value and removes; release adds nothing; min 16 boundary (17 ok, 16 blocked); only GK blocked; sign at 25 ok, at 26 blocked.
- `core/test/season/prize_test.dart` (create) or extend runner test: win/draw/loss prizes for the user club, AI clubs untouched.
- `core/test/transfer/money_format_test.dart`: 5000000 → 5M, 2500000 → 2.5M, 1250000 → 1.25M, 850999 → 850K, 999 → 999.

## Success Criteria
- [x] Analyze and all core tests pass; golden vectors unchanged (prizes do not touch match results).

## Risk Assessment
- `fromJson` default cash needs a Balance value; passing `defaultCash` keeps `SeasonState` free of Balance.

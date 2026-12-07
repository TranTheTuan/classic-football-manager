---
phase: 01
title: "Core care and training rules"
status: completed
size: M
human_effort: 2-3h
dependencies: []
touches:
  - core/lib/**
  - core/test/**
  - data/balance.json
  - data/training.json
acceptance:
  - cd core && dart analyze
  - cd core && dart test
---

# Phase 01: Core care and training rules

## Overview
Pure Dart rules for chips, morale tiers, player care, training and the state schema v2. Size M: several new small files, one change to the round runner, no engine math change.

## Requirements
Covers R2-R15 and the Contracts section of plan.md.

## Architecture
- All numbers come from `balance.json` (`care.*`, `training.*`); exercises come from `TrainingCatalogue` parsed from `data/training.json`. No `dart:io` in `lib/`.
- `train` and `applyCare` are pure: new `SeasonState` out, input untouched. Only the target club's players change.
- RNG per R14; inside a player's fork, for each exercise in order: `chance(gainPerMille[intensity])`, then if hit `pick(exercise.skills)`. Always consume the same draws whether or not the skill is capped, so results stay stable.
- Morale drop (R6) runs in `season_runner._apply` after condition/injury updates, for clubs in `choices`, using `PlayedMatch.result.ratings`. `playRound` passes the set of user club ids into `_apply`. With empty `choices` the output is byte-identical to today (golden and balance tests stay green).
- Attributes change via a new `Attributes.copyWithValue(String name, int value)` (or `copyWith`); keep `Balance.attributeNames` order.

## Changes
- `data/balance.json` (modify): add `care` and `training` blocks.
- `data/training.json` (create): the 12 exercises from plan.md.
- `core/lib/src/model/balance.dart` (modify): validate the new keys.
- `core/lib/src/model/attributes.dart` (modify): add a copy-with-one-value helper.
- `core/lib/src/model/chips.dart` (create): `CareAction`, `Chips`.
- `core/lib/src/model/morale.dart` (create): `MoraleTier`, `moraleTier`, `moraleValue`.
- `core/lib/src/season/player_care.dart` (create): `canApplyCare`, `applyCare`, `refillChips`.
- `core/lib/src/training/exercise.dart` (create): `Intensity`, `Exercise`, `TrainingCatalogue`.
- `core/lib/src/training/training.dart` (create): `sessionCost`, `train`, `TrainingReport`.
- `core/lib/src/season/season_state.dart` (modify): `chips`, `trainingSessions`, schema v2, v1 read.
- `core/lib/src/season/season_runner.dart` (modify): morale drop for `choices` clubs.
- `core/lib/cfm_core.dart` (modify): exports.

## Implementation Steps
- [x] 1. Add balance keys and `data/training.json`; extend `Balance.fromJson` validation; `TrainingCatalogue.fromJson` rejects unknown skill names, categories, intensities, duplicate ids and a wrong `schemaVersion` with `FormatException`.
- [x] 2. `Chips`, `CareAction`, `MoraleTier` helpers.
- [x] 3. `SeasonState` fields, JSON v2, v1 read, `start(chips:)`, `nextSeason` carry-over.
- [x] 4. `player_care.dart` per R3, R5, R7, R2 refill.
- [x] 5. `training.dart` per R10-R15.
- [x] 6. Morale drop in `playRound` per R6.
- [x] 7. Export, `dart analyze`, `dart test`.

## Tests
- `core/test/model/chips_morale_test.dart`: tier boundaries 49/50/84/85; tier values; Chips add/spend/JSON.
- `core/test/season/player_care_test.dart`: R3 heal only when injured and chips >= 5, bans untouched; R5 up one tier, refused at High; R7 +15 capped at 100, refused at 100; refill +10; StateError when not allowed; other clubs untouched.
- `core/test/training/training_test.dart`: cost sum (R11); skip injured and too tired, condition floor 0 (R13); cap 99 (R12); same seed same report, different session counter different draws (R14); counter unchanged when all skipped; ArgumentError cases (R10); veryHard always gains, a session of only veryHard exercises gains exactly n points for a player far from the cap.
- `core/test/season/season_json_test.dart` (modify): v2 round trip with chips and sessions; v1 JSON loads with zeros; version 99 still rejected.
- `core/test/season/season_test.dart` (modify): with user `choices`, a player rated < 60 drops a tier and one rated >= 60 does not; without choices morale is unchanged.
- Catalogue test: the shipped `data/training.json` parses, has 12 exercises, 4 per category.

## Success Criteria
- [x] All new tests pass; existing golden vectors and balance tests unchanged.
- [x] `dart analyze` clean.

## Risk Assessment
- Changing `_apply` could shift golden output: keep the morale step a no-op when `choices` is empty and run the golden test.
- Ratings exist only for players who appeared; unused players keep morale.

---
phase: 02
title: "Serializable season state"
status: completed
priority: P1
size: S
human_effort: 1-2h
dependencies:
  - 01
touches:
  - core/lib/src/model/**
  - core/lib/src/season/**
  - core/test/model/**
  - core/test/season/**
  - docs/architecture/system-architecture.md
acceptance:
  - cd core && dart analyze
  - cd core && dart test
---

# Phase 02: Serializable season state

## Overview
Add JSON conversion for the types a save or a Flutter state layer needs. Size S: mechanical, plus tests.

## Requirements
Covers R6, R7, R8, R9.

## Architecture
- `Position` is stored by `name`. `Player.secondary` may be null. All values are ints, strings, lists, maps: no doubles.
- `SeasonState.toJson` = `{schemaVersion: 1, season, round, clubs, fixtures, results, yellows}`. `fixtures` is a list of rounds, each a list of `Fixture` maps; `results` is a list of `FixtureResult` maps (a result stores its fixture's round, homeId, awayId and the goals).
- `fromJson` checks `schemaVersion` first; a wrong one, a missing key or a wrong type throws `FormatException` (wrap `TypeError` and `NoSuchMethodError`-style failures).
- No equality operator on `SeasonState`; tests compare `jsonEncode` of `toJson()`.

## Changes
- `core/lib/src/model/attributes.dart`, `player.dart`, `club.dart` (modify): `toJson` / `fromJson`.
- `core/lib/src/season/fixtures.dart`, `table.dart` (modify): `Fixture` and `FixtureResult` JSON.
- `core/lib/src/season/season_state.dart` (modify): `toJson` / `fromJson` with the version constant.
- `docs/architecture/system-architecture.md` (modify): mention the state JSON shape and version.

## Implementation Steps
- [ ] 1. Model classes: JSON out and in, with strict parsing.
- [ ] 2. Fixture, FixtureResult and SeasonState JSON.
- [ ] 3. Tests (below); run the full suite.

## Tests
`core/test/season/season_json_test.dart`:
- R6, R8: play 10 rounds, `fromJson(jsonDecode(jsonEncode(toJson())))` re-encodes to the same JSON.
- R8: from the restored state, `playRound` produces the same results as from the original (result signatures equal).
- R7: wrong `schemaVersion`, missing `schemaVersion`, a missing `clubs` key and a string where an int is expected each throw `FormatException`.
- R6: a state at round 0 and a finished season both round-trip.
`core/test/model/model_test.dart`: `Player` with and without `secondary` round-trips with `==`.

## Success Criteria
- [ ] Acceptance commands pass.
- [ ] No new `dart:io` or `dart:math` in `core/lib`.

## Risk Assessment
Low. Risk: a field forgotten in JSON, which makes the restored state play differently; the behavior-equality test covers it. Schema changes later need a version bump and a migration, which belongs to the save/load plan.

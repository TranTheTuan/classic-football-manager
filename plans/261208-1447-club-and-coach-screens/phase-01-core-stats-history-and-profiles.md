---
phase: 01
title: "Core stats, history and profiles"
status: completed
size: M
human_effort: 2h
dependencies: []
touches:
  - core/lib/src/season/**
  - core/lib/src/model/**
  - core/lib/cfm_core.dart
  - core/test/**
acceptance:
  - cd core && dart analyze
  - cd core && dart test
---

# Phase 01: Core stats, history and profiles

## Overview
Pure Dart data for the feature: player season stats, club season stats, history at season end, schema 4, profiles and JSON for tactics and formation. Size M: several new models, one schema bump, no RNG change.

## Requirements
Covers R6, R14 (computation), R15, R16, R17 (data), and the Contracts in plan.md.

## Architecture
- `season/club_stats.dart` (create): `PlayerSeasonStats`, `BigWin {gf, ga, opponentId}`, `ClubSeasonStats`, `clubSeasonStats(results, clubId)`: walk results in order, track current and best win run and unbeaten run, biggest win by goal difference (ties: earlier match). Leaders (most apps, top scorer, most goals in a match) are a helper `leader(Map<String, int> byId)` returning `(id, n)?` with ties to the lower id and null when n = 0.
- `season/club_history.dart` (create): `SeasonSummary`, `CareerEntry`, `ClubHistory` with JSON and hand-written equality.
- `season/season_state.dart`: schema 4; fields `playerStats` (default `{}`), `history` (`ClubHistory?`); JSON per Contracts; schema 1-3 load with defaults; `copyWith` covers both. `nextSeason(seed, {historyClubId})` per Contracts: position from `table` (1-based), career totals add season stats of players currently in that club (name from the player), `playerStats` reset.
- `season/season_runner.dart`: after each match, fold `MatchResult.ratings` keys (apps) and goal events (`playerIds.first`) into `playerStats`; `best` = max(best, goals this match). No `Rng` call added.
- `model/club_profile.dart` (create): `ClubProfile`, `CoachProfile` with JSON and `copyWith`.
- `model/tactics.dart`: `toJson/fromJson` using enum names. `model/formation.dart`: `static const all` and `byName` (throws `FormatException` for unknown names).
- `renameClub(SeasonState, clubId, name)` in `season_state.dart` or a small helper file.
- Export new public types in `lib/cfm_core.dart`.

## Changes
- Files above; tests below.

## Implementation Steps
- [x] 1. Profiles, tactics JSON, `Formation.byName`.
- [x] 2. `PlayerSeasonStats` and recording in `playRound`.
- [x] 3. `clubSeasonStats` with runs and biggest win.
- [x] 4. History models, `nextSeason(historyClubId:)`, schema 4 JSON and old-schema loading.
- [x] 5. `renameClub`, exports, analyze and tests.

## Tests
- `test/season/club_stats_test.dart`: R14 runs and biggest win from hand-built results (W W D W L W W W → win run 3, unbeaten run 4); no win → `bigWin` null; leader ties to lower id; n = 0 → null.
- `test/season/player_stats_test.dart`: R15 after one played round every starter has apps 1 and scorers' goals match goal events; `best` keeps the max over two rounds.
- `test/season/club_history_test.dart`: R16 `nextSeason(historyClubId:)` appends one summary with the table position and adds career totals; `playerStats` empty after; history survives a second season.
- `test/season/season_state_test.dart` (modify or create): schema 4 round-trip equals; a schema 3 JSON loads with empty stats and null history.
- Existing golden match test still passes unchanged (stats recording must not change results).
- `test/model/club_profile_test.dart`: profiles, tactics and `Formation.byName` round-trip; unknown formation throws.

## Success Criteria
- [x] `dart analyze` clean and `dart test` green, golden vectors untouched.

## Risk Assessment
- Updating `playerStats` per match copies a map of about 400 entries per round: fine. If `playRound` is hot in balance tests, build the map once per round.
- Existing tests that assert `schemaVersion == 3` need updating to 4.

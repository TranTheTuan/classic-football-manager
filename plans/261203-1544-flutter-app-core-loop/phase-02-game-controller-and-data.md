---
phase: 02
title: "Game controller and data loading"
status: completed
priority: P1
size: M
human_effort: 1-2h
dependencies:
  - 01
touches:
  - app/lib/game/**
  - app/lib/main.dart
  - app/test/game/**
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test test/game
---

# Phase 02: Game controller and data loading

## Overview
The UI-free brain of the app: load data, start a game, hold the user's edits, play rounds, expose view data to screens. Size M: pure Dart logic with unit tests.

## Requirements
Covers R4, R5, R6, R7 (data side), R9 (swap rules), R11 (tactics state), R12, R17, R19 (controller tests).

## Architecture
- `GameData { Balance balance; NamePools names; }` loaded by `loadGameData(AssetBundle)`.
- `GameController(GameData data, {int? seed})` extends `ChangeNotifier`.
  - State: `seed`, `userClubId`, `SeasonState state`, `Lineup lineup`, `Tactics tactics`, `List<PlayedMatch> lastRound` (empty before round 1), `PlayedMatch? userMatch` (the user's match in `lastRound`).
  - `Club get userClub`; `List<Player>` squad with current availability.
  - `List<LineupIssue> get issues` = `lineup.validate(userClub.players, state.round)`; `bool get canPlay` = no issues and season not over.
  - `Fixture? get nextFixture`; `Club opponent`; strengths via `lineupStrength` (user: current lineup; opponent: `autoLineup` strength).
  - `List<String> get lastFive` (W/D/L of the user club's finished fixtures, newest last).
  - `int get position` (user club row index + 1 in `state.table`).
  - Edit API: `swapSlots(i, j)`, `swapStarterWithBench(slot, benchId)`, `setFormation(Formation)`, `setTactics(Tactics)`; each returns `LineupIssue?`-style result: null on success, or the first issue when rejected (state unchanged). The bench order list (all non-starters, user-ordered) is part of the state; `lineup.bench` = first 7 available ids of it.
  - `playRound()`: calls `cfm_core.playRound` with `choices: {userClubId: TeamChoice(lineup: lineup, tactics: tactics)}` and seed `seed * 1000 + state.season`; stores results; after the round, drops injured or suspended players from the XI by re-filling those slots with `autoLineup` for the new round so the next lineup stays valid (and keeps user picks for healthy slots).
  - `startNextSeason()` when `state.isOver`: `state.nextSeason(seed + season)`, lineup refilled.
- New game: `generateWorld(seed)`; user club = median `lineupStrength` (ties by club id); lineup `autoLineup(f442)`; tactics default.
- Time is only used in `main.dart` to pick the seed; the controller takes the seed as a parameter.

## Changes
- `app/lib/game/game_data.dart`, `game_controller.dart`, `lineup_editing.dart` (create): splitting along those boundaries to stay near 200 lines.
- `app/lib/main.dart` (modify): load data, create the controller, provide it to the app (an `InheritedNotifier` or passing through constructors; no package).

## Implementation Steps
- [x] 1. Data loading and controller skeleton with new game.
- [x] 2. Derived view data (next fixture, strengths, last five, position, status counts).
- [x] 3. Lineup editing with validation and rejection.
- [x] 4. playRound with choices and the post-round lineup repair.
- [x] 5. Season end and next season.
- [x] 6. Tests; run.

## Tests
`app/test/game/game_controller_test.dart` (data loaded from the repo's `data/` files via `File`, not assets):
- R6: new game gives 16 clubs, a user club of median strength, a valid lineup.
- R9: swapping bench and starter works; swapping an injured bench player in is rejected and state is unchanged; moving a non-goalkeeper into slot 0 is rejected.
- R12: with the same seed and the same edits two controllers produce identical tables after 5 rounds; changing tactics changes the user match's `homeTactics` or `awayTactics`.
- R12: after a round in which a starter got injured, `issues` is empty and the next round plays.
- R17: after 30 rounds `state.isOver`, `canPlay` is false; `startNextSeason` resets to round 0 and `canPlay` is true.
- R7: `lastFive` has at most 5 entries and matches results.

## Success Criteria
- [x] Acceptance commands pass.
- [x] A 30-round season plays through the controller without exception for 5 seeds.

## Risk Assessment
Lineup repair after injuries is the subtle part: keep it a small pure function with its own test. Controller must not mutate core objects (all immutable already).

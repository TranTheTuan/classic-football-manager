---
phase: 2
title: "Live match, round split, AI reaction, friendly entry"
status: in-review
size: M
human_effort: 2-3h
dependencies: [1]
touches:
  - core/lib/src/season/**
  - core/lib/src/ai/**
  - core/lib/src/match/live_match.dart
  - core/lib/cfm_core.dart
  - core/test/season/**
  - core/test/ai/**
  - core/test/match/**
acceptance:
  - cd core && dart analyze
  - cd core && dart test test/season test/ai test/match
  - cd core && dart test
---

# Phase 2: Live match, round split, AI reaction, friendly entry

## Overview
Give the app what it needs from core: a `LiveMatch` (session plus AI reaction), a round that keeps the user's match live while the rest of the league is simulated, and a friendly entry point with no season. Size M: new types in two modules, no contract change to `playRound`.

## Requirements
Covers R7, R8, R9, R10.

## Architecture
- `LiveMatch` (`core/lib/src/match/live_match.dart`): `LiveMatch(MatchSession session, Side userSide, Balance b)`. `advanceTo(target)` splits at minutes 60 and 75: advance to each reaction minute that lies in `(minute, target]`, apply `aiReact` for the non-user side through `session.apply`, then continue. The AI change is a tactics-only `MatchChange`; it does not use a sub. Getter `aiSide`.
- `aiReact(Tactics, int own, int opp)` in `core/lib/src/ai/ai_tactics.dart`: moves `mentality` by one step toward attacking when `own < opp`, toward defensive when `own > opp`, unchanged when level; clamped. Other tactic fields unchanged.
- `startRound(...)` and `finishRound(...)` in `season_runner.dart` (or `live_round.dart` if the file passes about 200 lines): extract a private `_matchInput(fixture, index, round, choices, byId, b)` from `playRound` so both paths build inputs the same way and use `roundRng.fork('m$m')` for the seed. `RoundInProgress` holds the state, round, the already played non-user `PlayedMatch`es keyed by fixture index, the user fixture index, the `LiveMatch`, the user's kickoff lineups and tactics. `finishRound` builds the user's `PlayedMatch` from `session.result()` and calls the existing `_apply` with all played matches in fixture order and `{userClubId}`.
- `startFriendly(TeamSheet user, TeamSheet friend, Side userSide, int seed, Balance b)`: creates the `MatchInput` with both sheets' players copied with `condition: 100`, returns a `LiveMatch`. No `SeasonState` involved.

## Changes
- `core/lib/src/match/live_match.dart` (create)
- `core/lib/src/ai/ai_tactics.dart` (modify): add `aiReact`.
- `core/lib/src/season/season_runner.dart` (modify): extract `_matchInput`; add `startRound`, `finishRound`, `RoundInProgress`, `startFriendly` (or a new file next to it).
- `core/lib/cfm_core.dart` (modify): exports.
- Tests: `core/test/match/live_match_test.dart`, `core/test/season/live_round_test.dart`, `core/test/ai/ai_react_test.dart` (create).

## Implementation Steps
- [x] 1. Write the tests below first.
- [x] 2. Extract `_matchInput` from `playRound`; run season tests unchanged.
- [x] 3. Add `aiReact`, `LiveMatch`, then `startRound`/`finishRound`, then `startFriendly`.

## Tests
- R7: `startRound` then run the live match to the end then `finishRound` returns a `SeasonState` and `PlayedMatch` list equal to `playRound` with the same choices (all fixtures, results, conditions, prize).
- R7: `finishRound` before full time throws `StateError`.
- R8: `advanceTo` in different chunkings gives the same result; at 60' a trailing AI becomes more attacking, a leading one more defensive, a level one unchanged; no change after the clamp.
- R8: with `LiveMatch` the AI side's change appears only for minutes after 60 and 75.
- R10: `startFriendly` with the same seed gives the same result twice; a state-free call leaves the supplied `Player` objects unchanged (condition copies).
- R9: user `PlayedMatch` lineups are the kickoff ones even after a live sub.

## Success Criteria
- [x] Equivalence with `playRound` holds for several seeds and rounds.
- [x] `dart analyze` and `dart test` pass.

## Risk Assessment
- Fixture order in `state.results`: the user's `PlayedMatch` must keep its original index, or table tie-breaks and history change.
- Any shared mutable helper in `_apply` for "user clubs" must still only see `{userClubId}`.

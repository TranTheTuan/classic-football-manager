---
phase: 1
title: "Resumable match session"
status: in-review
size: L
human_effort: 3-5h
dependencies: []
touches:
  - core/lib/src/match/**
  - core/lib/cfm_core.dart
  - core/test/match/**
acceptance:
  - cd core && dart analyze
  - cd core && dart test test/match
  - cd core && dart test
---

# Phase 1: Resumable match session

## Overview
Turn the body of `simulate` into a stateful `MatchSession` that can be advanced minute by minute and changed between minutes. Size L: it rewrites the frozen 263-line engine function under golden vectors.

## Requirements
Covers R1, R2, R3, R4, R5, R6.

## Architecture
- `MatchSession` owns what the local variables and closures of `simulate` own today: both `_Team`s, `Rng`, `goals`, `stats`, `bans`, `events`, `minute`, `end`. The closures `emit`, `removeOrSub`, `pickWeighted`, `applyHalftime` become private methods. The per-minute body becomes `_step(minute)`.
- Order of RNG draws must not change: validation, then `Rng(seed)`, then `stoppage = 1 + rng.nextInt(...)` at construction, then the kickoff event, then one `_step` per minute. This keeps golden vectors identical.
- `advanceTo(m)` runs `_step` for minutes `minute+1 .. min(m, end)`; when it reaches `end` it emits `fulltime` once. Halftime event and the scripted `applyHalftime` stay inside `_step(45)`.
- Changes apply between steps, so they affect minutes > the current minute only (R3). Live `Sub` emits `EventType.substitution` with key `sub.tactical`, `reason: 0`, at the current minute; a tactics change and a swap emit no core event (adding an event type would change the frozen interface); the app shows its own line after Confirm (R14).
- `check` clones nothing heavy: it simulates the ops on lightweight copies of the pitch order and bench ids and returns a `SideView` preview or a `ChangeIssue` (enum: `unknownOut`, `unknownIn`, `subLimit`, `sentOff`, `finished`, `sameSlot`). `apply` runs `check` and then mutates.
- Files (split by concern, each under about 200 lines): `match_session.dart` (the class), `match_change.dart` (`MatchChange`, `LineupOp`, `Sub`, `Swap`, `ChangeIssue`), `side_view.dart` (`SideView`, `PitchView`). `match_simulator.dart` keeps `simulate`, the rating helper and `_Team` (move `_Team` to the session file if it is only used there).
- The `team_ratings.dart` `PitchPlayer` stays as is; `moveTo` is reused by `Swap`.

## Changes
- `core/lib/src/match/match_session.dart` (create): the session.
- `core/lib/src/match/match_change.dart` (create): change model.
- `core/lib/src/match/side_view.dart` (create): read-only views.
- `core/lib/src/match/match_simulator.dart` (modify): `simulate` delegates to the session.
- `core/lib/cfm_core.dart` (modify): export the new types.
- `core/test/match/match_session_test.dart` (create): tests below.

## Implementation Steps
- [x] 1. Write the tests first (below); the equivalence and golden tests must pass against the old `simulate` before the refactor, then keep passing.
- [x] 2. Extract `MatchSession` with `advanceTo`/`result`; make `simulate` call it. Run golden and season tests.
- [x] 3. Add `SideView` and `check`/`apply` with `Sub`, `Swap`, tactics.
- [x] 4. Run `dart analyze`, `dart test`, and the statistical test once.

## Tests
- `match_session_test.dart`:
  - R1: `simulate` equals the session run to the end for 20 seeds; golden vectors unchanged.
  - R3: advancing in chunks of 1, 7 and 90 minutes gives identical results.
  - R3: a tactics change at 30' leaves all events at minutes <= 30 identical to the unchanged run.
  - R3: the same seed and the same change at the same minute give an identical result twice.
  - R4: sub at 30' emits a `substitution` event and the new player is on the pitch in `view`; invalid out, invalid in, over `maxSubs` (live plus scripted), sub of a sent-off player, change after full time: each returns the issue from `check` and `apply` throws and leaves `view` unchanged (all or nothing, including a valid first op followed by an invalid second).
  - R4: `Swap` of two pitch players changes their `slotPos` and later ratings.
  - R5: `view` lists 11 on the pitch at start and 10 after a straight red, and the bench shrinks after a sub.
  - R6: a scripted half-time change still applies.

## Success Criteria
- [x] All R1-R6 tests pass; golden file untouched.
- [x] `dart analyze` clean; no file over about 200 lines without a reason.

## Risk Assessment
- The refactor can change the order of RNG draws silently: the golden and chunking tests catch it. Do not "tidy" the order of draws.
- `check` previews must not mutate shared `Player` or `PitchPlayer` objects; copy lists and ids only.
- Unknown: if the stoppage draw order differs from the current code, vectors change; fix the code, not the vectors.

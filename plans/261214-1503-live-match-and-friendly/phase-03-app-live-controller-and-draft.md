---
phase: 3
title: "Live match controller and draft"
status: in-review
size: M
human_effort: 2-3h
dependencies: [2]
touches:
  - app/lib/game/**
  - app/lib/screens/home/home_screen.dart
  - app/test/game/**
acceptance:
  - cd app && $HOME/flutter/bin/flutter analyze
  - cd app && $HOME/flutter/bin/flutter test test/game
---

# Phase 3: Live match controller and draft

## Overview
App-side logic with no widgets: the clock, speed, pauses, the confirm-before-apply draft, and `GameController` hooks to start and finish the user's round. Size M: one new controller plus changes to `GameController` and the Home button.

## Requirements
Covers R11, R13, R14 (state and events only), R15.

## Architecture
- `LiveMatchController` (`app/lib/game/live_match_controller.dart`, ChangeNotifier): wraps a core `LiveMatch`. State: `minute`, `speed` (1 or 2), `paused`, `pauseReason` (`none`, `manual`, `halftime`, `goal`, `redCard`), `finished`. A `Timer.periodic` with `tick = 2500 ms / speed` (constructor takes the base duration for tests) calls `live.advanceTo(minute + 1)`; after each step it checks the new events for the auto-pause rules (R11: minute 45, any goal, red for the user's side). `resume()`, `pause()`, `setSpeed()`, `skipToEnd()`. The timer is cancelled in `dispose` and when finished.
- Draft: `MatchDraft` (`app/lib/game/match_draft.dart`) holds `List<LineupOp> ops` and `Tactics tactics`, a computed `SideView preview` (via `session.check`), `dirty` (ops not empty or tactics differ from live). Methods: `trySub(out, in)` and `trySwap(a, b)` return a `ChangeIssue?` (null when accepted and added); `setTactics`; `cancel()`; `confirm()` runs `session.check` then `apply` for the user's side, returns a `ChangeIssue?`, and on any failure rebuilds the draft from live. After a successful confirm it adds app-side feed lines ("Tactics changed", "Positions changed") for the user's side; substitutions come from the engine events.
- Feed helpers: `feedFor(Side)` returns the notable events of one side (reuse `isNotable` from `match_playback.dart`) plus the app-side lines; `commentary` returns the latest notable event text across both sides (reuse `describeEvent` from `event_text.dart`).
- `GameController`: `startMatch()` (replaces `playRound()` for the UI) calls `core.startRound` with the user's `TeamChoice`, stores `rip` and a `LiveMatchController`, but does not change `state` or `lastRound`; `finishMatch()` calls `core.finishRound`, sets `state`, `lastRound`, repairs the draft as `playRound` does and notifies. `playRound()` stays for tests that use it. `liveMatch` getter. A friendly start is added in phase 5.
- Home: "Play round" calls `startMatch()` then pushes `/match`.
- The match is not saved: `AutoSave` listens to `GameController`; `startMatch` must not notify in a way that saves a different state (state unchanged, so a save is harmless).

## Changes
- `app/lib/game/live_match_controller.dart` (create)
- `app/lib/game/match_draft.dart` (create)
- `app/lib/game/game_controller.dart` (modify): `startMatch`, `finishMatch`, `liveMatch`.
- `app/lib/screens/home/home_screen.dart` (modify): call `startMatch`.
- `app/test/game/live_match_controller_test.dart`, `app/test/game/match_draft_test.dart` (create).

## Implementation Steps
- [x] 1. Write the tests first; use a fake timer via the injectable tick and `fakeAsync` or manual `advance` calls.
- [x] 2. `MatchDraft`, then `LiveMatchController`, then the `GameController` hooks.
- [x] 3. Home button; keep existing tests green (update those that expect `playRound` then `/match`).

## Tests
- R11: at 1x one `tick` advances one minute, at 2x half the wait; pausing stops advances; `skipToEnd` finishes; auto-pause at 45', on a goal and on the user's red card with the right `pauseReason`; resume continues.
- R13: a sub or swap added to the draft leaves the session `view` and the match events unchanged; `cancel` restores; `confirm` applies once at the current minute; stale draft (player injured before confirm) returns an issue and applies nothing; `dirty` toggles correctly.
- R15: after `startMatch` the `SeasonState` equals the one before; `finishMatch` before full time throws; after it the round counter advances and the result equals `playRound`'s for the same inputs.

## Success Criteria
- [x] Controller tests pass; no widget code in this phase.
- [x] Flutter analyze clean.

## Risk Assessment
- Timer tests: a repeating `Timer` does not block `pumpAndSettle` (stack notes); always dispose.
- Backgrounding the app must not run the clock in a burst: the clock counts timer ticks, and a paused app simply gets fewer ticks.

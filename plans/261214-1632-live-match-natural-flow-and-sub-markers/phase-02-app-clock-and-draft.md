---
phase: 2
title: "Clock without pause, arrangement draft"
status: completed
size: M
human_effort: 3-4h
dependencies: [1]
touches:
  - app/lib/game/live_match_controller.dart
  - app/lib/game/match_draft.dart
  - app/lib/game/game_controller.dart
  - app/test/game/**
acceptance:
  - cd app && $HOME/flutter/bin/flutter analyze
  - cd app && $HOME/flutter/bin/flutter test test/game
---

# Phase 2: Clock without pause, arrangement draft

## Overview
Remove pause, speed, skip and the auto-pauses from the controller, and rebuild `MatchDraft` as a target arrangement. Size M: logic with a diff-to-ops algorithm; no widgets.

## Requirements
Covers R1, R2, R5, R6, R7, R8, R9.

## Architecture
- `LiveMatchController`: delete `PauseReason`, `pause`, `paused`, `speed`, `pauseClock`, `resume`, `setSpeed`, `skipToEnd`. The timer starts in the constructor (`autoStart`, `baseTick` stay for tests) and `step()` plays one minute; at full time it stops the timer and cancels the draft. Add `@visibleForTesting void playOut()` that advances to the end and notifies (tests only).
- `MatchDraft` holds: `List<String?> slots` (by kickoff slot index, from `view.pitch`; null for a sent-off slot), `List<String> bench` (live bench ids, then draft-removed starters take the place of the bench player they swapped with), `Tactics? tactics`, plus a snapshot of the live view taken when the draft was last reset. Getters: `dirty` (slots differ from live, bench order is ignored, or tactics differ), `incoming`, `outgoing`, `changedSlots`, `subsLeft` (`live.subsLeft - incoming.length`), `frozenOff` (`live.subbedOff`), `subbedOn` (`live.subbedOn`).
- `ChangeIssue? swapEntries(Entry a, Entry b)` where an entry is a pitch slot index or a bench player id: applies R6 to a copy, computes `ops` (R8), runs `session.check`; on an issue returns it and keeps the arrangement. `setTactics`, `cancel`, `confirm` as before; `confirm` re-checks against the live state (stale draft: nothing applied, issue returned, draft rebuilt).
- `opsFor(liveSlots, targetSlots)` is a pure top-level function (R8), unit-tested on its own: pairing by target slot first, swaps by cycle in slot order.
- The draft keeps a listener hook as today so the controller notifies the UI.
- `GameController`: `startMatch`/`startFriendly` unchanged.

## Changes
- `app/lib/game/live_match_controller.dart` (modify), `app/lib/game/match_draft.dart` (rewrite), `app/lib/game/match_draft_ops.dart` (create, the pure function).
- `app/test/game/live_match_controller_test.dart` (modify), `app/test/game/match_draft_test.dart` (create).

## Implementation Steps
- [x] 1. Write the tests first (below); delete the pause, speed and skip tests.
- [x] 2. `opsFor`, then `MatchDraft`, then the controller changes.

## Tests
- R1: the controller has no pause API; a step plays one minute with no pause at 45', a goal or a red card; the timer test pumps 2500 ms per minute and keeps counting past minute 45.
- R8 `opsFor`: one sub in the same slot gives one `Sub`; incoming target slot differs from the outgoing slot gives `Sub` plus one `Swap`; two subs and a position swap; a pure swap of two players gives one `Swap`; identity gives nothing.
- R6/R7: bench player onto a pitch slot (arrangement changes, session does not); take A off for B, then drag A onto B (back to live, `dirty` false, no incoming or outgoing); take A off for B, drag A onto Y: A in Y's slot, B still on the pitch, Y on the bench, `incoming` = {A}, `outgoing` = {Y} and the confirm uses one substitution.
- R6: a refused drag (goalkeeper swap, no subs left, dropping on a sent-off slot, dragging a frozen player) returns the issue and leaves the arrangement as it was.
- R8/R9: confirm applies once at the current minute; the session's pitch equals the target; events show the substitutions; stale draft (a player drafted out got injured meanwhile) applies nothing and rebuilds.
- The `subsLeft` of the draft counts incoming players only.

## Success Criteria
- [x] All new and updated `test/game` tests pass; analyze clean.

## Risk Assessment
- The pairing rule must give a valid sequence for every arrangement the UI can make; a randomised test over many arrangements compares the result of `apply` with T.
- Goalkeeper: the GK slot may only change through a `Sub`; a target that moves the GK slot through a swap is refused with `goalkeeperSwap` (as `check` already does).

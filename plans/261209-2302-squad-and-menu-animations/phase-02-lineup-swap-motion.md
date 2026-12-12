---
phase: 02
title: "Lineup swap motion"
status: completed
size: M
human_effort: 2h
dependencies: [01]
touches:
  - app/lib/ui/formation_pitch.dart
  - app/lib/screens/squad/lineup_tab.dart
  - app/lib/ui/shake.dart
  - app/test/screens/squad_test.dart
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test
---

# Phase 02: Lineup swap motion

## Overview
Players move, appear and refuse with motion instead of jumping. Size M: re-keying the pitch children touches drag-and-drop behaviour.

## Requirements
Covers R2, R5-R10.

## Architecture
- `FormationPitch`: `slotBuilder` keeps its signature; add an optional `String Function(int slot)? keyOf` and `String? still` (id that must not animate). Each slot child becomes `AnimatedPositioned(key: ValueKey(keyOf(slot)), duration: keyOf(slot) == still ? Duration.zero : motion(context, T.motionBase), curve: T.easeOut, ...)` at the slot's position. Without `keyOf`, positions stay as today (other users of `FormationPitch` unchanged).
- `LineupTab` becomes stateful: holds `String? _dropped`, set in each `onAcceptWithDetails` to the id that the user carried (pitch to pitch: the dragged starter; bench to pitch: the bench player), cleared after the next frame. Passes `keyOf: (s) => g.starters[s]` and `still: _dropped`. The gold-ring highlight stays inside the `DragTarget` built per slot, so it follows the slot.
- Entrance (R6, R7): the pitch slot content and each bench card are wrapped in `AnimatedSwitcher(duration: motion(context, T.motionBase), transitionBuilder: fade + ScaleTransition from 0.8)` keyed by player id; the switcher's duration is zero when the incoming id equals `_dropped`, so the carried player shows at once. Bench card size stays fixed while switching.
- `ui/shake.dart` (create): `Shake` widget driven by a `ValueListenable<int>` trigger (no global keys); on change it runs a 300 ms `TweenSequence` over the offsets in R8 (zero time under R2). `LineupTab` keeps one `ValueNotifier<int>` per slot index and per bench id, bumps the source's on a rejected drop before showing the SnackBar.

## Changes
- Files in `touches`.

## Implementation Steps
- [x] 1. `FormationPitch` keyed `AnimatedPositioned` with `keyOf` / `still`.
- [x] 2. `LineupTab` stateful with `_dropped`; wire pitch-to-pitch (R5).
- [x] 3. `AnimatedSwitcher` entrances for bench and pitch slots (R6, R7).
- [x] 4. `Shake` and the reject trigger (R8).
- [x] 5. Analyze, test, run `flutter test tool/screenshots.dart` (no golden change expected).

## Tests
- `test/screens/squad_test.dart`:
  - R5 drag starter A onto starter B, letting go 14,10 px off B's centre; right after the drop A is at the release point; after `pump(T.motionSlow ~/ 2)` A is between the release point and B's old slot and B is between the two slots; just after landing two rings show; after `pumpAndSettle()` both are at their new slots and no ring shows.
  - R6 drag a bench player onto a starter; halfway the bench card that now holds the starter has opacity between 0 and 1.
  - R8 a drop that returns a `LineupIssue` (for example a second goalkeeper rule the existing tests already use): the source marker's x differs from its start during the 300 ms and is equal after settle; the SnackBar text shows.
  - R2 with reduced motion, after one `pump()` B is at its final slot.
  - R9 dragging still shows the 1.15x feedback (existing tests keep passing).

## Success Criteria
- [x] Swaps move, entrances fade in, rejects shake; existing squad tests green.

## Risk Assessment
- Re-keying could make Flutter reuse a `DragTarget` element for a different slot; the target is built per slot inside the keyed child, so check the gold ring and drops still hit the right slot (covered by existing squad tests).
- If finding a reliable rejected-drop case in tests is hard, build one directly with `GameController` (move the goalkeeper out) as the existing lineup tests do.

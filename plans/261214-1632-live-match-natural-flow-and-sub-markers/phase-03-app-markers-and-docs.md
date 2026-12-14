---
phase: 3
title: "Lineup page markers and docs"
status: completed
size: M
human_effort: 2-3h
dependencies: [2]
touches:
  - app/lib/screens/match/**
  - app/lib/ui/**
  - app/test/screens/**
  - app/test/online/**
  - app/tool/screenshots.dart
  - docs/requirements/**
  - docs/design/mockups/core-loop/app/**
  - plans/261214-1503-live-match-and-friendly/plan.md
acceptance:
  - cd app && $HOME/flutter/bin/flutter analyze
  - cd app && $HOME/flutter/bin/flutter test test/screens test/ui test/online test/theme
---

# Phase 3: Lineup page markers and docs

## Overview
Simplify the match header, make `LiveLineupTab` draw the arrangement with arrows, glow and dimming, and update tests, screenshots and docs. Size M: one screen, two small widgets, many test updates.

## Requirements
Covers R3, R10, R11, R12, R13.

## Architecture
- `MatchControls`: remove the pause, speed and skip buttons and `_IconBtn`; keep the minute pill, Cancel and Confirm (Lineup and Tactics pages) and the finished button.
- `live_page.dart`: the commentary no longer reads a pause reason; it shows the latest notable event ("Half time" included).
- `LiveLineupTab` reads `c.draft` (slots, bench, `frozenOff`, `subbedOn`, `incoming`, `outgoing`, `changedSlots`). Pitch slot: player from `draft.slots[slot]`; drag source and drop target for any non-null slot. Bench row: eligible entries (draggable and droppable), then frozen entries (dimmed, no `Draggable`, no `DragTarget`). Drops call `draft.swapEntries`; an issue shakes the source and shows `changeIssueText`.
- `ui/swap_badge.dart` (create): `SwapBadge.up()` (green, `Icons.arrow_upward_rounded`, `T.resultWin`) and `SwapBadge.down()` (red, `Icons.arrow_downward_rounded`, `T.resultLoss`), a small round badge placed at a corner. `ui/glow.dart` (create) or a parameter on the existing widgets: gold ring with a soft shadow (`T.accentGold`). `PlayerMarker` and `BenchCard` get optional `badge` (up/down/none), `glow` and `dim` parameters (defaults keep today's look); `dim` is opacity 0.45.
- Which marker where: pitch player in `incoming` or `subbedOn` gets up; in `incoming` or `changedSlots` glows. Bench player in `outgoing` gets down and glows; bench player in `frozenOff` gets down and is dimmed.
- Docs: UC-MATCH-002 main flow steps 2-5 and AF-1, SRS FR-MATCH-009/010, PRD sentence on live matches, architecture "Live match" paragraph (no pause; draft is an arrangement), and a note at the top of the earlier plan pointing to this one.

## Changes
- `app/lib/screens/match/match_controls.dart`, `live_page.dart`, `live_lineup_tab.dart` (modify); `app/lib/ui/swap_badge.dart` (create); `app/lib/ui/player_marker.dart`, `app/lib/ui/bench_card.dart` (modify, optional parameters).
- `app/test/screens/match_screen_test.dart`, `match_result_test.dart`, `home_table_test.dart`, `friends_test.dart`, `app/test/online/match_snapshot_test.dart` (modify: replace `skipToEnd`, `pauseClock` with `playOut()`); `app/test/ui/widgets_test.dart` (badge widgets).
- `app/tool/screenshots.dart` (modify): capture the lineup page with a draft substitution and after Confirm; no speed or skip.
- Docs listed above.

## Implementation Steps
- [x] 1. Write the widget tests first.
- [x] 2. Controls and commentary; then badges and glow; then the lineup tab.
- [x] 3. Update the remaining tests and screenshots; regenerate screenshots and review them.
- [x] 4. Docs.

## Tests
- R3: the header has no pause, speed or skip (no semantic labels for them); the minute pill advances; Confirm and Cancel only on Lineup and Tactics.
- R10: drag a bench player onto a starter: the starter's card on the bench shows a red down arrow and glows, the new starter shows a green up arrow and glows; the live pitch is unchanged until Confirm; Cancel clears everything.
- R7: take A off for B, then drag A onto B: markers disappear. Drag A onto another starter: A on the pitch with an up arrow, that starter on the bench with a down arrow, B still on the pitch.
- R11: after Confirm the arrows stay, the taken-off players sit after the eligible bench, dimmed, and a drag attempt on one does nothing (no drag starts); dropping a pitch player on one is not accepted; glow is gone.
- R11: a sent-off player leaves an empty slot and no bench card; an injured player who was replaced automatically shows dimmed with a red arrow.
- Existing match, friends and result flows still pass with `playOut()` replacing skip.

## Success Criteria
- [x] Targeted tests and analyze pass; the tokens test (no raw colours) passes.
- [x] Screenshots show the draft (arrows and glow) and the confirmed state (arrows, dimmed bench cards).

## Risk Assessment
- Layout: the bench row grows by the number of players taken off; it scrolls horizontally, keep the Subs left pill visible.
- Drag in a lazy list: tests find only built cards (see stack notes); pick the card to drag from what is on screen.
- Unknown: the exact badge size on the 844x390 design size; check in the screenshots.

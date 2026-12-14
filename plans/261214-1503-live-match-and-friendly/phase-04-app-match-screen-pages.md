---
phase: 4
title: "Four-page match screen"
status: in-review
size: L
human_effort: 4-6h
dependencies: [3]
touches:
  - app/lib/screens/match/**
  - app/lib/screens/squad/tactics_tab.dart
  - app/lib/screens/friends/squad_comparison.dart
  - app/lib/ui/**
  - app/lib/online/club_view.dart
  - app/test/screens/**
  - app/tool/screenshots.dart
acceptance:
  - cd app && $HOME/flutter/bin/flutter analyze
  - cd app && $HOME/flutter/bin/flutter test test/screens test/ui
---

# Phase 4: Four-page match screen

## Overview
Replace the replay screen with the four-page live screen from the original design. Size L: a screen rewrite, a draggable live lineup, shared widgets refactored, and design review against four mockups.

## Requirements
Covers R12, R13 (UI), R14, R15, R16 (league part).

## Architecture
- `MatchScreen` keeps the route `/match`, reads `GameScope.of(context).liveMatch` and hosts `TabPager` with labels `Opponent`, `Live`, `Lineup`, `Tactics`, initial page 1 (the second). A header strip stays on every page: `ScoreHeader`, the clock pill with the speed toggle (1x, 2x), Pause/Resume, Skip, and the Confirm and Cancel buttons (visible on pages 3 and 4, disabled unless `draft.dirty`). The dots of pages 3 and 4 show a marker when dirty (add an optional `marked` set to `TabPager`).
- `opponent_page.dart`: `SquadComparison` generalised to take `List<XiPlayer> xi`, `String formation` and optional `bench` (the friends popup passes `ClubView.xi`); `XiPlayer` gets a named constructor from a core `Player` and `SideView` entry (quality = `attributes.overall(primary)`). The opponent page reads the opponent `SideView`.
- `live_page.dart`: two halves (`_TeamHalf`): kit via `ClubKit`, `Crest`, club name, then an event list from `feedFor(side)` with `EventTile`; bottom row: commentary line (`controller.commentary`) and the minute bar (progress = minute / endMinute, label `45'`, text for half time or full time as in the original). Colours and sizes from `tokens.dart` only.
- `live_lineup_tab.dart`: `FormationPitch` with the starting formation's slots; slot content from the draft `preview` (empty marker for a sent-off slot); bench row of `BenchCard`s from `preview.bench`; drag a starter onto a starter (`trySwap`) or a bench card onto a starter (`trySub`); refused drops use the existing `Shake` and a snackbar with text for each `ChangeIssue` (put the text in `lineup_issue_text.dart` or a sibling file). Used subs are shown as locked chips ("Subs left 2/5" pill). Do not edit `LineupTab`.
- `TacticsTab`: take `Tactics value` and `ValueChanged<Tactics> onChanged` (the squad screen passes the controller's tactics and setter; the live screen passes the draft). Remove the "saved" flash from the live use through an optional flag only if it conflicts.
- Full time: show "See result" which calls `finishMatch()` then `pushReplacementNamed('/result')` for league matches; back navigation is blocked until full time (`PopScope`); leaving with a dirty draft asks Confirm or Discard.
- The old `MatchPlayback` class and its test are removed or reduced to `isNotable` and `eventsUpTo` that are still used.

## Changes
- `app/lib/screens/match/match_screen.dart` (rewrite), `opponent_page.dart`, `live_page.dart`, `live_lineup_tab.dart`, `match_controls.dart` (create).
- `app/lib/screens/match/match_playback.dart` (modify): drop the timer class, keep helpers.
- `app/lib/screens/squad/tactics_tab.dart`, `squad_screen.dart` (modify): value and callback.
- `app/lib/screens/friends/squad_comparison.dart`, `club_comparison_popup.dart`, `app/lib/online/club_view.dart` (modify): generalised inputs.
- `app/lib/ui/tab_pager.dart` (modify): `marked` dots.
- `app/tool/screenshots.dart` (modify): capture the four pages for owner review.
- Tests: `app/test/screens/match_screen_test.dart` (create/replace), update `match_result_test.dart`, `squad_test.dart`, `friends_test.dart` as needed.

## Implementation Steps
- [x] 1. Write widget tests first with an injectable tick and `tester.pump(Duration)`.
- [x] 2. Refactor shared widgets (`SquadComparison`, `TacticsTab`, `TabPager`) with existing tests green.
- [x] 3. Build pages 2 then 1, then the live lineup tab and tactics page, then the controls and Confirm flow.
- [x] 4. Screenshots; owner design review.

## Tests
- R12: opening a league match shows page 2 and the clock advances; a goal for team X appears only in X's half and updates the score; commentary and the minute bar update; page 1 shows the opponent XI and bench with formation; page 3 and 4 render the draft.
- R13: dragging a player or toggling a tactic leaves the live pitch, events and ratings unchanged until Confirm; Confirm applies and the feed shows the sub; Cancel restores; a refused drop shakes and shows the reason; a stale sub shows a message and applies nothing; the dirty marker and the leave prompt work.
- R15/R16: back is blocked mid-match; full time shows "See result" which advances the round; the result screen and table show the same data as before.
- Existing `squad_test`/`friends_test`/`match_result_test` still pass after the refactors.

## Success Criteria
- [x] All four pages match the mockups' structure; no raw colour literals (tokens test passes).
- [x] `flutter analyze` clean; targeted tests pass.

## Risk Assessment
- Landscape layout: header strip plus pages must fit the 844x390 design size used by the screenshots.
- A heavy rebuild every tick: keep pages listening to controller only for the data they show.
- Unknown: how much of `LineupTab`'s drag feedback code is worth extracting; extract only what is copied twice.

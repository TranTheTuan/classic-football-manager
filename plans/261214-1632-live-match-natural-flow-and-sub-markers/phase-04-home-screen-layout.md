---
phase: 4
title: "Home screen: next match, last result, side column"
status: completed
size: M
human_effort: 2-3h
dependencies: []
touches:
  - app/lib/screens/home/**
  - app/lib/game/game_controller.dart
  - app/test/screens/home_table_test.dart
  - app/test/screens/home_last_result_test.dart
  - app/tool/screenshots.dart
  - docs/requirements/**
  - docs/design/mockups/core-loop/app/**
acceptance:
  - cd app && $HOME/flutter/bin/flutter analyze
  - cd app && $HOME/flutter/bin/flutter test test/screens test/ui test/theme
---

# Phase 4: Home screen: next match, last result, side column

## Overview
Change the Home split from 11:9 to 2:1, put a scrolling left column (Next match, then a new Last result card that opens the result screen) beside the existing right column. Size M: one screen, one new card, one getter, tests and screenshot.

## Requirements
Covers R14, R15, R16, R17, R18, R19.

## Architecture
- `GameController.lastUserResult` (new getter): the last `FixtureResult` of `state.results` that involves the user club, or null. Reuse the loop shape of `lastFive`; factor a small private helper if it avoids duplicating it.
- `home_screen.dart` is 171 lines and grows; move the new card to `app/lib/screens/home/last_result_card.dart` (`LastResultCard(g)`), keep `_NextMatch`, `_SeasonEnd`, `_Right` where they are.
- Layout: `LayoutBuilder` + `SingleChildScrollView(Column(SizedBox(height: viewport, NextMatchHero), 8, Row(Expanded(2, LastResultCard), 12, Expanded(1, _Right))))`. `NextMatchHero` (`next_match_hero.dart`) holds the hero and the season-end variant; `_Right` has Form and Squad status only.
- Card content: tag (Win/Draw/Loss via `TagChip`), "Round N" (fixture.round + 1), crest + name for home and away, score in the charcoal score box used by the result screen rows. Tap: `Navigator.pushNamed(context, '/result')` only when `g.userMatch != null`, else no `InkWell`.
- Form and Squad status stay compact `AppCard`s; nothing needs to fit the visible area except the hero.

## Changes
- `app/lib/game/game_controller.dart` (modify): add `lastUserResult`.
- `app/lib/screens/home/home_screen.dart` (modify): 2:1 split, scrolling left column.
- `app/lib/screens/home/last_result_card.dart`, `next_match_hero.dart` (create).
- `app/test/screens/home_last_result_test.dart` (create); `home_table_test.dart` (modify only if a finder breaks).
- `app/tool/screenshots.dart` (modify): Home is captured after a played round so the card shows; regenerate `home.png`.
- `docs/` (modify): SRS row for the Home screen, mockup image, codebase summary file list.

## Implementation Steps
- [x] 1. Write the widget tests first (below); they fail.
- [x] 2. `lastUserResult` getter.
- [x] 3. `LastResultCard`, then the Home layout.
- [x] 4. Run analyze and the targeted tests; fix overflow at 844x390.
- [x] 5. Screenshot script and regenerate `home.png` (and view it); docs.

## Tests
`home_last_result_test.dart` (size 844x390, `boot` helper as in `home_table_test.dart`):
- R14: the hero is at least 250 px high and contains Play round; the Form card starts below the first screen; the Last result card is about twice as wide as the Form card.
- R15: after `playRound()` the card shows the opponent's name, the score `a – b` and the outcome tag; with no match played it shows "No matches played yet" (the Form panel shows the same text, so find within the card by type).
- R16: after `playRound()` tapping the card opens the result screen (`Full time` header); after setting `lastRound = const []` the card shows the score but a tap does nothing.
- R17: Form, Squad status and Play round are in the right column; Play round still starts the match.
- R18: no overflow exception (`t.takeException()` is null), also with the season over (`Start next season`).

## Success Criteria
- [x] Targeted tests and analyze pass; the tokens test passes.
- [x] `home.png` shows Next match on top, Last result below, the side column on the right.

## Risk Assessment
- The Home screen on 390 px height may need the left column scrolled to see the card: expected by R14, shown in the screenshot by scrolling or by a shorter Next match panel.
- `userMatch` is lost on restart (R16): documented in Decisions; unknown: whether the owner wants detail persisted (would grow this phase to L).

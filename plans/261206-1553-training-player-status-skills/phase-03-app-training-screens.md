---
phase: 03
title: "App training screens"
status: completed
size: M
human_effort: 2-3h
dependencies: [01, 02]
touches:
  - app/lib/app.dart
  - app/lib/game/game_controller.dart
  - app/lib/screens/training/**
  - app/lib/ui/nav_rail.dart
  - app/lib/ui/rail_scaffold.dart
  - app/test/**
  - app/tool/screenshots.dart
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test
---

# Phase 03: App training screens

## Overview
Training hub, Choose players, Choose exercises and the result dialog, reachable from a new nav rail item. Size M: three screens on existing components.

## Requirements
Covers R10-R13, R17-R20 (rules enforced by core; the UI mirrors them for enabling buttons).

## Architecture
- `GameController`: `trainingPlayers` (ordered set of ids), `trainingExercises` (list of ids, max `training.maxExercises`), `togglePlayer`, `selectPlayers(ids)`, `clearPlayers`, `addExercise`, `removeExerciseAt`, `canTrain`, `sessionCostPerPlayer`, `TrainingReport startTraining()` (calls core `train` with `userClubId`, `seed`, `data.training`; keeps selections, R18). Selected ids that are no longer in the squad are dropped.
- Nav: `NavItem.training` (label "Training", icon whistle) between Squad and Table; `RailScaffold` routes it to `/training`. Routes `/training`, `/training/players`, `/training/exercises` in `app.dart` (same zero-duration `PageRouteBuilder`).
- Hub uses `RailScaffold` with the `ChipBar` as trailing; Choose players and Choose exercises use `ScreenHeader` with a back tile and the `ChipBar`.
- Choose players table follows `players_tab.dart` row style (`rowDecoration`, charcoal header); row tap opens the player detail dialog from phase 02, checkbox tap toggles selection.
- Choose exercises: `DarkTabs` for the 3 categories, horizontally scrolling cards (`AppCard`, `GameIcon`, `TagChip` for intensity), a bottom strip of 6 slots and a side box "Condition -X%" plus Done.
- Result dialog: list of players with `+1 Skill` tags, `before% → after%`, and skipped rows with reason "Injured" or "Too tired".

## Changes
- `app/lib/game/game_controller.dart` (modify).
- `app/lib/screens/training/training_hub_screen.dart`, `choose_players_screen.dart`, `choose_exercises_screen.dart`, `training_result_dialog.dart` (create).
- `app/lib/ui/nav_rail.dart`, `app/lib/ui/rail_scaffold.dart`, `app/lib/app.dart` (modify).
- `app/tool/screenshots.dart` (modify: hub, players, exercises, result).

## Implementation Steps
- [x] 1. Controller selection state and `startTraining`.
- [x] 2. Nav item and routes.
- [x] 3. Hub screen and result dialog.
- [x] 4. Choose players (filters, switch, select all, clear, done).
- [x] 5. Choose exercises (tabs, add, remove, cost, done).
- [x] 6. Tests, analyze, screenshots.

## Tests
- `app/test/game/game_controller_test.dart` (modify): max 6 exercises, no duplicates, `canTrain`, `startTraining` lowers condition and raises skills, selections kept.
- `app/test/screens/training_test.dart` (create): nav to Training; Start disabled until a player and an exercise are picked; area filter GK shows only goalkeepers; Starters/Bench switch; Select all then Clear; adding a 7th exercise is ignored; tap slot removes; cost text updates; Start shows the result dialog.
- `app/test/flow/season_flow_test.dart` (modify): train once before playing a round; the season still completes.

## Success Criteria
- [x] Screens meet R17-R20; result dialog per R18.
- [x] `flutter analyze` and `flutter test` clean; screenshots written to `docs/design/mockups/training/app/`.

## Risk Assessment
- Wide tables on 640x360 landscape: hide Age first if it overflows; verify in screenshots.
- `NavRail` height with 4 items at 360 px: 4 x 76 = 304 fits; check.

---
phase: 02
title: "App player detail dialog and chip bar"
status: completed
size: M
human_effort: 2-3h
dependencies: [01]
touches:
  - app/lib/game/**
  - app/lib/screens/player/**
  - app/lib/screens/squad/**
  - app/lib/ui/**
  - app/assets/icons/**
  - app/pubspec.yaml
  - app/test/**
  - app/tool/screenshots.dart
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test
---

# Phase 02: App player detail dialog and chip bar

## Overview
Wire the core care rules into `GameController`, add the player detail dialog and the chip bar, and open the dialog from Squad > Players. Size M: one new screen, a widget, controller actions.

## Requirements
Covers R1, R2, R3, R5, R7, R16, R17.

## Architecture
- `GameData` gains a `TrainingCatalogue training`; `GameData.fromJson(balance, names, [training])` (missing → empty catalogue) so existing callers keep working; `load()` reads `assets/data/training.json` (add to `pubspec.yaml` assets; `assets/data` is already a symlink to `data/`).
- `GameController`: new game starts with `Chips` of `care.startChips` each; getters `chips`, `canCare(id, action)`; actions `care(id, action)`, `refill(action)`; each replaces `state` and calls `notifyListeners()`. The UI never calls core rules directly.
- Dialog: `showPlayerDetail(context, playerId)` → `Dialog` using existing `Panel`, `DarkTabs`, `KitShirt`, `StarRating`/`starsFor`, `PositionBadge`, `ConditionBar`, `TagChip`, `AppButton`. Listens to `GameScope` so values update after a chip is spent. Shirt number from `number()` in `lineup_tab.dart`.
- `ChipBar` widget in `app/lib/ui/chip_bar.dart`: three `InfoPill`s with `GameIcon`, count and a "+" tap target calling `refill`.
- Icons: add three game-icons.net SVGs (CC BY 3.0) for injury (medical cross), morale (lightning) and condition (heart or stopwatch); add enum entries in `GameIcons` and lines in `assets/icons/CREDITS.txt`.
- Colours only from `T` tokens (the tokens test forbids raw `Color(0x...)`).

## Changes
- `app/lib/game/game_data.dart`, `app/lib/game/game_controller.dart` (modify).
- `app/lib/screens/player/player_detail_dialog.dart` (create; split overview/skills into `player_overview_tab.dart` / `player_skills_tab.dart` if > 200 lines).
- `app/lib/ui/chip_bar.dart` (create), `app/lib/ui/game_icon.dart` (modify), `app/assets/icons/*` (add).
- `app/lib/screens/squad/players_tab.dart` (modify: row tap opens the dialog), `app/lib/screens/squad/squad_screen.dart` (modify: chip bar in header).
- `app/pubspec.yaml` (modify: training.json asset).
- `app/tool/screenshots.dart` (modify: dialog Overview and Skills shots).

## Implementation Steps
- [x] 1. GameData + pubspec asset; controller chips and care actions.
- [x] 2. Icons and `ChipBar`.
- [x] 3. Player detail dialog (header, Overview, Skills).
- [x] 4. Hook into Players tab and Squad header.
- [x] 5. Tests, analyze, screenshots.

## Tests
- `app/test/game/game_controller_test.dart` (modify): start chips 10; care spends chips and changes the player; refill +10; `canCare` false cases.
- `app/test/screens/player_detail_test.dart` (create): tapping a Players row opens the dialog; tabs Overview/Skills; condition "+" raises the % and lowers the chip count; disabled "+" on a healthy player's Injury panel; Skills shows 3 groups with averages.
- `app/test/ui/widgets_test.dart` (modify): ChipBar renders counts and "+" refills.

## Success Criteria
- [x] Dialog matches R16 and updates live; chip bar per R17 on the Squad header.
- [x] `flutter analyze` and `flutter test` clean; tokens test passes.

## Risk Assessment
- Dialog height on small landscape phones: make the body scroll; check at 640x360 in screenshots.
- Lineup drag on the pitch must not open the dialog (only the Players tab rows do in this phase).

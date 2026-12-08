---
phase: 03
title: "App Club and Coach screens"
status: completed
size: M
human_effort: 2-3h
dependencies: [02]
touches:
  - app/lib/app.dart
  - app/lib/screens/club/**
  - app/lib/screens/coach/**
  - app/lib/ui/nav_rail.dart
  - app/lib/ui/game_icon.dart
  - app/assets/icons/**
  - app/test/**
  - app/tool/screenshots.dart
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test
---

# Phase 03: App Club and Coach screens

## Overview
The two new screens, the menu items and screenshots. Size M: five views built from existing components (`RailScaffold`, `DarkTabs`, `Panel`, `KitShirt`, `Crest`, `ResultChip`, `StarRating`, `InfoPill`).

## Requirements
Covers R7-R11, R14, R17-R22.

## Architecture
- `screens/club/club_screen.dart`: `RailScaffold(selected: NavItem.club, title: 'Club')` with `DarkTabs` Overview / Store / Season / History.
- `club_overview_tab.dart`: kit shelf (R7) and the details panel (R8) that swaps to the edit form (R9) in place; validation messages per R9; country picker = `DropdownButton` over the country list styled with tokens.
- `club_store_tab.dart`: three grids (R10), check mark on items in use, R11 choice as a small dialog with two `AppButton`s.
- `club_stats_table.dart`: counters + two-column rows shared by Season (R14) and History (R17); `-` for null values. `club_history_tab.dart` adds the trophy row (trophy-cup icon, count or `-`).
- `screens/coach/coach_screen.dart`: header card (R18) with in-place edit (R20), rows (R19), "New game" secondary button (R21) calling the app-level new game with the R5 confirm.
- `nav_rail.dart`: `NavItem.club`, `NavItem.coach`, 50 px items, 22 px icons (R22); routes in `app.dart`.
- Icons from game-icons.net (CC BY 3.0), background rect removed, credited in `app/assets/icons/CREDITS.txt`: a crest/shield icon for Club and a whistle or suit icon for Coach (whistle exists; prefer a distinct one).
- Each file stays under about 200 lines.

## Changes
- Files above.

## Implementation Steps
- [x] 1. Nav items, icons, routes; menu fits 360 px.
- [x] 2. Club Overview with edit form.
- [x] 3. Store tab.
- [x] 4. Stats table, Season and History tabs.
- [x] 5. Coach screen with edit and New game.
- [x] 6. Tests, analyze, screenshots to `docs/design/mockups/club-manager/app/` (club-overview, club-edit, club-store, club-season, club-history, coach, coach-edit).

## Tests
- `test/screens/club_test.dart`: R9 invalid name disables Confirm with reason, duplicate name reason, rename shows in Table; R10/R11 tap shirt → "Use as away" → check moves and `kitFor(user, away: true)` changes; R14 after one played round Season shows W/D/L and a top scorer, Average attendance and Top assists show `-`; R17 History after a finished season shows League titles count.
- `test/screens/coach_test.dart`: R19 rows (strength, style label, five form slots), R20 edit name validation, R21 New game confirm Cancel keeps the game.
- `test/ui/nav_menu_test.dart` (or in an existing screen test): R22 7 items fit at 844 x 360 without overflow.

## Success Criteria
- [x] Analyze clean, tests green, screenshots written.

## Risk Assessment
- Menu text at 50 px item height: check in screenshots; the label may drop to one line with `FittedBox`.
- Dropdown default Material colors: style every color from tokens (tokens test forbids literals).

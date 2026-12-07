---
phase: 03
title: "App transfers screens"
status: completed
size: M
human_effort: 2-3h
dependencies: [01, 02]
touches:
  - app/lib/app.dart
  - app/lib/game/game_controller.dart
  - app/lib/screens/transfers/**
  - app/lib/screens/player/**
  - app/lib/ui/chip_bar.dart
  - app/lib/ui/nav_rail.dart
  - app/lib/ui/rail_scaffold.dart
  - app/lib/ui/game_icon.dart
  - app/assets/icons/**
  - app/test/**
  - app/tool/screenshots.dart
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test
---

# Phase 03: App transfers screens

## Overview
Transfers nav item and list, auction dialog, win popup, pending signings, Offers tab, money tile. Size M: three views on existing components.

## Requirements
Covers R3 (tile), R4, R11, R12, R14, R15, R16 (UI side).

## Architecture
- `GameController`: constructor takes `int Function() nowMs` (default `DateTime.now().millisecondsSinceEpoch`) so tests inject a fake clock. Start with `cash: startCash`; call `settle()` at start. Getters `cash`, `auction`, `pendingSignings`, `lotState(i)`, `canBid(i)`, `available` (cash - committed). Actions `bid(i)`, `settle()` (returns settled lots the user won), `sign(id)`, `sell(id)`, `release(id)`, `canSign`, `canRemove(id)`. Sell/release also drop the id from the draft lineup.
- `screens/transfers/auction_list_screen.dart`: `RailScaffold` with `NavItem.transfers`; pending signings strip; table per R4; deadline panel; 1 s `Timer.periodic` in the State (cancelled in `dispose`) calling `settle()` and showing the won popup for new wins.
- `auction_lot_dialog.dart`: player header from `PlayerDetailDialog` (extract the header widget if needed), tabs Overview/Skills/Auction; Auction panel per R11/R12; its own 1 s timer.
- `auction_won_dialog.dart`: win popup per R12.
- `player_detail_dialog.dart`: Offers tab for players of the user club (Sell, Release, confirm, disabled reason).
- `MoneyTile` in the Home and Transfers headers (see plan Decisions). `NavItem.transfers` (label "Transfers", gavel icon from game-icons.net, CC BY 3.0, credit in `app/assets/icons/CREDITS.txt`, strip any background rect).

## Changes
- Files listed in `touches`; routes `/transfers` in `app.dart`.

## Implementation Steps
- [x] 1. Controller state, injected clock, actions.
- [x] 2. Money tile, gavel icon, nav item, route.
- [x] 3. List screen with timer and pending strip.
- [x] 4. Lot dialog and win popup.
- [x] 5. Offers tab.
- [x] 6. Tests, analyze, screenshots to `docs/design/mockups/auction/app/` (list, lot open, lot sold, won popup, pending full, offers).

## Tests
- `app/test/game/game_controller_test.dart` (modify): fake clock; bid lowers available; settle after deadline adds pending and lowers cash; sell raises cash and removes from lineup.
- `app/test/screens/transfers_test.dart` (create): nav to Transfers shows 10 rows and `03:00`; advancing the fake clock and pumping updates the countdown; Bid disabled with "Not enough money" when cash is low; win popup after deadline; Sign disabled at 26; Offers Sell with confirm.
- `app/test/flow/season_flow_test.dart` (modify): sell one player and play a round; season completes.
- NavRail with 5 items fits 360 px height (5 x 72); check in screenshots.

## Success Criteria
- [x] Analyze and tests clean; screenshots written.

## Risk Assessment
- 5 nav items at 360 px landscape may overflow; shrink item height via the rail token if needed.
- Timers in widget tests: use the fake clock and `tester.pump(Duration(seconds: 1))`; dispose timers.

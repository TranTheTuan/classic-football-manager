---
phase: 04
title: "Squad: lineup, players, tactics"
status: completed
priority: P1
size: L
human_effort: 4-6h
dependencies:
  - 03
touches:
  - app/lib/screens/squad/**
  - app/lib/ui/**
  - app/test/screens/squad/**
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test test/screens/squad
---

# Phase 04: Squad: lineup, players, tactics

## Overview
The full-screen squad workspace with drag-and-drop lineup, the players table and the tactics panels. Size L: drag and drop on a custom pitch is the riskiest UI in the slice.

## Requirements
Covers R8, R9, R10, R11, part of R19.

## Architecture
- `SquadScreen` full screen: top bar (back arrow, tabs Lineup / Players / Tactics, right-side info pills) from `squad*.html`; tab state local; all data from `GameController`.
- Lineup tab:
  - `FormationPitch`: a `LayoutBuilder` pitch (own goal left, markings: halfway line, center circle, two boxes, from the mockup CSS). Slot positions from `Formation.slots`: the slot hint `y` (own goal 0) maps to horizontal position, hint `x` (0-100 lateral) maps to vertical; spread horizontally so attack reaches about 70 percent of the width, as in the mockup. Reusable (parameters: formation, slot widgets) because the match screen uses it too.
  - Each slot is a `DragTarget<DragPayload>` and the player marker in it is a `LongPressDraggable` or `Draggable` (choose the one that works for mouse and touch; verify on Chrome). Payload = player id plus origin (slot index or bench).
  - Bench row: horizontal `ListView` of `BenchCard` (position badge, overall at the card's position, name, fitness bar, injury tag); injured or suspended cards are dimmed and not draggable onto the pitch. A divider marks where the matchday bench (first 7 available) ends. Bench cards are also drag targets so a starter dropped onto a card swaps with it.
  - Drop handling calls `swapSlots` or `swapStarterWithBench`; a rejection shows a `SnackBar` with the reason; drag feedback is the card or marker lifted with a shadow; a valid target slot shows the dashed yellow ring (from the mockup) while dragging.
  - Formation pill opens a menu of the four presets (`setFormation`). Strength pill shows `lineupStrength`.
- Players tab: a table per `squad-players.html`; read only.
- Tactics tab: two panels (Attack, Defense) with `SegmentedChoice` per setting bound to `setTactics`; a "Saved" pill briefly confirms.
- Overall shown for a player at a slot uses `attributes.overall(slotPosition, balance)`; in the players table and on bench cards use the player's primary position.
- Position labels on slots (LB, CB, ...) are derived from the formation and slot index in one table in the UI layer (the core only has GK/DEF/MID/FWD); keep that mapping small and per formation.

## Changes
- `app/lib/screens/squad/squad_screen.dart`, `lineup_tab.dart`, `players_tab.dart`, `tactics_tab.dart`, `slot_labels.dart` (create).
- `app/lib/ui/formation_pitch.dart`, `bench_card.dart`, `player_marker.dart` (create).

## Implementation Steps
- [x] 1. Screen shell, tabs, top bar.
- [x] 2. Pitch painting and slot placement for all four formations; slot labels.
- [x] 3. Bench row and cards; matchday-bench divider.
- [x] 4. Drag and drop for the three swap kinds, rejection messages, feedback.
- [x] 5. Formation menu and strength pill.
- [x] 6. Players tab.
- [x] 7. Tactics tab.
- [x] 8. Widget tests; run on Chrome with the mouse and fix drag issues.

## Tests
- All four formations render 11 markers with no overflow at 844 x 390 and at 1280 x 720.
- Drag a bench card onto a slot: the controller lineup changes, the old starter moves to the bench row.
- Drag a starter onto another slot: they swap. Drag an injured card onto a slot: rejected, SnackBar shown, lineup unchanged.
- Dropping a non-goalkeeper on the goalkeeper slot is rejected with the "no goalkeeper" reason.
- Changing the formation refills the XI (11 starters, valid).
- Tactics: tapping "Attacking" updates `controller.tactics.mentality`; the next played match reflects it.
- Players tab lists 25 players with the starting XI marked.

## Success Criteria
- [x] Acceptance commands pass.
- [x] Dragging works with a mouse in Chrome; touch behavior is the same widgets (no mouse-only code).
- [x] Layout matches `squad.html`, `squad-players.html`, `squad-tactics.html` (owner confirms in phase 06).

## Risk Assessment
- Drag precision on small slots: slot targets use at least a 48 px hit area.
- Horizontal scrolling bench plus drag can fight over gestures: if so, start drags with a long press or a short delay and document it.
- The mapping from the 4 core positions to detailed labels (LB, CB, ...) is presentation only; do not push it into the core.

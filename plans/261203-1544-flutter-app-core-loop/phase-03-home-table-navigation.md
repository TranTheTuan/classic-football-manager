---
phase: 03
title: "Home, table and navigation"
status: completed
priority: P1
size: M
human_effort: 2h
dependencies:
  - 02
touches:
  - app/lib/screens/home/**
  - app/lib/screens/table/**
  - app/lib/app.dart
  - app/lib/ui/**
  - app/test/screens/**
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test test/screens
---

# Phase 03: Home, table and navigation

## Overview
App shell with named routes and the left rail, the Home screen and the Table screen. Size M.

## Requirements
Covers R7, R16, R17, R18, part of R19 (widget tests).

## Architecture
- `CfmApp` (in `app.dart`) owns routes: `/` (Home), `/table`, `/squad`, `/match`, `/result`. Squad, Match and Result are added in phases 04 and 05; this phase registers placeholders that pop back.
- `RailScaffold(selected, child)` wraps Home and Table with `NavRail` (Home, Squad, Table); tapping Squad pushes the full-screen Squad route.
- Home layout per `home.html`: left column (header with club name and position tag, "Next match" hero card with crests as colored circles with the club initial, strengths), right column (last five chips card, squad status card with Edit, "Play round" primary button). Disabled Play shows the first issue in words (map `LineupIssueKind` to text in one helper).
- End of season state per R17 replaces the fixture card with champion and the user's final position, and the button becomes "Start next season".
- Table per `table.html`: heading, card with scrollable rows, user club highlighted, footer note.
- Crest colors: a deterministic color from the club id hash chosen from a small palette of the position and result colors plus two extras defined in `tokens.dart` (add `crest` palette to the tokens file and to `tokens.json` under `color.crest`; keep the guard test in sync).
- "Play round" calls the controller and navigates to `/match` (phase 05 builds it; until then it shows the result placeholder).

## Changes
- `app/lib/app.dart`, `app/lib/screens/home/*.dart`, `app/lib/screens/table/*.dart`, `app/lib/ui/crest.dart` (create).
- `docs/design/design-system/tokens.json` (modify): add `color.crest` group; run the design-system validator.

## Implementation Steps
- [x] 1. Routes and `RailScaffold`.
- [x] 2. Home screen, then issue-to-text helper.
- [x] 3. Table screen.
- [x] 4. End-of-season state.
- [x] 5. Widget tests; run on Chrome and compare with the mockups.

## Tests
- Home shows club name, position, next opponent, five chips after five rounds; Play is enabled for a valid lineup and disabled with the reason for an invalid one (controller with an injured starter forced in via test setup).
- Table lists 16 clubs, user row highlighted, order equals `state.table`.
- Rail navigation moves between Home and Table; Squad opens full screen.
- End of season: after 30 rounds Home shows champion and "Start next season"; tapping it resets the round.

## Success Criteria
- [x] Acceptance commands pass.
- [x] Visual check in Chrome at 844 x 390 matches `home.html` and `table.html` in layout (owner confirms in phase 06).

## Risk Assessment
Low. Adding crest colors changes `tokens.json`: run `python3 .claude/skills/adf-design-system/scripts/validate-tokens.py docs/design/design-system` after the edit.

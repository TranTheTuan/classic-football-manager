---
title: "Flutter app: core loop slice (home, squad, match, result, table)"
status: in-review
priority: P1
sources:
  - "design: file:docs/design/mockups/core-loop/index.html"
  - "design: file:docs/design/design-system/tokens.json"
  - "spec: file:plans/reports/brainstorm-261203-1459-next-step-after-core-report.md"
authoritative: "design: file:docs/design/mockups/core-loop/index.html"
---

# Flutter app: core loop slice

Build `app/`, the Flutter client for the headless core (`core/`, package `cfm_core`). It plays a full season offline: see the next match, set the lineup and tactics by hand, play the round, watch the match feed, read the result, check the table. The approved mockups in `docs/design/mockups/core-loop/` (landscape, Pitch Fresh palette, Nunito) are the visual authority; `docs/design/design-system/tokens.json` is the source of every color, size and font value. The UI holds no game rules: it calls `cfm_core`.

## Requirements

- R1: New Flutter package in `app/` (name `cfm_app`), landscape-only (design size 844 x 390, scales to larger landscape windows), Material 3 off-the-shelf look NOT used: every color, radius, spacing and font value comes from the design tokens through `app/lib/theme/`.
- R2: Font Nunito (weights 400, 600, 700, 800) bundled as app assets (OFL license file included); no runtime network font loading.
- R3: `app/` depends on `cfm_core` by path (`../core`). `core/pubspec.yaml` SDK constraint is lowered to `^3.14.0` so it resolves with the installed Flutter (Dart 3.14.0); core tests still pass.
- R4: Game data (`balance.json`, `names.json`) loaded from assets at startup; `data/` stays the single copy (no duplicated JSON in git).
- R5: `GameController` (a `ChangeNotifier`, no state-management package) owns the game: new game from a seed, the user's club id, `SeasonState`, the user's `TeamChoice` parts (lineup, tactics), the last round's `PlayedMatch` list. All game actions go through it.
- R6: New game: seed from the current time (UI edge only); world via `generateWorld`; user club = the club of median `lineupStrength`; initial lineup = `autoLineup` with `Formation.f442`, tactics = `Tactics()`.
- R7: Home screen per `home.html`: club name, league position, round number, next fixture card (home or away, opponent, both strengths), last five results of the user club (W/D/L chips; empty when none), squad status card (injured and suspended counts; "Lineup is valid" or the first validation issue in words) with an Edit button to Squad, one primary "Play round" button. Play round is disabled with the reason shown when the lineup is invalid.
- R8: Squad screen per `squad.html`, `squad-players.html`, `squad-tactics.html`: full screen, back arrow to Home, three tabs Lineup, Players, Tactics; no auto-pick button.
- R9: Lineup tab: full-width horizontal pitch (own goal left) with 11 slots placed from `Formation` slot hints, bench row of cards below the pitch holding all non-starters; the first 7 available form the matchday bench (visually marked), the rest are reserves after a divider. Drag a card from the bench onto a slot, a slot onto another slot, or a starter onto a bench card, to swap. A swap that makes the lineup invalid (`Lineup.validate` issues: injured, suspended, no goalkeeper in slot 0) is rejected with a short message and nothing changes. Formation menu with the four presets; changing formation refills the XI with `autoLineup` for that formation.
- R10: Players tab: table with position badge, name, age, overall (at primary position), fitness bar, status tag (injured rounds, suspended, yellow-card count) and a marker for the starting XI.
- R11: Tactics tab: two groups, Attack (mentality 5 levels, tempo 3, width 3) and Defense (pressing 3, defensive line 3); labeled segmented choices bound to `Tactics`; changes apply immediately and show "Saved".
- R12: Play round calls `playRound(state, seed, balance, choices: {userClubId: TeamChoice(lineup, tactics)})`; round seed derived from the game seed and season (`seed * 1000 + season`, as the CLI does). All other clubs are AI.
- R13: Match screen per `match.html`: score header, horizontal pitch with both teams' formation dots (static placeholder for the future 2D view), key-moments feed of the user's match. The feed reveals events over time (about 20 s for 90 minutes), newest on top, goals highlighted; "Skip to end" shows everything immediately; "See result" appears at full time.
- R14: Match feed text comes from a UI-side mapper `textKey` + data + player names to short English strings (goal, chance, shot, save, foul, yellow, red, injury, substitution, halftime, fulltime). The engine's events are not changed.
- R15: Result screen per `result.html`: score and outcome tag, possession, shots, shots on target and xG from `MatchStats` (xG = `xgMilli` / 1000), player of the match (highest `ratings` among the user's club), other results of the round, buttons Continue (Home) and View table.
- R16: Table screen per `table.html`: all 16 clubs from `SeasonState.table` with P W D L GF GA GD Pts, user club highlighted, scrollable.
- R17: End of season (after round 30): Home shows champion and the user's final position and a "Start next season" button calling `SeasonState.nextSeason`. No promotion, finance, transfers or saves.
- R18: Left navigation rail (Home, Squad, Table) on Home and Table; Squad, Match and Result are full-screen routes.
- R19: Tests: `GameController` unit tests (new game, play round with and without edits, invalid lineup rejected, season end, determinism for a fixed seed); widget tests for Home, Lineup drag swap, Tactics, Table and the Home to Result path; a test that Dart theme constants equal `tokens.json`.
- R20: `flutter analyze` clean, `flutter test` green, app runs in Chrome (`flutter run -d chrome`); `core` tests still green; `core` golden match vectors also pass when run on the web platform (`dart test -p chrome test/match`).

## Phases

| Phase | Title | Status | Size | Depends on |
|---|---|---|---|---|
| 01 | Project setup, theme and shared widgets | completed | M | none |
| 02 | Game controller and data loading | completed | M | 01 |
| 03 | Home, table and navigation | completed | M | 02 |
| 04 | Squad: lineup, players, tactics | completed | L | 03 |
| 05 | Match playback and result | completed | M | 04 |
| 06 | Verification and docs | in-review | S | 05 |

## Acceptance (plan level)

- From `app/` with Flutter on PATH (`$HOME/flutter/bin`): `flutter analyze`, `flutter test`; from `core/`: `dart analyze`, `dart test`.
- Chrome run: Home, Squad (all tabs), Match, Result, Table reachable; a full 30-round season plays through to the end-of-season state.
- Screens match the mockups in layout and tokens (owner review in phase 06).

## Decisions

### State management
- Chosen: one `GameController extends ChangeNotifier`, listened to with `ListenableBuilder`; no package
- Alternatives: Riverpod; Bloc; Provider
- Why: one shared game state and a handful of screens; the core is already pure and immutable; fewer dependencies
- Review later: yes

### Navigation
- Chosen: Flutter `Navigator` with named routes; Home and Table share a rail scaffold, Squad/Match/Result are full-screen routes
- Alternatives: go_router
- Why: seven routes, no deep links
- Review later: no

### Primary dev and test platform
- Chosen: Chrome (web) plus widget tests; Android and Linux desktop targets are generated but not run in this plan
- Alternatives: Android emulator; Linux desktop
- Why: Flutter doctor shows no Android SDK and no Linux toolchain (clang, cmake, ninja) on this machine, and installing them needs sudo; Chrome works now. Running on web also proves the core's "32-bit safe" claim
- Review later: yes

### Data assets
- Chosen: keep `data/` at the repo root as the only copy; declare it from `app/pubspec.yaml` (relative path); if Flutter rejects paths outside the package, use a symlink `app/assets/data` to `../../data` and record it in `docs/conventions/stack-notes.md`
- Alternatives: copy files with a build script; move `data/` into `app/`
- Why: one copy avoids drift between CLI and app; the fallback keeps it that way
- Review later: yes

### User club for the first slice
- Chosen: the median-strength club is the user's club; no new-game or club-pick screen
- Alternatives: a club selection screen; the strongest or weakest club
- Why: a club-pick screen is not in the approved mockups; a mid-table club makes the game interesting
- Confirmed by owner 2026-12-03 for the first slice
- Review later: no

### Bench versus reserves
- Chosen: the bench row shows every non-starter; the first 7 available (order in the row) are the matchday bench, the rest are reserves
- Alternatives: separate reserves screen; limit squad to 18
- Why: one drag surface as designed; `Lineup` allows at most 7 on the bench
- Confirmed by owner 2026-12-03 for the first slice
- Review later: no

### Match playback
- Chosen: the match is simulated instantly by the core; the UI replays the event list on a timer
- Alternatives: pausable simulation with half-time input
- Why: the engine has no pause (see the half-time decision in `plans/261203-1459-core-user-control-and-serialization`); replay gives the live feel without engine change
- Confirmed by owner 2026-12-03 for the first slice
- Review later: no

### Pitch dots on the match screen
- Chosen: static dots from formation hints (home 4-4-2 style from the lineup, away from the opponent's lineup)
- Alternatives: animated 2D movement
- Why: 2D replay is a later feature; the layout is horizontal so it can be added without redesign
- Review later: no

### Theme tokens in code
- Chosen: hand-written Dart constants in `app/lib/theme/tokens.dart` mirroring `tokens.json`, guarded by a test
- Alternatives: generate Dart from tokens.json; add a Flutter export to the design-system script
- Why: the export script has no Flutter format; a guard test is cheaper than a generator for ~40 values
- Review later: yes

## Out of scope

- Finance, contracts, transfers, aging, save/load, new-game and club-pick screen, settings, sound, localization (English only), dark theme.
- Interactive half-time, in-match substitutions, 2D movement.
- Android and iOS builds and store packaging; Linux desktop run (toolchain not installed).
- Changes to engine rules or the match event interface.

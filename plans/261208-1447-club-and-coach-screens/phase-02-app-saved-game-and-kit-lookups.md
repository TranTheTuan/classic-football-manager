---
phase: 02
title: "App saved game and kit lookups"
status: completed
size: M
human_effort: 2-3h
dependencies: [01]
touches:
  - app/pubspec.yaml
  - app/pubspec.lock
  - app/lib/main.dart
  - app/lib/game/**
  - app/lib/ui/club_kit.dart
  - app/lib/ui/crest.dart
  - app/lib/ui/kit_store_catalog.dart
  - app/lib/ui/score_header.dart
  - app/lib/screens/**
  - app/test/**
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test
---

# Phase 02: App saved game and kit lookups

## Overview
Save and load the whole game, New game, user profiles in the controller, and one lookup for the user's kits and crest used by every screen. Size M: new dependency, controller serialization, 10 call sites switched.

## Requirements
Covers R1-R5, R11 (controller side), R12, R13, R23.

## Architecture
- Dependency: add `path_provider` at its current stable version; check `getApplicationDocumentsDirectory` against the docs of that version before use (`.claude/rules/stack-docs.md`).
- `game/save_store.dart` (create): `abstract class SaveStore {Future<String?> read(); Future<void> write(String json); Future<void> quarantine();}`; `FileSaveStore` (documents dir, `save.json`, write `save.json.tmp` then `rename`, `quarantine` renames to `save-corrupt-<ms>.json`); `MemorySaveStore` for web and tests. `main.dart` picks `MemorySaveStore` when `kIsWeb`.
- `GameController`: `Map<String, dynamic> toSave()` and `GameController.fromSave(GameData, Map json, {clock})` per the Contracts; fields `createdMs`, `clubProfile`, `coachProfile`; actions `updateClub({name, country, fanClub, city})` (uses `renameClub`), `updateCoach({name, country})`, `setShirt(ShirtSlot slot, int index)` with `enum ShirtSlot {home, away, homeGk, awayGk}`, `setCrest(int index)`; `startNextSeason` passes `historyClubId: userClubId`. New-game construction keeps today's logic and fills R23 defaults.
- `game/save_controller.dart` (create, or inside `main.dart` if under ~40 lines): listens to the controller, coalesces writes with a 500 ms `Timer`, flushes on `AppLifecycleListener.onPause`, shows the R4 notices through a `ScaffoldMessenger` key. Startup: read → `jsonDecode` → `fromSave`; any exception or unknown version → `quarantine()`, new game, notice.
- `newGame()` lives at the app level (replaces the controller in `CfmApp` and writes the new save), because `GameController` fields are `late final`.
- `ui/kit_store_catalog.dart` (create): `List<Kit> shirtsFor(String userClubId)` (12; item 0 = `Kit.of(userClubId)`, the rest fixed pattern/token-color pairs), `List<Kit> gkShirts` (6 plain token colors), `List<CrestDesign> crestsFor(String userClubId)` (6; item 0 = today's crest). Colors only from `T` (tokens test).
- `Crest`: accept an optional `CrestDesign` (shape + colors); default unchanged.
- Controller lookups `Kit kitFor(String clubId, {bool away = false})` and `CrestDesign? crestFor(String clubId)`; replace direct `Kit.of(...)` / `Crest(clubId: ...)` calls in home, table, lineup, match, result, score header, player card and auction won dialog; pass `away: true` per R13.

## Changes
- Files above; `app.dart` gets `/club` and `/coach` routes only in phase 03.

## Implementation Steps
- [x] 1. `path_provider` (version + API checked), `SaveStore` with file and memory versions.
- [x] 2. `toSave` / `fromSave`, profiles, actions, R23 defaults.
- [x] 3. Save controller: coalesced writes, pause flush, corrupt handling, notices; `main.dart` startup.
- [x] 4. Kit and crest catalogs, `kitFor` / `crestFor`, switch the call sites, away shirt per R13.
- [x] 5. Analyze and tests.

## Tests
- `test/game/save_test.dart`: R2 `fromSave(toSave())` keeps state, draft, tactics, profiles, `createdMs`, seed; R4 garbage JSON and `saveVersion: 99` → store quarantined, new game, notice text; R3 several changes within 500 ms → one write (fake async); pause → immediate write; R5 new game replaces the save.
- `test/game/kit_lookup_test.dart`: R12 defaults draw today's kit and crest; R11 `setShirt(away, 5)` → `kitFor(user, away: true)` is catalog 5; AI club unaffected; R13 away shirt in the match screen when the user is away.
- Existing tests keep passing (controllers built without a save behave as today).

## Success Criteria
- [x] Analyze clean, tests green; a manual run on a device keeps progress after closing the app.

## Risk Assessment
- Write during app kill: the rename keeps the old file whole. Write error on full disk: notice once, keep playing.
- `late final` fields make in-place reset error-prone, hence a new controller for New game.
- Auction screen ticks call `settle()` every second; coalescing keeps that to at most 2 writes per second, and only when state changed (compare the encoded JSON with the last written one).

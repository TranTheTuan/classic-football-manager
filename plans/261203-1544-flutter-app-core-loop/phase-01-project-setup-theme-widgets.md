---
phase: 01
title: "Project setup, theme and shared widgets"
status: completed
priority: P1
size: M
human_effort: 2-3h
dependencies: []
touches:
  - app/**
  - core/pubspec.yaml
  - .gitignore
  - docs/conventions/stack-notes.md
  - docs/conventions/agent-rules.md
acceptance:
  - cd core && dart pub get
  - cd core && dart test
  - cd app && flutter analyze
  - cd app && flutter test
---

# Phase 01: Project setup, theme and shared widgets

## Overview
Create the Flutter package, wire it to the core, bundle fonts and data, and build the token-driven theme plus the shared widgets every screen uses. Size M: setup risk (assets, SDK versions) and about ten small widgets.

## Requirements
Covers R1, R2, R3, R4, R20 (web test of core), part of R19 (token guard test).

## Architecture
- Flutter is at `$HOME/flutter/bin` (3.50.1, Dart 3.14.0); it is not on PATH by default. Run `export PATH=$HOME/flutter/bin:$PATH`.
- `flutter create --org dev.classicfm --project-name cfm_app --platforms=android,web,linux app`, then remove the template counter app and tests.
- `app/pubspec.yaml`: dependency `cfm_core: {path: ../core}`; dev: `flutter_test`, `flutter_lints`; assets: the two data files and fonts (see Decisions, data assets).
- `app/lib/theme/tokens.dart`: const colors and numbers mirroring `tokens.json` (primary, accent, neutral, result, position, semantic; spacing, radius, sizes, font sizes and weights, card shadow). `app_theme.dart` builds `ThemeData` from them (Material 3 colorScheme seeded from tokens, but widgets use token constants directly; set `useMaterial3: true` only to get sane defaults, override surfaces, text theme, no ink splash tint of default blue).
- `app/lib/main.dart`: lock orientation to landscape (`SystemChrome.setPreferredOrientations`), run `CfmApp`. `CfmApp` shows a placeholder home until phase 03.
- Layout rule: screens are designed at 844 x 390; use `LayoutBuilder` and flexible layouts, never fixed pixel widths for the whole screen.
- Shared widgets in `app/lib/ui/` (one file each, names from the component catalog): `primary_button`, `secondary_button`, `app_card`, `position_badge`, `condition_bar`, `result_chip`, `nav_rail`, `tag_chip`, `segmented_choice`.

## Changes
- `app/**` (create): package, theme, widgets, assets (`assets/fonts/Nunito-*.ttf`, `OFL.txt`).
- `core/pubspec.yaml` (modify): `sdk: ^3.14.0`.
- `.gitignore` (modify): Flutter ignores (`app/.dart_tool/`, `app/build/`, platform build dirs).
- `docs/conventions/stack-notes.md`, `agent-rules.md` (modify): Flutter path, commands, data-asset note, SDK constraint reason.

## Implementation Steps
- [x] 1. `export PATH=$HOME/flutter/bin:$PATH`; `flutter --version` confirms 3.50.1.
- [x] 2. Lower core SDK to `^3.14.0`; `cd core && dart pub get && dart test` (must stay green).
- [x] 3. Run core match tests on the web: `cd core && dart test -p chrome test/match test/rng`. Golden vectors must match; if they do not, stop and report (the RNG would not be portable).
- [x] 4. `flutter create` as above; delete template files.
- [x] 5. Download Nunito static TTFs (Regular, SemiBold, Bold, ExtraBold) and the OFL license from the Google Fonts repository into `app/assets/fonts/`; declare the family in pubspec.
- [x] 6. Declare `../data/balance.json` and `../data/names.json` as assets; run a trivial app that loads them with `rootBundle`. If Flutter rejects the paths, switch to the symlink fallback and note it in stack-notes.
- [x] 7. Write `tokens.dart`, `app_theme.dart`, the shared widgets, landscape lock.
- [x] 8. Write the token guard test and a widget test per shared widget (renders, tap callbacks).
- [x] 9. `flutter analyze`, `flutter test`; `flutter build web` succeeds.

## Tests
- `app/test/theme/tokens_test.dart`: reads `../docs/design/design-system/tokens.json`; every `color.semantic.*`, `color.result.*`, `color.position.*`, `color.primary.700`, `color.accent.400`, spacing and radius value equals the Dart constant.
- `app/test/ui/*_test.dart`: each shared widget builds without overflow at 844 x 390; buttons call their callback; `PositionBadge` shows letters; `ConditionBar` clamps 0-100.
- Core: existing suite plus the web run of match and rng tests (R20).

## Success Criteria
- [x] Acceptance commands pass; `flutter build web` succeeds.
- [x] Core golden vectors pass on web.
- [x] No hard-coded colors outside `tokens.dart` (grep for `Color(0x` in `app/lib` finds only that file).

## Risk Assessment
- Asset path outside package may be rejected: fallback symlink, decided in plan.md.
- `dart test -p chrome` needs a working Chrome driver download; if unavailable, run the golden check inside the app's test on the VM and report the web check as not done.
- Flutter 3.50.1 APIs may differ from older memory: check each API against the installed SDK, not from memory.

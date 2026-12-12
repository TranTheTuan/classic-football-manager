---
phase: 01
title: "Motion tokens and menu"
status: completed
size: S
human_effort: 1h
dependencies: []
touches:
  - docs/design/design-system/tokens.json
  - app/lib/theme/tokens.dart
  - app/lib/ui/nav_rail.dart
  - app/test/theme/tokens_test.dart
  - app/test/test_fonts.dart
  - app/test/ui/motion_test.dart
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test
---

# Phase 01: Motion tokens and menu

## Overview
Motion tokens and the animated navigation menu. Size S: one widget and tokens.

## Requirements
Covers R1-R4, R10.

## Architecture
- `tokens.json`: new top-level group `motion` with `duration` (`fast`, `base`, `$type: duration`) and `curve` (`ease-out`, `ease-in`, `$type: cubicBezier`), values per R1.
- `tokens.dart`: `static const motionFast = Duration(milliseconds: 180)`, `motionBase = Duration(milliseconds: 250)`, `easeOut = Curves.easeOutCubic`, `easeIn = Curves.easeInCubic`, and a top-level helper `Duration motion(BuildContext context, Duration d)` returning `Duration.zero` under reduced motion (R2). If `tokens.dart` must stay import-free of widgets, put `motion()` in `app_theme.dart` instead.
- `nav_rail.dart` `showNavMenu`: `transitionDuration: motion(context, T.motionBase)`; `transitionBuilder: (ctx, a, _, child) => SlideTransition(position: Tween(begin: Offset(-1, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: T.easeOut, reverseCurve: T.easeIn)), child: child)`. The barrier fade is built in.
- `NavRail` gets an optional `Animation<double>? animation` (from `pageBuilder`); each item is wrapped in `FadeTransition` and a 12 px `SlideTransition` driven by `CurvedAnimation(parent: animation, curve: Interval(start, end, curve: T.easeOut))` with `start = i * 30 / 250`, `end = (i * 30 + 70) / 250` (R4). Without an animation the rail draws as today.

## Changes
- Files in `touches`.

## Implementation Steps
- [x] 1. Tokens in JSON and Dart; extend `tokens_test.dart` to compare the motion durations and curve control points.
- [x] 2. Slide transition on `showNavMenu`.
- [x] 3. Staggered items in `NavRail`.
- [x] 4. `goTab` in `test/test_fonts.dart`: `pumpAndSettle()` after tapping Menu, before tapping the item.
- [x] 5. Analyze and test.

## Tests
- `test/ui/motion_test.dart`: R3 after tapping Menu and `pump(const Duration(milliseconds: 125))` the rail's left edge is below 0, after `pumpAndSettle()` it is 0; R2 with `MediaQuery(data: MediaQueryData(disableAnimations: true))` above the app the rail is at 0 after one `pump()`; R4 halfway through, the first item's opacity is above the last item's.
- `tokens_test.dart`: R1 motion tokens equal `tokens.json`.

## Success Criteria
- [x] Menu slides in and out; items stagger; reduced motion is instant; all tests green.

## Risk Assessment
- Tests that open the menu and tap at once will miss the item while it slides; step 4 handles the shared helper, search for other `bySemanticsLabel('Menu')` taps.

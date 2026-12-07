---
phase: 01
title: "Scaffold and domain model"
status: completed
priority: P1
size: S
human_effort: 1-2h
dependencies: []
touches:
  - core/**
  - data/balance.json
  - docs/conventions/agent-rules.md
  - docs/architecture/system-architecture.md
  - .gitignore
acceptance:
  - cd core && dart pub get
  - cd core && dart analyze
  - cd core && dart test
---

# Phase 01: Scaffold and domain model

## Overview
Create the Dart package and the immutable domain types every later phase uses. Size S: no logic beyond validation.

## Requirements
- Functional: types for Position, Player, Club, Formation, Tactics, Lineup, Balance; lineup validation returning a list of reasons.
- Non-functional: no `dart:io`, no Flutter, no `dart:math` Random inside `lib/`; files under about 200 lines, kebab-case file names.

## Architecture
```
core/
  pubspec.yaml          (name: cfm_core, sdk pinned, dev dep: test, lints)
  analysis_options.yaml
  lib/cfm_core.dart     (barrel)
  lib/src/model/        position.dart player.dart attributes.dart club.dart
                        formation.dart tactics.dart lineup.dart balance.dart
  test/model/
data/balance.json       (constants: ratings weights, tactic modifiers, wage/value curves)
```
- `Attributes`: ints 1-99: pace, passing, shooting, tackling, positioning, goalkeeping, stamina. `overall(position)` is a weighted mean using weights from Balance.
- `Player`: id, name, age, positions (primary + optional secondary), attributes, condition 0-100, morale 0-100, injuredUntilRound, suspendedRounds, wage, contractEndSeason, value.
- `Formation`: name + 11 slots (position + x/y hint). Presets 4-4-2, 4-3-3, 3-5-2, 4-2-3-1.
- `Tactics`: enums mentality (5), pressing (3), line (3), tempo (3), width (3).
- `Lineup`: formation, starters (11 player ids by slot), bench (up to 7), `validate(squad, round)` returns `List<LineupIssue>` (wrong count, duplicate, injured, suspended, no goalkeeper, unknown id).
- `Balance.fromJson(Map)`: validated, immutable; loading the file is the caller's job (tests, CLI, later Flutter assets).

## Related Code Files
- Create: all files listed above.
- Modify: `docs/conventions/agent-rules.md` Commands section (`cd core && dart test`, `dart analyze`); `.gitignore` for `.dart_tool/`, `build/`.
- Create: `docs/architecture/system-architecture.md` (short: layers engine / game-core / ui / storage, determinism rules, interface from spec section 7).

## Implementation Steps
1. Install Dart SDK (stable) and pin its version in `pubspec.yaml`.
2. `dart create -t package core`, trim template, add lints.
3. Write model types with `==`/`hashCode` via plain Dart (no codegen).
4. Write `balance.json` v1 with the constants needed by phases 02-03; add `schemaVersion`.
5. Implement `Lineup.validate` and unit tests for each issue kind.
6. Fill docs: commands and architecture note.

## Success Criteria
- [ ] Acceptance commands pass.
- [ ] Each LineupIssue kind has a test.
- [ ] `Balance.fromJson` rejects missing/negative constants with a clear message.

## Risk Assessment
SDK install may need sudo or a version manager; if blocked, stop and ask. Balance schema will change in phase 03: keep it versioned and additive.

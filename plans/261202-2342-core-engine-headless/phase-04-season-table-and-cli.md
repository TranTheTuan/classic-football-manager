---
phase: 04
title: "Season, table and CLI"
status: completed
priority: P1
size: M
human_effort: 2-3h
dependencies:
  - 03
touches:
  - core/lib/src/season/**
  - core/lib/src/ai/**
  - core/lib/cfm_core.dart
  - core/bin/sim.dart
  - core/test/season/**
  - core/test/ai/**
  - docs/architecture/system-architecture.md
acceptance:
  - cd core && dart analyze
  - cd core && dart test
  - cd core && dart run bin/sim.dart --seed 1 --seasons 3
---

# Phase 04: Season, table and CLI

## Overview
Fixtures, league table, per-round play, AI auto-lineup, and a CLI that proves the core works end to end. Size M.

## Requirements
- Functional: double round-robin fixtures (circle method, 30 rounds for 16 clubs, home/away balanced), table with points/GD/GF and tie-break rules, season runner that plays a round (all matches) and applies post-match effects (condition recovery, injuries and suspensions countdown, yellow-card accumulation), `autoLineup(squad, formation, round)` for AI and for the user's "auto-pick", AI tactics choice from relative strength.
- Non-functional: whole 30-round season simulates in well under 2 s on desktop; pure and deterministic.

## Architecture
- `season/fixtures.dart`: generator; `season/table.dart`: pure fold over results; `season/season-runner.dart`: `playRound(state, seed) -> state'` (immutable-style state holding squads' mutable stats snapshots).
- `ai/auto-lineup.dart`: best XI per formation by `overall(position)`, excluding injured/suspended, keeper required, bench by position cover.
- No money, contracts, transfers or aging here: next plans.
- CLI flags: `--seed`, `--seasons`, `--verbose` (print one match with event list), prints final table and aggregate stats. Reads `data/balance.json` and `data/names.json` from disk (I/O lives in `bin/` only).

## Related Code Files
- Create: files above and tests.
- Modify: barrel, architecture doc (add season layer and the CLI).

## Implementation Steps
1. Fixtures generator and tests: every pair meets twice, home/away once each, no club plays twice in a round, max two consecutive home or away.
2. Table and tie-break tests with hand-computed fixtures.
3. Auto-lineup with tests (injured excluded, keeper present, valid per `Lineup.validate`).
4. Season runner and post-match effects; invariant tests: valid lineups every round, suspended players never play, squad sizes unchanged, points sum equals 3 x decisive + 2 x draws.
5. CLI and a smoke test that runs 10 seasons for several seeds with no exception and no invariant violation.
6. Determinism test: two runs with same seed produce identical output.

## Success Criteria
- [ ] Acceptance commands pass.
- [ ] 10 seasons x 20 seeds run without invariant violation.
- [ ] Strongest club finishes top-3 in most seasons across seeds (league is not random noise), and a weak club rarely wins the title.
- [ ] README of `core/` (short) shows how to run the CLI.

## Risk Assessment
Strength spread from phase 02 and the engine from phase 03 interact: if titles are too random or too predictable, tune in `balance.json` only, not by special-casing. Players without aging mean ten seasons are a stress test, not a realism test.

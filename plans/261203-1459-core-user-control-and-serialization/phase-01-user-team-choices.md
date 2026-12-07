---
phase: 01
title: "User team choices in playRound"
status: completed
priority: P1
size: S
human_effort: 1h
dependencies: []
touches:
  - core/lib/src/season/**
  - core/lib/cfm_core.dart
  - core/test/season/**
  - docs/architecture/system-architecture.md
acceptance:
  - cd core && dart analyze
  - cd core && dart test test/season
  - cd core && dart test test/match
---

# Phase 01: User team choices in playRound

## Overview
Let the caller override lineup, tactics and half-time changes for chosen clubs. Size S: one new type and a few lines in `playRound`.

## Requirements
Covers R1, R2, R3, R4, R5, R9.

## Architecture
- `TeamChoice { Lineup? lineup; Tactics? tactics; HalftimeChange? halftime }`, all optional, const constructor.
- In `playRound`, per fixture, resolve each side: `choice?.lineup ?? autoLineup(...)`, `choice?.tactics ?? aiTactics(own, opp)`. AI tactics use `lineupStrength` of the lineups actually used.
- Validate supplied lineups with `Lineup.validate`; throw `ArgumentError`. Validate `choices.keys` against club ids before simulating.
- `halftime` goes into `MatchInput.halftimeChanges` under the side the club plays.
- `PlayedMatch` gains `homeTactics`, `awayTactics`.
- Invariant: empty `choices` produces exactly the old behavior and RNG use.

## Changes
- `core/lib/src/season/team_choice.dart` (create): `TeamChoice`.
- `core/lib/src/season/season_runner.dart` (modify): `choices` parameter, resolution, validation, tactics on `PlayedMatch`.
- `core/lib/cfm_core.dart` (modify): export `team_choice.dart`.
- `docs/architecture/system-architecture.md` (modify): one line on user choices.

## Implementation Steps
- [ ] 1. Add `TeamChoice` and export it.
- [ ] 2. Add the unknown-club check, then lineup/tactics/half-time resolution in `playRound`.
- [ ] 3. Add tactics fields to `PlayedMatch` and fill them.
- [ ] 4. Write tests; run the season and match suites.
- [ ] 5. Run the CLI for seed 1 and confirm unchanged output.

## Tests
`core/test/season/team_choice_test.dart`:
- R1: a chosen lineup appears in `PlayedMatch.homeLineup` or `awayLineup` for that club; others stay automatic.
- R1: chosen tactics appear in `homeTactics` or `awayTactics`.
- R2: lineup with an injured player throws `ArgumentError`; unknown club id throws `ArgumentError`.
- R3: a valid half-time substitution shows as a minute-45 substitution event for that club; an invalid one throws `ArgumentError`.
- R5: `playRound` with `{}` and without `choices` give identical results (compare result signatures); existing season and golden tests pass unchanged.

## Success Criteria
- [ ] Acceptance commands pass.
- [ ] CLI output for `--seed 1 --seasons 3` is unchanged.

## Risk Assessment
Low. Risk: accidentally changing RNG consumption for no-choice runs; the unchanged golden and CLI checks catch it.

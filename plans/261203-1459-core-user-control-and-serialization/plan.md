---
title: "Core: user team choices and serializable season state"
status: completed
priority: P1
sources:
  - "spec: file:plans/reports/brainstorm-261203-1459-next-step-after-core-report.md"
authoritative: "spec: file:plans/reports/brainstorm-261203-1459-next-step-after-core-report.md"
---

# Core: user team choices and serializable season state

Step 1 of the vertical-slice route: the two gaps any UI hits first. Today `playRound` picks lineup and tactics for every club, and `SeasonState` cannot be turned into JSON. Both are small additions to `core/` (pure Dart, no I/O).

## Requirements

- R1: `playRound(state, seed, balance, {choices})` takes an optional `Map<String, TeamChoice>` keyed by club id. `TeamChoice` has optional `lineup`, `tactics`, `halftime` (a `HalftimeChange`). Missing parts fall back to `autoLineup` with `aiFormation` and `aiTactics`.
- R2: A supplied lineup is checked with `Lineup.validate(squad, round)`; any issue throws `ArgumentError` naming the club and the issues. An unknown club id in `choices` throws `ArgumentError`. AI lineups keep throwing `StateError` on an invalid result.
- R3: A supplied `halftime` is passed to the match as that club's half-time change for its side (home or away). An invalid substitution surfaces the engine's `ArgumentError`.
- R4: `PlayedMatch` also exposes `homeTactics` and `awayTactics` (the tactics actually used) so a UI can show them.
- R5: With no `choices` (or an empty map) results are identical to today: season tests and golden vectors stay green unchanged.
- R6: `Attributes`, `Player`, `Club`, `Fixture`, `FixtureResult` and `SeasonState` have `toJson()` returning `Map<String, dynamic>` of plain JSON types, and matching `fromJson`. `SeasonState.toJson` contains `schemaVersion: 1`.
- R7: `fromJson` rejects a wrong or missing `schemaVersion` and malformed structure with `FormatException`.
- R8: Round trip is lossless and behavior-preserving: playing the next round from a restored state gives the same results as from the original.
- R9: `core/lib` still has no `dart:io`, no `dart:math` (existing test enforces it).

## Phases

| Phase | Title | Status | Size | Depends on |
|---|---|---|---|---|
| 01 | User team choices in playRound | completed | S | none |
| 02 | Serializable season state | completed | S | 01 |

## Acceptance (plan level)

- From `core/` with `dart` on PATH: `dart analyze` clean, `dart test` green.
- `dart run bin/sim.dart --seed 1 --seasons 3` output unchanged from before the plan.

## Decisions

### Half-time changes are pre-set, not interactive
- Chosen: the caller supplies half-time tactics and substitutions before the round (`TeamChoice.halftime`); the match runs to the end in one call
- Alternatives: split `simulate` into first and second half so the UI can pause at half-time
- Why: the pause needs a resumable match state and is a bigger engine change; the first UI slice works without it
- Review later: yes

### One user club per round is not enforced
- Chosen: `choices` accepts any set of club ids
- Alternatives: a single `userClubId` parameter
- Why: the same mechanism serves tests, spectate mode and later online use; no extra code
- Review later: no

### Serialization is hand-written
- Chosen: `toJson`/`fromJson` by hand on the model classes, no codegen or packages
- Alternatives: `json_serializable`
- Why: the core has no runtime dependencies and the types are few
- Review later: no

### State JSON carries full squads
- Chosen: `SeasonState.toJson` embeds all clubs and players (about 400 players)
- Alternatives: store only deltas against a regenerated world
- Why: simple, self-contained saves; the size is small; deltas break when generation changes
- Review later: yes

## Out of scope

- Interactive half-time pause, in-match substitutions chosen live.
- Save slots, file storage and schema migrations (a later save/load plan); only the JSON shape and version field.
- Serializing `Lineup`, `Tactics` and `TeamChoice` (the app holds them; add when saves need them).
- UI, finance, transfers, aging.

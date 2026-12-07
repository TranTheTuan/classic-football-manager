---
title: "Headless core: domain model, world generator, match engine, season"
status: completed
priority: P1
sources:
  - "spec: file:plans/261202-2342-core-engine-headless/reports/brainstorm-spec.md"
authoritative: "spec: file:plans/261202-2342-core-engine-headless/reports/brainstorm-spec.md"
---

# Headless core (sub-project 1 of 4)

Pure-Dart package `core/` with no UI, no I/O, no Flutter dependency. Delivers a playable-in-CLI season: generate a fictional 16-club league, simulate matches with tactics, run full seasons, print the table. Everything later (Flutter UI, finance, AI transfers, save/load, Go server) builds on this.

## Scope

In: domain model, `balance.json`, seeded deterministic RNG, world generator, probability-based match engine (event stream), double round-robin fixtures, league table, auto-lineup for AI clubs, CLI `core/bin/sim.dart`, statistical + invariant tests.

Out (separate plans, in order): game-core state/finance/contracts, AI transfer market, player aging/progression, save/load, Flutter UI, then online (Go server, per-phase sim, 2D replay).

## Phases

| Phase | Title | Status | Size | Depends on |
|---|---|---|---|---|
| 01 | Scaffold and domain model | completed | S | none |
| 02 | Seeded RNG and world generator | completed | M | 01 |
| 03 | Match engine | completed | L | 02 |
| 04 | Season, table and CLI | completed | M | 03 |

## Acceptance (plan level)

- `dart test` green in `core/`; `dart analyze` clean.
- `dart run bin/sim.dart --seed 1 --seasons 10` completes with no invariant violation.
- Same seed + same input gives byte-identical output (determinism test).
- Statistical targets in phase 03 hold over 2000 simulated matches.

## Decisions

### Stack for the offline MVP
- Chosen: Flutter later, pure-Dart `core/` package now; no Go yet
- Alternatives: Go engine via gomobile; React Native with TypeScript engine
- Why: MVP is offline, so a server engine is not needed; gomobile adds mobile build cost for no MVP benefit
- Review later: yes

### Engine portability to Go
- Chosen: engine uses only integers for outcome-affecting math, own PRNG (not `dart:math`), constants in `data/balance.json`, no I/O in `lib/`
- Alternatives: use `dart:math` Random and doubles
- Why: lets a Go port reproduce results from the same seed and golden vectors when online arrives
- Review later: yes

### Simulation depth
- Chosen: per-minute probability model from aggregate unit ratings; event list is the stable interface
- Alternatives: per-phase positional sim
- Why: spec decision; interface allows swapping the inside later
- Review later: no

### Package location
- Chosen: single package at `core/`; Flutter app will be added later as `app/`
- Alternatives: repo-root Dart package; melos monorepo
- Why: keeps root free for the app and docs; melos is unneeded for two packages
- Review later: no

## Risks and unknowns

- Dart/Flutter SDK is not installed on this machine (`which dart` finds nothing); phase 01 includes installing it. Could grow human effort if the package manager or version pinning is awkward.
- Balance tuning is the main time sink in phase 03; targets are stated so tuning has a stop condition.
- Spec text mentions a Go canonical engine; this plan defers that until online work.

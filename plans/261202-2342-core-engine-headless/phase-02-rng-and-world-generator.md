---
phase: 02
title: "Seeded RNG and world generator"
status: completed
priority: P1
size: M
human_effort: 2-3h
dependencies:
  - 01
touches:
  - core/lib/src/rng/**
  - core/lib/src/world/**
  - core/lib/cfm_core.dart
  - core/test/rng/**
  - core/test/world/**
  - data/names.json
acceptance:
  - cd core && dart analyze
  - cd core && dart test test/rng test/world
---

# Phase 02: Seeded RNG and world generator

## Overview
Deterministic PRNG and a generator that produces a fictional league. Size M: distributions need care but no hard algorithms.

## Requirements
- Functional: `Rng(seed)` with `nextInt(max)`, `chance(perMille)`, `pick(list)`, `shuffle`, `fork(label)` for independent sub-streams; `generateWorld(seed, balance, names)` returns league with 16 clubs x 25 players.
- Non-functional: RNG is integer-only, 32-bit safe (works on VM and web), identical output for the same seed on every platform; no I/O in `lib/`.

## Architecture
- RNG: xorshift32-style or splitmix-style with explicit masking `& 0xFFFFFFFF`; `fork` derives a new seed by hashing parent state + label.
- Squad composition per club: 3 GK, 8 DEF, 8 MID, 6 FWD = 25. Age 17-36, bell-shaped around 26. Overall bell-shaped; club strength tier spreads clubs (top, mid, bottom) so the league has a realistic gap, not 16 equal teams.
- Fictional names from `data/names.json` (first/last name pools, several cultures; club name = place + suffix pools). Guarantee unique player ids and unique club names within a world; ids are stable strings, not names.
- Wage and value derived from overall and age through curves in `balance.json`.
- Generator output is plain model objects from phase 01.

## Related Code Files
- Create: `core/lib/src/rng/rng.dart`, `core/lib/src/world/world-generator.dart`, `core/lib/src/world/name-pools.dart`, `data/names.json`, tests.
- Modify: `core/lib/cfm_core.dart` barrel, `data/balance.json` (generator constants).

## Implementation Steps
1. Implement `Rng` plus tests: fixed-seed golden sequence (first 20 values hard-coded), range bounds, `fork` independence, no use of `dart:math`.
2. Write `names.json` with enough entries (>=200 first, >=200 last) so collisions are rare; document that names are fictional and any resemblance to real persons should be checked by a test denylist file `data/name-denylist.json` seeded with a handful of obvious real famous names.
3. Implement generator and tests: squad sizes, position counts, uniqueness, age and overall ranges, club tier spread (best club avg overall exceeds worst by a set margin), determinism (same seed -> deep-equal world; different seed -> differs).
4. Export from barrel.

## Success Criteria
- [ ] Golden RNG sequence test passes.
- [ ] 200 seeds generate valid worlds with all invariants.
- [ ] No generated name appears in the denylist.

## Risk Assessment
Name quality and cultural variety are subjective: start with a small, sensible pool and let the user extend `names.json`. Any change to RNG algorithm later invalidates golden vectors; treat it as frozen after this phase.

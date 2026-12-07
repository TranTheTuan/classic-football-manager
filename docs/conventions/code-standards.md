---
description: Dart code standards for core/: determinism rules, structure, naming, tests and balance workflow; read before editing core/
---

# Code standards

## Determinism (hard rules)

- `core/lib/` has no `dart:io`, no Flutter, no `dart:math`; a test enforces this.
- Outcome-affecting math is integer-only. Randomness only through `Rng`; use `fork(label)` for independent streams.
- The RNG algorithm and the match event interface are frozen: changing them breaks golden vectors and the future Go port.
- Constants live in `data/balance.json` (versioned, additive). Never hard-code balance numbers in the engine, and never special-case results to fix balance.
- Data files are read only in `bin/`, `tool/` and tests.

## Structure and naming

- Dart files use snake_case (Dart lint). Split a file when it passes about 200 lines along a real boundary.
- Model types are immutable; change state with `copyWith`. Equality is written by hand (no codegen).
- Export public API through `lib/cfm_core.dart`.

## Tests and checks

- From `core/`: `dart analyze` (must be clean) and `dart test`.
- Statistical targets are tests (2000 matches); tune `balance.json` until they hold.
- Changing match behavior: re-run the golden test, and regenerate `test/match/golden/vectors.json` (`WRITE_GOLDEN=1 dart test test/match`) only when the change is intended.

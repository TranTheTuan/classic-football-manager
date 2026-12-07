# cfm_core

Headless, deterministic engine for Classic Football Manager: domain model, seeded RNG, world generator, match engine, season.

```
export PATH=$HOME/dart-sdk/bin:$PATH   # Dart SDK 3.14
dart pub get
dart analyze && dart test
dart run bin/sim.dart --seed 1 --seasons 10 [--verbose]   # table + aggregate stats
dart run tool/match_stats.dart 2000 [awayBoost]            # balance tuning aggregates
```

Constants live in `../data/balance.json`; `lib/` does no I/O. Golden match vectors: `test/match/golden/vectors.json`.

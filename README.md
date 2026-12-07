# Classic Football Manager

A classic, offline-first football manager game: squad, tactics, matches, seasons, transfers. No gacha, no paywalls, no timers, no real-money features.

**Status:** the headless core (`core/`, pure Dart) works: fictional league generation, a deterministic match engine, double round-robin seasons and a CLI. The Flutter app (`app/`) plays the core loop in landscape: pick a lineup by drag and drop, set tactics, play a round, watch the match feed, see the result and table, finish a 30-round season. Finance, transfers, player aging and saves are planned.

## Run it

```bash
export PATH=$HOME/dart-sdk/bin:$PATH   # or any Dart >= 3.14 (Flutter's bundled Dart works)
cd core
dart pub get
dart run bin/sim.dart --seed 1 --seasons 3
dart analyze && dart test
```

## Run the app

See [app/README.md](app/README.md).

## Layout

- `core/`: Dart package `cfm_core` (model, rng, world, match, season, ai)
- `app/`: Flutter app `cfm_app` (UI over `cfm_core`)
- `data/`: `balance.json`, `names.json`, `name-denylist.json`
- `docs/`: living documentation (start at [docs/README.md](docs/README.md))
- `plans/`: dated plans and reports

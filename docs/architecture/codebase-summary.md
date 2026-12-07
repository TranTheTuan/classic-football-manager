# Codebase summary

**Last Updated**: 2026-12-03

Pure Dart package `cfm_core` in `core/` (about 1,000 lines of library code and 900 of tests), driven by constants in `data/`.

Flutter app `cfm_app` in `app/` (core loop UI): `lib/game/` (`GameController` ChangeNotifier plus `GameScope`, lineup editing helpers), `lib/theme/` (tokens mirrored from `docs/design/design-system/tokens.json`), `lib/ui/` (shared widgets), `lib/screens/` (home, squad, player card, training, transfers, match, result, table). The UI only reads state and calls controller actions; rules stay in `cfm_core`. Tests in `app/test/`; owner review screenshots come from `app/tool/screenshots.dart`.

| Path | Purpose |
|---|---|
| `core/lib/src/model/` | Immutable domain types: Position, Attributes, Player, Club, Formation, Tactics, Lineup (with validator), Balance |
| `core/lib/src/rng/rng.dart` | Frozen xorshift32 RNG with `fork(label)` |
| `core/lib/src/world/` | `generateWorld(seed, balance, names)`, name pools |
| `core/lib/src/match/` | `simulate(MatchInput, seed)`, events, stats, team ratings, config read from balance |
| `core/lib/src/ai/` | `autoLineup`, `aiTactics`, `lineupStrength` |
| `core/lib/src/season/` | Fixtures, table, `SeasonState` (chips, training sessions, cash, auction, pending signings), `playRound` (round prize), player care (`applyCare`) |
| `core/lib/src/training/` | Exercise catalogue and `train` |
| `core/lib/src/transfer/` | Auction (`newAuctionList`, `lotState` replay, `canBid`, `placeBid`, `settleAuction`), squad market (`signPending`, `sellPlayer`, `releasePlayer`), `formatMoney` |
| `core/bin/sim.dart` | CLI; the only code that reads data files |
| `core/tool/match_stats.dart` | Balance tuning aggregates |
| `core/test/` | Unit, statistical, golden-vector and season invariant tests |
| `data/` | `balance.json` (versioned constants), `names.json`, `name-denylist.json`, `training.json` (exercises) |

Data flow: `balance.json` + `names.json` → `generateWorld` → `SeasonState.start` → `playRound` (auto-lineup → `simulate` → post-match effects) → table.

Auctions: a list stores only its seed, times and the user's bid seconds; `lotState` replays every second up to now (user bids first, then each AI from its own RNG stream), so results are deterministic and a list that ended while the app was closed settles on the next `settleAuction`. Only the app reads the wall clock (`GameController.now`, injectable in tests).

Public entry point: `core/lib/cfm_core.dart` (barrel).

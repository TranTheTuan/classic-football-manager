# Codebase summary

**Last Updated**: 2026-12-14

Pure Dart package `cfm_core` in `core/` (about 1,000 lines of library code and 900 of tests), driven by constants in `data/`.

Flutter app `cfm_app` in `app/` (core loop UI): `lib/screens/home/` (Home with `NextMatchHero`, `LastResultCard`), `lib/game/` (`GameController` ChangeNotifier plus `GameScope`, `LiveMatchController` clock and `MatchDraft` and `match_draft_ops` (draft to Sub/Swap ops), lineup editing helpers, `SaveStore` and `AutoSave`), `lib/online/` (friends and the `match` squad snapshot: Supabase API behind a `FriendsApi` interface, `FriendsController`, `OnlineSession`, `ProfilePublisher`, club snapshot, Google `AccountLink`), `lib/theme/` (tokens mirrored from `docs/design/design-system/tokens.json`), `lib/ui/` (shared widgets, including the `shake.dart` and nav rail animations), `lib/screens/` (home, squad, player card, training, transfers, club, coach, friends, match, result, table). The UI only reads state and calls controller actions; rules stay in `cfm_core`. Tests in `app/test/`; owner review screenshots come from `app/tool/screenshots.dart`.

| Path | Purpose |
|---|---|
| `core/lib/src/model/` | Immutable domain types: Position, Attributes, Player, Club, ClubProfile, CoachProfile, Formation, Tactics (JSON), Lineup (with validator), Balance |
| `core/lib/src/rng/rng.dart` | Frozen xorshift32 RNG with `fork(label)` |
| `core/lib/src/world/` | `generateWorld(seed, balance, names)`, name pools |
| `core/lib/src/match/` | `MatchSession` (minute-by-minute, `check`/`apply` changes), `simulate` on top of it, `LiveMatch` (AI reaction at 60'/75', `startFriendly`), `SideView`, `MatchChange`, events, stats, team ratings, config read from balance |
| `core/lib/src/ai/` | `autoLineup`, `aiTactics`, `aiReact`, `lineupStrength` |
| `core/lib/src/season/` | Fixtures, table, `SeasonState` (chips, training sessions, cash, auction, pending signings, player stats, club history), `playRound` (round prize, player stats), `startRound`/`finishRound` (the user's match stays live), `nextSeason(historyClubId:)`, club stats (`clubSeasonStats`, `leader`), player care (`applyCare`) |
| `core/lib/src/training/` | Exercise catalogue and `train` |
| `core/lib/src/transfer/` | Auction (`newAuctionList`, `lotState` replay, `canBid`, `placeBid`, `settleAuction`), squad market (`signPending`, `sellPlayer`, `releasePlayer`), `formatMoney` |
| `core/bin/sim.dart` | CLI; the only code that reads data files |
| `core/tool/match_stats.dart` | Balance tuning aggregates |
| `core/test/` | Unit, statistical, golden-vector and season invariant tests |
| `data/` | `balance.json` (versioned constants), `names.json`, `name-denylist.json`, `training.json` (exercises) |

Data flow: `balance.json` + `names.json` → `generateWorld` → `SeasonState.start` → `playRound` (auto-lineup → `simulate` → post-match effects) → table.

Auctions: a list stores only its seed, times and the user's bid seconds; `lotState` replays every second up to now (user bids first, then each AI from its own RNG stream), so results are deterministic and a list that ended while the app was closed settles on the next `settleAuction`. Only the app reads the wall clock (`GameController.now`, injectable in tests).

Saved game: the app keeps one `save.json` (save version, seed, user club, `SeasonState`, lineup draft, tactics, club and coach profiles). `openGame` reads it at launch; an unreadable save is renamed `save-corrupt-<ms>.json` and a new game starts. `AutoSave` writes after changes (at most once per 500 ms, temp file then rename) and when the app is paused. Store kits and crests are app-side lists (`lib/ui/kit_store_catalog.dart`); the profile keeps only their indexes.

Public entry point: `core/lib/cfm_core.dart` (barrel).

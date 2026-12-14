# System architecture

Layers (see `plans/261202-2342-core-engine-headless/reports/brainstorm-spec.md`):

- `core/` (pure Dart, package `cfm_core`): domain model, seeded RNG, world generator, match engine, season. No I/O in `lib/`; `bin/` does the file reading.
- game-core (later): season state, finance, transfers, AI.
- ui (Flutter `app/`, core loop built): `GameController` (ChangeNotifier) wraps `SeasonState`, the user's lineup draft and tactics, and calls `playRound` with the user's `TeamChoice`; screens read it through `GameScope` and hold no rules. Match feed is replayed from `MatchResult.events`.
- storage (later): versioned saves.

Shared data: `data/balance.json` (versioned, additive), `data/names.json`.

## Determinism rules

Same seed + same input = same output on every platform. Integer-only outcome math, own PRNG (not `dart:math`), constants from `balance.json`. This lets a Go port reproduce results from golden vectors.

## Match interface (frozen in phase 03)

`simulate(MatchInput, seed) -> MatchResult { score, events[], stats, ratings }`; event = `{minute, type, playerIds, teamSide, data}`. Narrative text is UI-side via `textKey`.

## Season layer (phase 04)

`SeasonState` (squads, fixtures, results, yellow counts) advances with `playRound(state, seed, balance)`: AI auto-lineup + tactics from relative strength, match simulation, then post-match effects (condition recovery, injuries, bans). Table order: points, goal difference, goals for, club id. `core/bin/sim.dart` is the CLI and the only place that reads data files.

`playRound` takes optional per-club `TeamChoice` (lineup, tactics, half-time changes); unlisted clubs stay AI. Half-time changes are pre-set before the round, not an interactive pause.

## Live match (session)

`MatchSession(input, seed)` holds the whole match state (teams, RNG, events, minute). `advanceTo(minute)` plays minutes; `check`/`apply(side, MatchChange)` change tactics and lineup between minutes (`Sub`, `Swap` ops, all or nothing). `simulate` is a session run to the end, so results, golden vectors and the RNG draw order are unchanged. `LiveMatch` wraps a session with a human side; the AI side reacts at minutes 60 and 75 (`aiReact`), independent of how `advanceTo` is chunked. `startRound` simulates every other fixture of the round exactly as `playRound` does and keeps the user's match live; `finishRound` applies the post-match effects. `startFriendly` runs a `LiveMatch` with no season. In the app, `LiveMatchController` is the virtual clock (a periodic timer, 2.5 s per minute, no pause or skip) and `MatchDraft` holds the unconfirmed target arrangement (players taken off are kept on the bench as frozen entries); the season only changes in `GameController.finishMatch`, and nothing is saved mid-match.

## State JSON

`SeasonState.toJson()` / `fromJson()` (plain JSON types, `schemaVersion: 1`) include full squads, fixtures, results and yellow counts. `fromJson` throws `FormatException` on a wrong version or malformed data. Saves, slots and migrations come in a later plan.

## Online (friends)

The career stays on the device. Friends use Supabase (Postgres with row level security, anonymous auth; `supabase/migrations/`). The app holds only the project URL and publishable key (`--dart-define`). Tables: `profiles` (friend code and a published club snapshot), `friend_requests`, `friendships`; all changes to them go through `security definer` RPCs (`lookup_code`, `send_request`, `respond_request`, `cancel_request`, `remove_friend`). The app publishes a snapshot after auto-save (at most once a minute) and reads friends through `app/lib/online/`; without a network the game is unchanged and only the Friends screen says it needs a connection. The profile snapshot also carries a `match` object (`matchVersion` 1: formation, XI and bench ids, tactics and every player) so friends can play against the squad; friends can therefore read each other's full squad attributes (fictional names, accepted). An anonymous account can be linked to Google (Coach screen) so a new device restores the same code and friends. Setup and commands: `docs/conventions/stack-notes.md`, `docs/conventions/deployment/local.md`.


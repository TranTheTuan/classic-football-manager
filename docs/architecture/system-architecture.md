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

## State JSON

`SeasonState.toJson()` / `fromJson()` (plain JSON types, `schemaVersion: 1`) include full squads, fixtures, results and yellow counts. `fromJson` throws `FormatException` on a wrong version or malformed data. Saves, slots and migrations come in a later plan.

## Online (friends)

The career stays on the device. Friends use Supabase (Postgres with row level security, anonymous auth; `supabase/migrations/`). The app holds only the project URL and publishable key (`--dart-define`). Tables: `profiles` (friend code and a published club snapshot), `friend_requests`, `friendships`; all changes to them go through `security definer` RPCs (`lookup_code`, `send_request`, `respond_request`, `cancel_request`, `remove_friend`). The app publishes a snapshot after auto-save (at most once a minute) and reads friends through `app/lib/online/`; without a network the game is unchanged and only the Friends screen says it needs a connection. An anonymous account can be linked to Google (Coach screen) so a new device restores the same code and friends. Setup and commands: `docs/conventions/stack-notes.md`, `docs/conventions/deployment/local.md`.


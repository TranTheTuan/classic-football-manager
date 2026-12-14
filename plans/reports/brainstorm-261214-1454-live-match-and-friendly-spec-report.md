# Live match (4 tabs) and friendly vs friend: feature spec

Date: 2026-12-14. Output: feature spec. Status: awaiting owner review. No code written.

## Problem

The match screen is a replay of a result computed up front. Tactics and subs are fixed before kickoff (half-time only), so the player cannot react. The target is the original design (Top Eleven "Live Match"): 4 pages, a longer match, and friendlies against friends.

## Decisions (owner, 2026-12-14)

- Engine: resumable simulator (option A).
- Friendly: against the friend's published snapshot, async; the friend is played by AI (option I).
- Same match screen for league and friendly matches.
- Spec all three pieces; build in order 1, 2, 3.

Recorded defaults (not asked; change if wrong):

- Match length stays 90 virtual minutes (+ stoppage). Balance constants untouched.
- Default speed about 2.5 s per virtual minute (about 4 min a match); toggle 1x / 2x / skip to end. Auto-pause on goal and red card for the user's team, and at 45'.
- Substitution limit stays `match.maxSubs`. Subs and tactic changes allowed at any minute, but only through the Confirm button (draft, then confirm).
- The match clock keeps running while the user edits a draft (like the original); the user can pause. A confirmed change applies at the minute of confirmation.
- AI opponent adjusts tactics at fixed minutes (60', 75') from score and strength; it never subs by hand beyond existing auto-sub on injury.
- Friend's side is controlled by the same AI as league opponents, using the snapshot's lineup and tactics as its start.

## Out of scope

Real-time two-player live play, Go server, 2D match view, result stored for the friend, friend notifications, gifts, rewards or league points for friendlies.

## Scout summary (touchpoints)

- `core/lib/src/match/match_simulator.dart`: one `simulate(input, seed)` with local closures (`emit`, `removeOrSub`, `applyHalftime`); `HalftimeChange` is the only change path.
- `core/lib/src/season/season_runner.dart`: `playRound` simulates all fixtures and applies post-match effects; `TeamChoice.halftime`.
- `app/lib/game/game_controller.dart`: `playRound()` then `/match` route; `userMatch` holds the played match.
- `app/lib/screens/match/`: `match_screen.dart`, `match_playback.dart` (215 ms per minute, filtered feed), `event_text.dart`.
- Reuse: `screens/squad/lineup_tab.dart`, `tactics_tab.dart`, `tab_pager.dart`, `screens/friends/squad_comparison.dart`, `club_comparison_popup.dart`, `ui/formation_pitch.dart`, `ui/score_header.dart`, `ui/event_tile.dart`.
- Friends: `app/lib/online/profile_snapshot.dart` holds formation and XI (name, pos, age, quality) only; `supabase/migrations/` owns the tables.
- Mockups: `docs/design/mockups/match/topeleven7-600x338.jpg` (original), `friends/app/compare-squad.png`, `core-loop/app/squad.png`, `squad-tactics.png`.

## Piece 1: resumable match engine (core)

Goal: same result as today when no changes are made, and changes take effect from the minute they are applied.

Design:

- Turn the body of `simulate` into a `MatchSession` class (state: teams, rng, goals, stats, bans, minute, stoppage). `simulate(input, seed)` becomes `session.advanceTo(end)` so existing callers and golden vectors are unchanged.
- Public API: `MatchSession.start(input, seed)`, `advanceTo(minute)` returns the new events, `applyChange(side, {Tactics? tactics, List<(String out, String in)> subs, Lineup? positions})`, `result()` once finished.
- Validation of a change reuses the half-time checks (player on pitch, on bench, `maxSubs`); invalid change throws `ArgumentError`, the app disables the action beforehand.
- Position swaps between pitch players (the lineup tab drag) are supported as `moveTo` on `PitchPlayer`; if this is large, defer to a later round and allow subs and tactics only (flagged risk).
- The half-time hook stays for the scripted `halftimeChanges` used by AI and tests.
- `playRound` splits into: simulate all non-user fixtures and keep the user's fixture as a session; `finishRound(sessionResult)` applies post-match effects (condition, injuries, bans, prize, stats) for the user's match.

Acceptance:

- Golden vectors and season invariant tests pass unchanged with no changes applied.
- Same seed plus same change list at the same minutes gives an identical result.
- A change at minute m never alters events at minutes <= m.
- Unit tests: change at 30', at 45', invalid sub, sub limit, red card then change.

Risk: the largest piece; touches frozen interface ("Match interface frozen in phase 03"). Keep `MatchResult` shape.

## Piece 2: live match UI (app)

Screen `MatchScreen` becomes a 4-page pager (dots at the top, like the Squad screen), default page 2. The clock and score bar stay visible on every page (as in the original).

| Page | Content |
|---|---|
| 1 Opponent | Opponent formation on a pitch plus squad list (POS, NAME, ROLES, AGE, QUALITY), like `compare-squad.png`. Data from the live opponent, not the snapshot. |
| 2 Live (default) | Two halves, one per team (home left or top, away the other), each with its kit, crest and name. An event appears in the half of the team it belongs to (goal, chance, card, injury, sub). Bottom: commentary line plus the minute bar (e.g. `45'` with a progress bar), as in the original. |
| 3 Lineup | The existing lineup tab, bound to the live session: pitch, bench, drag to swap on-pitch positions or sub. Shows condition. Sent-off and used players locked. |
| 4 Tactics | The existing tactics tab, applied at once. |

Controls: speed toggle, skip to end, pause.

Confirm rule (owner requirement): nothing reaches the `MatchSession` until the user presses Confirm.

- Pages 3 and 4 edit a local **draft** (lineup, bench, tactics) copied from the session's current state. Drag and drop, formation picks and tactic toggles change only the draft; the pitch on page 2 and the engine are untouched.
- While the draft differs from the live state, pages 3 and 4 show a "Confirm" button (enabled) and a "Cancel" button (resets the draft to the live state). With no difference both are disabled. The pager dots show a marker on pages with unconfirmed edits, and leaving the match screen with a pending draft asks to confirm or discard.
- One shared draft for pages 3 and 4, one Confirm applies lineup and tactics together as a single `applyChange` at the current virtual minute.
- Validation runs at Confirm against the live state (the draft may be stale: a player was injured or sent off, or the sub limit was reached meanwhile). Invalid items are rejected with a short message and the draft is refreshed; valid items are not half-applied (all or nothing).
- After Confirm, the feed shows substitution and tactic events on the user's side, and the draft resets to the new live state.
- Draft state lives in the app (a small ChangeNotifier), not in core; core only sees confirmed changes.

Refactor: lift lineup and tactics tab bodies so they can run against either the season draft or a `MatchSession`. Prefer parameterising the existing widgets (callbacks plus data) over copying them.

Acceptance:

- Opening a league match shows page 2 and the clock advances at the chosen speed.
- A goal for team X shows in X's half only; commentary and minute update for every notable event.
- Dragging a player or changing a tactic does not change the match (events and ratings stay identical) until Confirm is pressed; Cancel restores the live state.
- A sub confirmed on page 3 at minute m shows in the feed and changes the XI from m onward.
- Tactics confirmed on page 4 affect later events (test by ratings change).
- A draft sub for a player who got injured before Confirm is rejected with a message and nothing is applied.
- Lineup and tactics edits are confirmed together with one button.
- Leaving and returning to the app keeps the match in the right minute (clock is driven by a virtual minute counter, not wall-clock time).
- Full time shows the "See result" button; result and table are unchanged in meaning.
- Widget tests with injected clock; screenshot tool updated for the four pages.

## Piece 3: friendly with a friend

- Entry: Friends screen, friend detail popup, "Invite to friendly" (the button already exists in the mockup).
- Data: publish a `matchSnapshot` with the full squad (players with attributes, ages, positions), lineup, bench, tactics and kit info. Version field like `profileVersion`; readers ignore unknown fields. Store with the profile; same row-level-security rules (visible to accepted friends only).
- Friendly match: build a `MatchInput` from the user's team and the friend's snapshot; same `MatchSession` and same 4-page screen. Opponent is AI-controlled.
- No effect on the season: no table points, no cash, no condition or injury carry-over, no cards. Needs a `friendly` flag that skips post-match effects.
- Offline or missing snapshot: button disabled with a short message; game unchanged.
- Seed from the user's seed and a counter; the match is not stored.

Acceptance:

- Friendly runs without touching `SeasonState` (test: state before equals state after).
- A friend with an old snapshot version, or none, shows a clear message.
- Supabase test (`supabase/local/run-tests.sh`) covers read access for friends and denial for others.

Risks: snapshot size and publish frequency (publisher already throttles to once a minute); fairness (a friend can see a stale squad, accepted); exposing full attributes to friends (privacy: names are fictional, low risk).

## Build order and dependencies

1. Engine session (core), then 2. live UI (needs 1), then 3. friendly (needs 1 and 2; also a migration).
Each is one plan phase group; piece 1 can ship alone with tests and no UI change.

## Open questions

- Is changing on-pitch positions (not just subs) required in the first round? Default: subs and tactics first, positions if cheap.
- Should the AI opponent react more than at 60' and 75'? Default: no.
- Should the clock auto-pause while a draft has unconfirmed edits? Default: no (clock runs; the user can pause).
- Should there be a half-time break screen? Default: auto-pause at 45' only.

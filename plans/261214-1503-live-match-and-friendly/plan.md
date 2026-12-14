---
title: "Live match with four pages, confirmed in-match changes, and friendly vs a friend"
status: in-review
priority: high
size: L
human_effort: 14-21h
sources:
  - "spec: file:plans/reports/brainstorm-261214-1454-live-match-and-friendly-spec-report.md"
  - "design: file:docs/design/mockups/match/topeleven7-600x338.jpg"
  - "design: file:docs/design/mockups/friends/app/compare-squad.png"
  - "design: file:docs/design/mockups/core-loop/app/squad.png"
  - "design: file:docs/design/mockups/core-loop/app/squad-tactics.png"
authoritative: "spec: file:plans/reports/brainstorm-261214-1454-live-match-and-friendly-spec-report.md"
---

# Live match and friendly

> Superseded in part by `plans/261214-1632-live-match-natural-flow-and-sub-markers`: R11 (pause, speed, skip, auto-pause), the Decisions "Auto-pause rule" and "Clock keeps running during draft edits", and the substitution part of R13 (the draft becomes an arrangement; taken-off players show on the bench with arrows).

Today `simulate()` computes a whole match at once and the match screen replays it in about 20 s. Tactics and subs are fixed before kickoff (half-time only). This plan makes the match live: a resumable engine, a four-page match screen where the player can change lineup and tactics (only after pressing Confirm), a slower clock, and friendlies against a friend's published squad.

Depth: light plus `--tdd` (the engine refactor touches the frozen match interface and golden vectors). No research needed: everything is in the repo and in `supabase_flutter`'s existing snapshot column. Cross-plan scan: earlier plans are merged code (the friends plan is still marked in-progress for its design review); this plan only adds to `profile_snapshot.dart`, so no `blockedBy`.

## Requirements

Engine (core)
- R1. `simulate(input, seed)` keeps its signature and returns byte-identical results: `core/test/match/golden/vectors.json` and all season tests pass unchanged with no live changes.
- R2. `MatchSession(input, seed)` advances a match minute by minute: `advanceTo(minute)` returns the events of the minutes processed; `minute`, `endMinute` (90 plus stoppage, drawn once at start as today), `finished`, `homeGoals`, `awayGoals`, `events`, `result()` (only when finished; else `StateError`). `simulate` is `MatchSession` run to `endMinute`.
- R3. Determinism: same input, same seed and the same list of (minute, side, change) gives an identical result however the minutes are chunked into `advanceTo` calls. A change applied after minute m never alters events at minutes <= m.
- R4. `MatchChange` = optional new `Tactics` plus an ordered list of lineup ops: `Sub(out, in)` (out on the pitch, in on the bench) and `Swap(a, b)` (two pitch players trade `slotPos` through `PitchPlayer.moveTo`). `session.check(side, change)` is pure and returns either the resulting `SideView` preview or a `ChangeIssue`; `session.apply(side, change)` applies it at the current minute and throws `ArgumentError` on an invalid change. All or nothing: an invalid op applies nothing. Rules: out and in exist as described, at most `match.maxSubs` subs per side in total (live and scripted), a sent-off player cannot be swapped, no change after full time.
- R5. `SideView` (read-only, per side): formation name and the starting `Lineup`; `pitch` (player, `slotPos`, condition 0-100, yellows) in slot order; `bench`; `tactics`; `subsLeft`; `sentOff` ids. Used by the UI for the opponent page and the draft preview.
- R6. The scripted half-time change (`MatchInput.halftimeChanges`) keeps working for tests and old callers.

Round and friendly (core)
- R7. `startRound(state, seed, balance, userClubId, userChoice)` simulates all other fixtures exactly as `playRound` does (same per-match RNG fork `round<r>` / `m<index>`) and returns a `RoundInProgress` holding a `LiveMatch` for the user's fixture. `finishRound(rip)` (only when the live match is finished) returns the same `(SeasonState, List<PlayedMatch>)` as `playRound` would, with post-match effects applied through the shared `_apply`. With no live changes `finishRound` equals `playRound` for the same inputs (test).
- R8. `LiveMatch(session, userSide)` wraps a session; `advanceTo(minute)` also applies the AI side's reaction when the clock passes minute 60 and minute 75: `aiReact(tactics, ownGoals, oppGoals)`: trailing by one or more goals, mentality one step more attacking; leading by one or more, one step more defensive; level, unchanged; clamped to the `Mentality` range. Result is the same for any chunking of `advanceTo`.
- R9. `PlayedMatch` keeps its fields; for a live match `homeTactics`/`awayTactics` and the lineups are the ones at kickoff.
- R10. `startFriendly(userSheet, friendSheet, userSide, seed, balance)` returns a `LiveMatch` with no season. Players on both sheets are fielded at condition 100 and nothing is written back to any state.

App
- R11. Clock: one virtual minute takes 2500 ms at speed 1x, 1250 ms at 2x; "Skip to end" runs to full time at once. The clock is a virtual minute counter driven by a timer (injectable tick for tests), not by wall-clock reads. Pause and Resume are available. The clock auto-pauses (until Resume) at minute 45, on any goal, and on a red card for the user's side. It keeps running while the user edits a draft.
- R12. Page layout, four pages with dots, default page 2:
  1. Opponent: formation pitch plus player list (POS, NAME, ROLES, AGE, QUALITY) of the opponent's XI then bench, like `compare-squad.png`, from the live `SideView`.
  2. Live: score bar and clock always visible; two halves, home left and away right, each with kit, crest, name and its own event list (newest first); an event is shown only in the half of its team; the bottom row has the commentary line (latest notable event text) and the minute bar like the original design.
  3. Lineup: pitch plus bench like `squad.png`, bound to the live match; no formation change; sent-off slots are empty; used subs are locked.
  4. Tactics: like `squad-tactics.png`.
- R13. Confirm rule: nothing reaches the session until Confirm. Pages 3 and 4 edit one shared draft (ordered lineup ops plus tactics) copied from the live `SideView`; every drop is validated with `session.check` and a refused drop shakes and shows the reason (as the squad screen does). While the draft differs from live, Confirm and Cancel are enabled and the page dot of pages 3 and 4 is marked; otherwise both are disabled. Confirm sends one `apply` with all ops and tactics at the current minute; if `check` now fails (stale draft: injury, red card, sub limit) nothing is applied, a short message is shown and the draft is rebuilt from live. Cancel resets the draft. Leaving the match screen with a pending draft asks Confirm or Discard.
- R14. After Confirm the user's side shows substitution and tactic events; no event text for swaps beyond a "Positions changed" line.
- R15. Nothing is saved mid-match. The season state changes only in `finishRound`. Back navigation during a league match is disabled until full time; an app restart mid-match leaves the round unplayed. At full time "See result" calls `finishRound`, then opens the result screen.
- R16. League and friendly matches use the same match screen. A friendly has no result screen to the table: at full time "Back to friends".

Friendly (app and snapshot)
- R17. The published snapshot gets an additive `match` object (own `matchVersion`, start at 1): squad players (`Player.toJson`), the XI ids and formation name, bench ids and tactics. It stays under the existing 64 KB limit (test with a 25-player squad). Readers ignore it when missing or newer than they know.
- R18. "Invite to friendly" in the club comparison popup starts a friendly against that friend's `match` snapshot, the friend AI-controlled. Disabled with a short message when the friend has no usable `match` snapshot, or the user's own lineup has issues. No `SeasonState`, cash, condition, injury, card, morale or table effect (test: state equals state before).
- R19. The friend's side uses the friend's published lineup and tactics as its start and the same AI reaction as R8.

Docs
- R20. Update docs in the last phase: use case `uc-match-001`, `system-architecture.md`, `codebase-summary.md`, `prd.md`, `roadmap.md`, `srs.md`.

## Phases

| # | Phase | Status | Size | Depends on |
|---|---|---|---|---|
| 01 | [Resumable match session](phase-01-core-match-session.md) | in-review | L | none |
| 02 | [Live match, round split, AI reaction, friendly entry](phase-02-core-live-match-and-round-split.md) | in-review | M | 01 |
| 03 | [Live match controller and draft](phase-03-app-live-controller-and-draft.md) | in-review | M | 02 |
| 04 | [Four-page match screen](phase-04-app-match-screen-pages.md) | in-review | L | 03 |
| 05 | [Friendly vs a friend and docs](phase-05-friendly-and-docs.md) | in-review | M | 04 |

Phase 01 can ship alone: it changes no UI. Phases 03 and 04 can be reviewed together.

## Decisions

### Resumable session over re-simulation
- Chosen: one `MatchSession` carrying the RNG and all state, `simulate` built on it
- Alternatives: re-simulate from the change minute with the same seed; half-time pause only
- Why: owner chose it (2026-12-14); re-simulation rewrites events after a change
- Review later: no

### Friendly is async against the friend's snapshot
- Chosen: AI-controlled friend from a published full-squad snapshot, no server change
- Alternatives: real-time both players live (Supabase Realtime plus a server-authoritative engine)
- Why: owner chose it; the existing `profiles.snapshot` jsonb column and RLS already expose a friend's snapshot to accepted friends, so no migration is needed (the spec guessed one)
- Review later: no

### Lineup ops are an ordered list, not a diff
- Chosen: `MatchChange` holds ordered `Sub` and `Swap` ops; the draft is the list of ops applied to the live view
- Alternatives: diff the draft lineup against live
- Why: a diff cannot tell a swap from two subs reliably and has no natural all-or-nothing validation; ops reuse `check` on every drop
- Review later: no

### Position swaps are in the first round
- Chosen: `Swap` included; `PitchPlayer.moveTo` already exists in the engine
- Alternatives: subs and tactics only
- Why: tab 3 is "like squad.png", whose main action is dragging players between positions; cost is small
- Review later: yes

### No formation change mid-match
- Chosen: formation is fixed at kickoff; the live pitch uses the starting formation's slots
- Alternatives: change formation live
- Why: the engine's slots are tied to the kickoff formation; the request did not ask for it
- Review later: yes

### New live lineup tab built from shared widgets, tactics tab parameterised
- Chosen: `LiveLineupTab` composed from `FormationPitch`, `PlayerMarker`, `BenchCard`; `TacticsTab` takes a value and a callback so both screens use it
- Alternatives: parameterise the 270-line `LineupTab` (bound to `GameController`, `LineupDraft` and its animation state)
- Why: the squad tab's draft model (formation changes, 7-man matchday bench, repair) does not match the live model; sharing the visual widgets gives the same look at lower risk
- Review later: yes

### Auto-pause rule
- Chosen: pause until Resume at 45', on any goal, and on a red card for the user's side
- Alternatives: pause only at 45'; short auto-resume holds
- Why: the spec says "goal and red card for the user's team"; read as goals scored or conceded and own reds, so the player can react
- Review later: yes

### Clock keeps running during draft edits
- Chosen: the clock does not stop while a draft is edited; Pause is manual
- Alternatives: auto-pause while the draft is dirty
- Why: matches the original design; the owner can ask for the auto-pause later
- Review later: yes

### Friendly fields everyone fresh
- Chosen: both squads at condition 100 for the friendly
- Alternatives: use real condition
- Why: a friendly must not depend on, or change, the career state
- Review later: no

## Out of scope

Real-time two-player live play, a server engine, a 2D view, formation change in play, friendly results stored for the friend, notifications, rewards, saving a half-played league match, changing the number of virtual minutes or any `balance.json` constant.

## Risks

- The engine refactor touches frozen code; golden vectors and the 2000-match statistical test are the guard (R1, R3).
- Flutter timer tests: advance the clock with `tester.pump(Duration)`, dispose it with the screen (see stack notes).
- `Supabase` friend squads can be stale; accepted.

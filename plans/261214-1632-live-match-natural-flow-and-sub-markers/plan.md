---
title: "Live match without pause, and substitution markers with a draft that can be rearranged"
status: completed
priority: high
size: M
human_effort: 6-9h
sources:
  - "spec: file:plans/261214-1503-live-match-and-friendly/plan.md"
  - "design: file:docs/design/mockups/core-loop/app/match-lineup.png"
authoritative: "spec: file:plans/261214-1503-live-match-and-friendly/plan.md"
---

# Natural live match and substitution markers

Follow-up to `plans/261214-1503-live-match-and-friendly` (built, in review). The owner wants the match to run naturally: no pause, no speed change, no skip to the end. Lineup and tactics are changed while the clock runs. A substitution is shown with arrows and glow, the player taken off appears on the bench, and what can still be dragged depends on whether the change is confirmed.

This plan supersedes, in the earlier plan: R11 (pause, speed, skip, auto-pause) and the Decisions "Auto-pause rule" and "Clock keeps running during draft edits"; and the substitution part of R13 (a draft built from ordered `Sub`/`Swap` ops). Everything else there stays. Cross-plan: the earlier plan is built, so this one has no `blockedBy`; its `plan.md` gets a note pointing here.

Phase 04 (added later) reworks the Home screen: next match on top, the last result below it and a side column. It is independent of the match screen work.

Depth: light, tests first. No research needed (repo only).

## Requirements

Clock
- R1. The match has no pause, resume, speed switch, skip or run-to-end control, and no auto-pause (not at 45', not on goals, not on red cards) and no half-time break. The virtual clock starts when the match screen opens and plays one minute every 2500 ms until full time. It counts timer ticks (it stops while the app is not drawing frames) and is not derived from wall-clock reads.
- R2. Lineup and tactics are changed while the clock runs; Confirm applies the whole draft at the minute it is pressed (unchanged from the earlier plan).
- R3. The header of the match screen shows the minute, and on the Lineup and Tactics pages Cancel and Confirm; at full time it shows "See result" (league) or "Back to friends" (friendly). Nothing else. Back stays as before (blocked in a league match until full time, then applies the round; a friendly can be left).

Engine view
- R4. `SideView` gains `subbedOff` (players who left the pitch by a substitution or an injury removal, not sent off, in the order they left) and `subbedOn` (ids of players who came on by substitution and are still on the pitch). `MatchSession.check` previews carry the same fields. No RNG or event change; golden vectors stay identical.

Draft
- R5. The draft is a target arrangement, not a list of ops: it holds, per kickoff formation slot, the player the user wants there (null for a sent-off slot), the bench order, and the tactics. It starts equal to the live state.
- R6. One drag swaps two entries of the arrangement: pitch with pitch (two players trade slots), or bench with pitch (the bench player takes the slot, the player who was there takes the bench player's place in the bench row). The bench row in the draft is the live eligible bench plus the starters the draft took off. A drag that makes the arrangement invalid (see R8) is refused with the existing shake and a message, and the arrangement is unchanged.
- R7. Rearranging is free until Confirm: a player the draft took off can be dragged back onto the pitch, onto any player including his replacement. Dragging him onto his replacement restores both exactly (no markers left if nothing else changed). Dragging him onto another pitch player Y puts him in Y's slot and Y on the bench; his replacement stays on the pitch.
- R8. Confirm turns the arrangement into engine ops: let L be the live slot map and T the target. Incoming = players on the pitch in T not in L; outgoing = players in L not in T (equal counts; this count is the number of substitutions used). Pair each incoming player with the outgoing player whose live slot is his target slot when there is one, the rest in order; each pair is a `Sub(out, in)`. Then reach T with `Swap`s, one per mismatched slot, in slot order. The change is checked with `MatchSession.check`; refusals (no subs left, goalkeeper swap, sent off, unknown player) apply nothing. The "Subs left" pill shows `live.subsLeft` minus the number of incoming players.
- R9. The arrangement after Confirm equals T; the draft is rebuilt from the live state; the feed shows the substitution events (and the existing "Tactics changed" and "Positions changed" notes).

Markers on the Lineup page
- R10. Before Confirm: a player the draft takes off shows a red arrow pointing down on his bench card; a player the draft puts on shows a green arrow pointing up on his pitch marker; both, and every other player whose slot changed (position swap), glow (gold ring). A glowing pair is how a swap reads.
- R11. After Confirm the arrows stay: every player in `subbedOn` keeps the green up arrow on the pitch, every player in `subbedOff` stays on the bench row after the eligible bench with the red down arrow, dimmed (opacity 0.45), not draggable and not a drop target. Glow is only for unconfirmed changes. A sent-off player has an empty pitch slot and no bench card.
- R12. Arrows and glow use `tokens.dart` colours only (red `resultLoss`, green `resultWin`, glow `accentGold`); the tokens test must stay green.

Docs and tests
- R13. Remove the pause, speed and skip tests and screenshots steps; replace them with tests of R1-R11. Update use case UC-MATCH-002, SRS FR-MATCH-009 and FR-MATCH-010, and the earlier plan's notes. Test code that must finish a match fast uses a `@visibleForTesting` method on the controller, not a UI control.

Home screen
- R14. The Home screen is one vertical scroll. The first block is the Next match hero: it fills the whole visible area (the viewport height), on the stadium background, with both clubs' kits, crests, names, stars and strength, VS and the Play round button in the middle (as in the original game's home card). Below the fold is a row split 2:1: Last result card (2/3) and the side column (1/3). When the season is over the hero shows the season result with the Start next season button instead.
- R15. The Last result card shows the user's most recent finished league match of the current season: round number, both crests and names, the score, and a Win, Draw or Loss tag. Source: the last user entry of `state.results` (so it also shows after the app was restarted). With no finished match it shows "No matches played yet".
- R16. Tapping the Last result card opens the existing result screen (`/result`, full-time summary: stats, player of the match, other results) when `userMatch` is available. `userMatch` comes from `lastRound`, which is not saved: when it is null (after a restart, or a new season) the card is not tappable and shows no chevron hint.
- R17. The side column holds Form and Squad status (compact cards), unchanged in content and behaviour. The Play round / Start next season button lives in the hero, so it is visible without scrolling.
- R18. No overflow at 844x390 and at the 360 px tall menu test; colours from `tokens.dart` only. Colours from `tokens.dart` only.
- R19. Tests: widget tests for R14-R17 (order and 2:1 widths, card content, tap opens the result screen, no tap target after `lastRound` is cleared, empty state); screenshots of Home regenerated; docs (UC for the home screen if one exists, SRS line, mockup `home.png`) updated.

## Phases

| # | Phase | Status | Size | Depends on |
|---|---|---|---|---|
| 01 | [Engine view: subbed off and on](phase-01-core-subbed-view.md) | completed | S | none |
| 02 | [Clock without pause, arrangement draft](phase-02-app-clock-and-draft.md) | completed | M | 01 |
| 03 | [Lineup page markers and docs](phase-03-app-markers-and-docs.md) | completed | M | 02 |
| 04 | [Home screen: next match, last result, side column](phase-04-home-screen-layout.md) | completed | M | none |

## Decisions

### A taken-off player can come back only before Confirm
- Chosen: the draft is freely rearrangeable; after Confirm a player who left cannot return (dimmed, not draggable)
- Alternatives: allow re-entry after Confirm; forbid re-entry in the draft too
- Why: owner's description; matches football rules once the change is made
- Review later: no

### Draft as a target arrangement
- Chosen: the draft stores the wanted arrangement and derives ops at Confirm (R8)
- Alternatives: keep the ordered op list of the earlier plan
- Why: with a list, bringing a drafted-out player back counts as two substitutions and cannot express "undo by dropping him on his replacement"
- Review later: no

### Injured and auto-substituted players
- Chosen: players who left by injury (with or without an automatic replacement) join `subbedOff`, shown dimmed with the red arrow; the player who replaced one gets the green arrow
- Alternatives: show them without arrows
- Why: same rule for every player who is no longer in the match; the owner asked only about confirmed substitutions
- Review later: yes

### Clock only runs while the app draws
- Chosen: no catch-up when the app was in the background; minutes simply stop
- Alternatives: catch up from wall-clock time; end the match on return
- Why: keeps the clock a pure tick counter (testable, deterministic); a phone call must not play minutes unseen
- Review later: yes

### Half time is a minute like any other
- Chosen: the "Half time" event shows in the feed and commentary; the clock does not stop
- Alternatives: a short fixed break
- Why: the owner asked for no pause at all
- Review later: yes

### Home layout reading
- Chosen: a full-screen Next match hero (with Play round); below the fold Last result (2/3) and Form, Squad status (1/3)
- Alternatives: left column 2/3 holding Next match and Last result with the side column at full height (first reading, built and then replaced at the owner's request)
- Why: the owner asked for Next match as the most prominent element, filling the screen, with the 2:1 split below it, after the original game's home screen; Play round moved into the hero because the side column is no longer visible at first
- Review later: no

### Result detail is not persisted
- Chosen: the card always shows the score from `state.results`; detail opens only while `lastRound` holds the match
- Alternatives: persist `PlayedMatch` in the save (save version bump, much bigger file)
- Why: the owner asked for a summary on tap, not for saved match history
- Review later: yes

## Out of scope

Persisting full match detail, a match history list, changes to the result screen itself, other Home content (money, trophies), formation change in play, re-entry after Confirm, a pause for any reason, changing the 2.5 s per minute pace, changes to the engine's events or RNG, friendly or league rules, the squad (non-match) Lineup tab.

## Risks

- With no pause, the draft can go stale during edits (an injury, a red card): Confirm refuses it and rebuilds the draft (already specified in the earlier plan).
- Tests that used skip or pause need a deterministic way to finish a match: `@visibleForTesting` on the controller.

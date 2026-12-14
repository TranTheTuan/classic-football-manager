# UC-MATCH-002: Play a live match and change it with Confirm

**Module**: match
**Actor**: Player
**Priority**: High
**Last Updated**: 2026-12-14

## Precondition

- The lineup has no issues. For a friendly: a friend whose published snapshot has a `match` squad.

## Main Flow

1. Player taps Play round (or Invite to friendly on a friend). The league's other fixtures are decided at once; the player's match starts live and the season does not change yet.
2. The match screen opens on the Live page (pages: Opponent, Live, Lineup, Tactics). The match plays by itself, one minute every 2.5 s: there is no pause, speed change or skip to the end, and it never stops for goals or half time; events appear in the half of the team they belong to, with commentary and the minute at the bottom.
3. The clock keeps running while the player works on the Lineup and Tactics pages.
4. On the Lineup page the player drags players (swap two on the pitch, or bench onto pitch; a player taken off goes to the bench and can be dragged back in, even for his own replacement) and on the Tactics page changes tactics. These edits are a draft: the match does not change. In the draft the player going off has a red down arrow, the one coming on a green up arrow, and both glow.
5. Player presses Confirm. The whole draft is applied at the current minute and shows in the feed. The arrows stay; players taken off stay on the bench, dimmed and not draggable. Cancel drops the draft.
6. The AI side changes its mentality at minutes 60 and 75 according to the score.
7. At full time the player taps See result (league: the round is applied and the result screen opens) or Back to friends (friendly).

## Alternative Flows

### AF-1: Stale draft
- At step 5, a drafted player was injured or sent off, or substitutions ran out meanwhile: nothing is applied, a short reason is shown and the draft is rebuilt from the live state.

### AF-2: Refused drop
- At step 4, a drop that is not allowed (no subs left, sent-off player, goalkeeper swap) shakes the player and shows the reason; it is not added to the draft.

### AF-3: Friendly
- The friend's side is played by the AI from the friend's published lineup and tactics; both squads start fresh and nothing in the career changes.

## Exception Flows

### EF-1: Leaving
- Back is blocked in a league match until full time (the round is not played if the app closes). In a friendly with an unconfirmed draft, leaving asks to confirm or leave.

### EF-2: No playable friend squad
- The Invite button is disabled with a reason when the friend has no (or a newer-version, or broken) `match` snapshot.

## Postcondition

- Changes affect only minutes after the minute they were confirmed; same seed plus the same confirmed changes give the same result however the clock is chunked.

## Business Rules

- BR-003, BR-004, BR-006; at most 5 substitutions per side.

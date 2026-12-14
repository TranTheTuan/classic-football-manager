# Review: live match and friendly (uncommitted changes)

Scope: core match session, live match, round split, app controller, draft, match screen, friendly, snapshot. Read-only; no suites run (I ran only the old-simulate vector check below).

## Verified OK
- (b) RNG draw order in `match_session.dart` is identical to HEAD `simulate`: stoppage draw first, per-minute possession, chance, shooter, shot, goal, cards, injuries, ban draw before the red emit. I ran `core/test/match/golden/session_vectors.json` against a clean `git archive HEAD` copy of the old simulator: it passes, so those vectors were not generated from the new code. `golden/vectors.json` is untouched.
- (d) No `dart:io` in `core/lib`; integer math only; `aiReact` and `Tactics ==` are fine.
- `check` and `apply` agree on sub-in condition (`n.condition` vs `condMilli = condition * 1000`), yellows reset to 0, slot order, and chained ops (check works on the evolving preview).
- `LiveMatch.advanceTo` reaction chunking is correct for any split (guarded by `session.minute < r`).
- `startRound` uses the same `round<r>/m<i>` fork and seed expression as `playRound`; `finishRound` goes through `_apply`.
- Out of scope: nothing built. No `balance.json` change.

## Findings

### High
1. `app/lib/screens/match/match_screen.dart:56`: `canPop: c.finished || ...` lets system Back leave a finished LEAGUE match without calling `finishMatch`. Scenario: the match ends (or Skip), the user presses Back instead of "See result". The screen pops, `_rip` and `g.live` stay, `state` is not advanced, and Home shows "Play round" again. `startMatch` then replays the identical match (same seed), so the user has seen the outcome and can retry with different tactics. This breaks R15 (season changes only in `finishRound`, one match per round). Fix: `canPop: c.friendly && !dirty`, or call `g.finishMatch()` when a finished league match is popped.

### Medium
2. `match_screen.dart:56`: a FRIENDLY that is not finished and not dirty pops with `didPop == true`, and the handler returns early. `finishFriendly()` is never called, so `LiveMatchController` is not disposed. Its `Timer.periodic` keeps stepping a hidden match and notifying, and `g.live` stays non-null until the next start. Fix: in the handler, when `didPop && c.friendly`, call `g.finishFriendly()`. It is safe to do after the pop; a `postFrame` call is better.
3. Privacy: `match` publishes the full squad (attributes, age, wage, value, contract) in `profiles.snapshot`. The plan says RLS exposes it only to accepted friends. That is not true: `lookup_code` (`supabase/migrations/20261212160000_friends.sql:~145`, security definer) returns `snapshot` to any authenticated user who knows the code. Pending-request senders are also readable. Before this change that snapshot was a summary. Decide whether this exposure is acceptable, or strip the `match` key from `lookup_code` and from the pending-request path. Related: every friends list or lookup payload grows by about 10 KB per friend.
4. `match_snapshot.dart:parseMatchSnapshot`: friend data is untrusted but attributes, age and counts are not range-checked (`Attributes.fromJson` does not clamp). A crafted snapshot gives a god-mode squad, or oversized lists up to the 64 KB limit. A bad value that throws inside `Timer -> step()` is an uncaught timer exception and the match freezes. Clamp attributes to 0-100 and cap squad size when parsing.

### Low
5. `game_controller.dart` `startFriendly`: seed is `seed*1000+500+_friendlies++`, and the counter is in memory. After an app restart the first friendly repeats the same seed, so the same lineups give the same result. Consider mixing in the friend's snapshot `updatedAt` or a clock-injected value.
6. `startFriendly` sets `_rip = null` and disposes `live` even when a league `_rip` is in progress. This is unreachable today because Back is blocked, but there is no guard. Throw if `_rip != null`.
7. Spec tension, not a bug: R7 says `finishRound` equals `playRound` with no live changes, but R8's AI reaction makes it differ whenever the score is not level at minute 60 or 75. The test sidesteps this by calling `session.advanceTo` directly. The test comment says so, but the user-visible league result does differ from the old `playRound`. Confirm this is intended.
8. `LivePage` and `_Half` rebuild `surnames(c)` (2 maps of about 50 players) 3 times per tick. This is harmless.
9. Stale draft: `MatchDraft.preview` falls back to live while `dirty` stays true, and the UI shows no hint that the draft is stale until Confirm. This is acceptable per R13 (snackbar and rebuild on Confirm).

### Contract changes (c)
- `cfm_core` barrel adds `live_match`, `match_change`, `match_session`, `side_view`. All additive.
- `PitchPlayer(…, {slot = 0})` is an additive named parameter.
- `GameController`: `playRound()` is no longer used by Home; the new API is `startMatch`, `finishMatch`, `startFriendly`, `finishFriendly` and `live`. Check that no other caller of `playRound` was dropped, and that `playRound` is still kept if tests or tools use it.
- Snapshot adds `match`, with `matchVersion` 1 and `profileVersion` unchanged. Readers ignore a missing or newer `match` (parse returns null).
- `SquadComparison` constructor changed (`.club` factory); the only call site was updated.

### Housekeeping
- Untracked `docs/design/mockups/friends/Screenshot_..._Top Eleven VNG.jpg` is a third-party game screenshot. Do not commit it.

## Unresolved questions
- Is the `lookup_code` exposure of the full squad acceptable (finding 3)?
- Should a finished league match be leavable with Back at all (finding 1: block it or auto-finish)?
- Is the AI-reaction divergence from `playRound` (finding 7) intended for league matches?

Status: DONE_WITH_CONCERNS
Summary: The engine refactor is faithful (the old-simulate vectors pass and RNG order is unchanged). R1-R19 appear implemented with nothing out of scope built. Findings 1 and 2 (PopScope and finish/dispose flow) and finding 3 (snapshot exposure through `lookup_code`) should be fixed or decided before merge.

# Review: natural live match flow and sub markers

Scope: plan 261214-1632 (R1-R13), uncommitted diff, focus files read in full. `flutter analyze` (app): no issues. Tests not re-run (reported green).

## Verdict
One High defect (crash on a stale draft). Otherwise R1-R13 implemented and covered; no scope creep found in the focus files.

## High
1. `opsFor` throws `RangeError` when the live match moves on under a dirty draft by removing a player who is in the target.
   - `app/lib/game/match_draft_ops.dart:27` `outgoing[k]` with `outgoing` empty (and `:32` `pitch[other]` with `other == -1`).
   - Repro by reading: live `[null, B]` (A injured, no sub or no subs left), target `[B, A]` (draft swapped A and B). `incoming=[A]`, `outgoing=[]`, A is unpaired, so `outgoing[0]` throws.
   - Reached from `MatchDraft.ops` (called by `LiveMatchController.confirm` at `live_match_controller.dart:73`, before `draft.confirm`'s check) and from `MatchDraft.swap` (`match_draft.dart:133`). Result: an uncaught exception in the Confirm tap or on the next drag, not the "Confirm refuses and rebuilds" the plan's Risks promise. With no pause, injuries during edits are normal.
   - Also: a dirty draft that targets bench player X when a live auto-sub brings X on elsewhere gives mismatched in/out counts, so `opsFor` emits a bare `Swap` that passes `check` and applies an unintended position change.
   - Fix: in `opsFor` (or in `MatchDraft`) detect `incoming.length != outgoing.length` or a target id that is neither live-on-pitch nor on the live bench, and return a stale marker (e.g. throw a typed error, or have `ops` return null) so `confirm` and `swap` drop the draft and report `unknownIn`/`unknownOut`. Add a test: injure or remove a player with `apply`-free engine state (or use a draft built then `session` advanced until an injury), then `confirm()` must return an issue, not throw. The existing stale test (`match_draft_test.dart:143`) only covers the all-subs-used case, which `check` catches.

## Medium
2. `MatchDraft.swap` returns `ChangeIssue.sentOff` for an empty slot even when the player left by injury (no sub); message text will say "sent off". Minor wording; same empty-slot icon (block) in `live_lineup_tab.dart:70`.
3. `app/lib/screens/match/match_controls.dart` still holds `MinuteBar` (used by `live_page.dart`); file name now reads as "controls only". Fine, just noting.

## Checks
(a) R1 clock: `Timer.periodic` 2500 ms, tick counter, no pause/speed/skip, `playOut` is `@visibleForTesting`. R3 header: minute, Cancel/Confirm only when `page >= 2`, full-time button label per mode. R4: `SideView.subbedOff/subbedOn` in `view` and `check`; no RNG touch (`leftPitch`/`cameOn` are bookkeeping only; verify golden vectors stay byte-identical, reported green). R5-R9: arrangement draft + `opsFor` match the spec (Sub pairing by target slot, then Swaps), `subsLeft = live - incoming`. R10-R12: `SwapBadge`/`SwapGlow` use `T.resultWin/resultLoss/accentGold` only; frozen bench cards are dimmed 0.45, outside `Draggable`/`DragTarget`. R13: tests present for clock, draft, markers, back handling; SRS FR-MATCH-009/010 and UC-MATCH-002 updated. Not verified: the "note pointing here" in the earlier plan.
(b) Regression: league `_done` -> `finishMatch` + `/result`; friendly `_done` -> `finishFriendly` + pop; league back blocked until `finished`; timer cancelled in `_stop()` and `dispose()` (idempotent, draft disposed). `step()` after finish is a no-op.
(c) Contract: `SideView` constructor gained two positional required params. Only `match_session.dart` constructs it in the sources I read; any other constructor in tests or other packages would break (grep before merge). `cfm_core.dart` adds four exports.
(d) Patterns: reuses `BenchCard`, `Shake`, `changeIssueText`, `charcoalDecoration`. `live_lineup_tab.dart` shows the sent-off icon and drag code duplicated from the squad lineup tab in shape only; acceptable.
(e) Analyze clean (app). Core analyze not run.

## Unresolved questions
- Should a stale draft that targets a vanished player be dropped silently, or with the snackbar like the other refusals? (Suggest snackbar.)
- Is "sent off" wording acceptable for an injured empty slot?

Status: DONE_WITH_CONCERNS

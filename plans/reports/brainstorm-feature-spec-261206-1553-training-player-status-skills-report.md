# Feature spec: Training, player status and skills

Date: 2026-12-06 · Output: feature spec · Status: awaiting owner review
References: `docs/design/mockups/training/` (image019, eguati8andoc1 = player popup; image001 = training hub; image013 = choose players; image015 = choose exercises)

## Problem
The squad has condition, morale and injuries, but the player cannot act on them. Morale never changes, injuries only wait out, and there is no way to improve players. Training plus chip-based recovery gives a between-match loop: look after the squad, then make it better.

Scope change: the PRD lists training as out of scope. This spec brings it in, so the PRD and SRS must be updated.

## User stories
- As a manager I open a player and see his injury, morale and condition, and can spend chips to fix them.
- As a manager I see the player's 7 skills grouped as Defence / Attack / Physical.
- As a manager I pick players and up to 6 exercises, start training, and see which skills went up and how much condition it cost.
- As a manager I always see my chip counts in the top right.

## Requirements
R1. Skills: keep the 7 engine attributes (1-99). Display groups: Defence = tackling, positioning, goalkeeping; Attack = passing, shooting; Physical = pace, stamina. Each group shows its average.
R2. Chips: 3 types (injury, morale, condition), stored as counts in `SeasonState`, start at 10 each. A "+" on each chip pill adds 10 for free (unlimited, sandbox).
R3. Injury: an injured player can be healed fully for **5 injury chips** (`injuredUntilRound = 0`). Disabled when the player is healthy or there are fewer than 5 chips.
R4. Morale has 3 tiers derived from the stored 0-100 int: Bad < 50, Average 50-84, High >= 85. Tier values: Bad 40, Average 70, High 100.
R5. Morale chip: **1 chip** raises one tier (sets the next tier's value). Disabled at High.
R6. After each played round, every user player with a match rating < 60 (6.0) drops one tier (floor Bad).
R7. Condition chip: **1 chip** gives **+15** condition, capped at 100. Disabled at 100.
R8. Condition still drops in matches and recovers per round (existing rules), and drops by training cost (R11).
R9. Exercises: a fixed catalogue in `data/training.json`, 12 exercises, 4 per tab (Attack, Defence, Physical). Each has an id, a name, 2-3 skills from R1 and an intensity.
R10. A session holds 1-6 distinct exercises.
R11. Intensity costs condition per exercise: very hard 4, hard 3, medium 2, easy 1. A player's session cost is the sum.
R12. Gain: for each exercise, each trained player rolls once: with probability very hard 100%, hard 75%, medium 50%, easy 25% he gets +1 on one random skill of that exercise. Skills cap at 99 (the roll is spent even if capped).
R13. A player is skipped (no cost, no gain) if injured or his condition is below the session cost. Condition never goes below 0.
R14. Training is deterministic: seed derived from the state (`seed`, round, session counter), using the core RNG.
R15. No limit on sessions per round other than condition.

## Screens (Stadium Night style, existing components)
**Player detail popup** (dialog), opened by tapping a row in Squad > Players and in Choose players.
- Header: `KitShirt` with shirt number, name, club, age, quality (`StarRating` + overall), position badges. Close X.
- Tabs (`DarkTabs`): Overview, Skills. No other tabs. No weight/height/foot/nationality (no data).
- Overview: 3 panels Injury / Morale / Condition, each with status text, a "+" button showing the chip cost, and a one-line hint. Condition shows a `ConditionBar` and %.
- Skills: 3 columns (R1) with rows `skill  value`, footer average.

**Training hub** (new nav rail item "Training"): chip bar top right; buttons Choose players (shows "n selected"), Choose exercises (shows "n/6, -X% condition"), Start training (enabled with >= 1 player and >= 1 exercise). No Overview button. After start: a result dialog listing each player's gains (+1 Passing ...), condition change, and skipped players with reason.

**Choose players**: table Pos, Name, Condition (bar + %), Positions, Age, Morale (arrow), Quality (stars), checkbox. Right column: area filter (All, GK, DEF, MID, ATT), Starters/Bench switch, Select all (applies to the visible rows), Clear, Done. No team bonus and no playstyle columns.

**Choose exercises**: tabs Attack / Defence / Physical; cards show name, skills and intensity (icon, not photos). Tap a card to add it to the next free slot; tap a slot to remove. 6 slots. A side box shows the total condition cost per player and Done.

**Chip bar**: 3 `InfoPill`s (icon, count, "+") in the top right of the Training screens and the Squad header.

## Design
Core (`cfm_core`, pure Dart):
- `model/chips.dart`: `Chips {injury, morale, condition}` with JSON.
- `training/exercise.dart`: `Exercise`, `Intensity` (cost, chance per mille), catalogue loader.
- `training/training.dart`: `TrainingOutcome train(SeasonState s, List<String> playerIds, List<String> exerciseIds, List<Exercise> catalogue)` → new state + per-player report (gains, cost, skipped reason).
- `season/player_care.dart`: `healInjury`, `raiseMorale`, `restoreCondition`, `addChips` → new state or an error enum (not enough chips, not applicable).
- `MoraleTier` helpers on `Player`.
- `season_runner.playRound`: apply R6 to the user club after ratings.
- `SeasonState`: add `chips` and `trainingSessions`; schemaVersion 2; reading v1 fills the defaults.

App:
- `GameController`: training selection (players, exercises), `startTraining()`, chip actions, all of which notify and save like `playRound`.
- `screens/training/` (hub, choose players, choose exercises, result dialog), `screens/player/player_detail_dialog.dart`, `ui/chip_bar.dart`.
- Route `/training` and a nav rail entry. New icons from game-icons.net (CC BY 3.0, add to CREDITS.txt).

## Edge cases
- The selection includes a player who got injured since: he is skipped (R13), not removed.
- All selected players are skipped: the result dialog says nothing was trained, and no session counter or seed is used up.
- Healing a suspended player: the injury chip does not affect bans.
- Healing a player whose condition is 0: allowed. Morale at High or condition at 100: the + is disabled.
- Duplicate exercises are not allowed (R10). Leaving Choose exercises with no slots filled is allowed, and Start stays disabled.
- Loading an old save (v1): chips 10/10/10, sessions 0.

## Testing
- Core unit tests: cost sum, skip rules, cap 99, 0 floor, determinism (same seed, same result), chance boundaries, chip errors, the morale tier up and down per R4-R6, v1 → v2 JSON load.
- Core balance check: the existing 2000-match test still passes (training only touches the user club).
- App widget tests: popup tabs and the + buttons change values; the hub enables Start only when ready; choose players filters and Select all; choose exercises max 6 and remove; the flow test trains and sees a skill go up.
- Screenshots added to `tool/screenshots.dart` for owner review.

## Decisions
- Skills model: keep 7 attributes in 3 display groups (owner choice).
- Chip source: unlimited; counts are kept and spent, and "+" adds 10 for free (owner chose unlimited; the counter is kept so a real source can replace "+" later). Review later: yes.
- Gain rule: +1 on a random skill per exercise, chance by intensity (owner choice).
- Morale drop (R6) applies to the user club only, since AI clubs cannot spend chips and their morale would only fall. Review later: yes.
- Injury chip heals fully, matching "5 chips per use".
- Exercises are tapped into slots instead of dragged (simpler on the phone). Dragging can be added later.
- Look: own layout and names, icon cards instead of photo art, to keep distance from the reference app (legal note from 2026-12-03).

## Out of scope
Exercise unlocks or levels, rewards %, quick train, physio centre, academy, team bonus, playstyle, goal celebrations, offers, AI club training, chip purchase or any real-money path.

## Suggested phases
1. Core: chips, morale tiers, player care, training, schema v2, and tests.
2. Player detail popup and chip bar.
3. Training hub, choose players, choose exercises, result dialog.
4. Docs (PRD/SRS/usecases), screenshots, owner review.

## Unresolved questions
None blocking. Exercise names and skill sets are drafted during planning.

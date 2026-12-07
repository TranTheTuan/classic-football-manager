---
title: "Training, player status and skills"
status: in-review
priority: high
sources:
  - "spec: file:plans/reports/brainstorm-feature-spec-261206-1553-training-player-status-skills-report.md"
  - "design: file:docs/design/mockups/training/"
authoritative: "spec: file:plans/reports/brainstorm-feature-spec-261206-1553-training-player-status-skills-report.md"
---

# Training, player status and skills

The player can open any squad member, see his injury, morale, condition and 7 skills, spend chips to fix status, and run training sessions that cost condition and raise skills. Builds on `plans/261203-1544-flutter-app-core-loop` (in owner design review; no file conflict, only new screens and additive changes).

## Requirements
- R1. Skills are the 7 existing attributes (1-99). Display groups: Defence = tackling, positioning, goalkeeping; Attack = passing, shooting; Physical = pace, stamina. Each group shows its integer average.
- R2. Chips: 3 types `injury`, `morale`, `condition`, stored as counts in `SeasonState`. A new game starts with `care.startChips` = 10 of each. Each chip pill has a "+" that adds `care.refillChips` = 10 for free (unlimited, sandbox).
- R3. Injury chip: an injured player is healed fully (`injuredUntilRound = 0`) for `care.injuryChipCost` = 5 injury chips. Not allowed when the player is not injured or chips < 5. Bans are untouched.
- R4. Morale tiers from the stored 0-100 int: Bad if < `care.moraleBadBelow` = 50, High if >= `care.moraleHighFrom` = 85, else Average. Tier values: Bad `care.moraleBad` = 40, Average `care.moraleAverage` = 70, High `care.moraleHigh` = 100.
- R5. Morale chip: `care.moraleChipCost` = 1 morale chip raises one tier (morale set to the next tier's value). Not allowed at High or with no chips.
- R6. After a played round, every player of a club in `choices` (user-controlled) whose match rating < `care.moraleDropRatingBelow` = 60 (rating 6.0; ratings are x10 ints) drops one tier (value set to that tier's value; Bad stays Bad at 40). AI clubs are unaffected.
- R7. Condition chip: `care.conditionChipCost` = 1 condition chip gives +`care.conditionChipGain` = 15 condition, capped at 100. Not allowed at 100 or with no chips.
- R8. Existing match condition loss and per-round recovery are unchanged.
- R9. Exercise catalogue in `data/training.json` (contract below): 12 exercises, 4 per category `attack`, `defence`, `physical`; each has `id`, `name`, `category`, `skills` (1-3 attribute names from R1), `intensity`.
- R10. A session has 1 to `training.maxExercises` = 6 distinct exercises and at least 1 player of the user's club.
- R11. Intensities `easy`, `medium`, `hard`, `veryHard` cost `training.cost` = [1, 2, 3, 4] condition per exercise. A player's session cost = sum over the session.
- R12. Gain: per trained player, per exercise in session order: with chance `training.gainPerMille` = [250, 500, 750, 1000] (same intensity order) the player gets +1 on one skill picked at random from that exercise's skills; capped at `training.skillCap` = 99 (a capped pick is lost, no re-roll).
- R13. A selected player is skipped (no cost, no gain, reason reported) if injured at the current round or his condition < session cost. Condition never goes below 0.
- R14. Training is deterministic: `Rng(seed).fork('train-s<season>-r<round>-n<trainingSessions>')`, then `fork(playerId)` per player. `trainingSessions` increments only when at least one player trained.
- R15. No per-round session limit other than condition.
- R16. Player detail dialog: header (kit shirt with squad number, name, club, age, quality stars + overall, position badge, close X); tabs Overview and Skills only. Overview: three panels Injury / Morale / Condition, each with status, a "+" showing its chip cost (disabled per R3/R5/R7), and a one-line hint; Condition shows a `ConditionBar` and %. Skills: three columns per R1. Opened by tapping a row in Squad > Players and in Choose players.
- R17. Chip bar: three pills (icon, count, "+") at the top right of the Training hub, Choose players, Choose exercises and the Squad header.
- R18. Training hub (new nav rail item "Training", route `/training`): Choose players (shows "n selected"), Choose exercises (shows "n/6" and "-X% condition"), Start training (enabled when >= 1 player and >= 1 exercise). After start, a result dialog lists per player the skills gained (+1 Passing ...) and condition before → after, and skipped players with the reason. Selections are kept after a session so it can be repeated.
- R19. Choose players (`/training/players`): rows Pos, Name, Condition (bar + %), Age, Morale (tier arrow), Quality (stars), checkbox. Controls: area filter All / GK / DEF / MID / ATT (by `primary`), Starters / Bench switch (Starters = current XI, Bench = everyone else), Select all (visible rows), Clear, Done (back to hub).
- R20. Choose exercises (`/training/exercises`): tabs Attack / Defence / Physical; cards show name, skills, intensity. Tap a card to add it to the next free slot (no duplicates); tap a filled slot to remove it. 6 slots. A side box shows the total condition cost per player and Done.
- R21. PRD, SRS and use cases list training, chips and player care as in scope.

## Contracts
`data/training.json`:
```json
{ "schemaVersion": 1, "exercises": [
  { "id": "pass-move", "name": "Pass and move", "category": "attack", "skills": ["passing", "pace"], "intensity": "medium" }
] }
```
Catalogue (all 12):

| id | name | category | skills | intensity |
|---|---|---|---|---|
| pass-move | Pass and move | attack | passing, pace | medium |
| finishing | Finishing drill | attack | shooting, positioning | hard |
| counter | Counter attack | attack | pace, passing, shooting | veryHard |
| crossing | Crossing and runs | attack | passing, stamina | easy |
| tackling | Tackling circuit | defence | tackling, stamina | medium |
| shape | Shape and cover | defence | positioning, tackling | hard |
| shot-stop | Shot stopping | defence | goalkeeping, positioning | hard |
| pressing | Pressing game | defence | tackling, pace, stamina | veryHard |
| sprints | Sprint ladder | physical | pace, stamina | veryHard |
| long-run | Long run | physical | stamina | easy |
| reactions | Reaction keeping | physical | goalkeeping, pace | medium |
| small-sided | Small-sided game | physical | passing, positioning, stamina | medium |

`balance.json` additions (Balance schemaVersion stays 1, additive): `care.{startChips, refillChips, injuryChipCost, moraleChipCost, conditionChipCost, conditionChipGain, moraleBadBelow, moraleHighFrom, moraleBad, moraleAverage, moraleHigh, moraleDropRatingBelow}` and `training.{maxExercises, cost, gainPerMille, skillCap}` with the values in R2-R12. `Balance.fromJson` validates them.

Core API (exported from `cfm_core.dart`):
- `enum CareAction { injury, morale, condition }`; `class Chips` (counts per action, `of`, `add`, `spend`, JSON, `==`).
- `enum MoraleTier { bad, average, high }`; `MoraleTier moraleTier(int morale, Balance b)`, `int moraleValue(MoraleTier t, Balance b)`.
- `bool canApplyCare(SeasonState s, Player p, CareAction a, Balance b)`; `SeasonState applyCare(SeasonState s, String playerId, CareAction a, Balance b)` (throws `StateError` when not allowed); `SeasonState refillChips(SeasonState s, CareAction a, Balance b)`.
- `enum Intensity { easy, medium, hard, veryHard }`; `class Exercise`; `class TrainingCatalogue` (`fromJson`, `byId`, `inCategory`).
- `int sessionCost(List<Exercise> ex, Balance b)`.
- `(SeasonState, TrainingReport) train(SeasonState s, String clubId, List<String> playerIds, List<String> exerciseIds, TrainingCatalogue cat, int seed, Balance b)`; throws `ArgumentError` on unknown or foreign ids, duplicates, 0 or > max exercises, no players. `TrainingReport` holds per player: `gains` (attribute name → +n), `conditionBefore`, `conditionAfter`, `skipped` (`null`, `injured`, `tooTired`).
- `SeasonState`: new fields `chips` (default all 0) and `trainingSessions` (default 0), named optional constructor params; `SeasonState.start(..., {Chips chips})`; `nextSeason` carries `chips`, resets `trainingSessions`; `schemaVersion = 2`, `fromJson` accepts 1 (chips 0, sessions 0) and 2.

## Phases
| Phase | Title | Status | Depends on |
|---|---|---|---|
| [01](phase-01-core-care-and-training-rules.md) | Core care and training rules | completed | - |
| [02](phase-02-app-player-detail-and-chip-bar.md) | App player detail dialog and chip bar | completed | 01 |
| [03](phase-03-app-training-screens.md) | App training screens | completed | 01, 02 |
| [04](phase-04-docs-and-owner-review.md) | Docs and owner review | in-review | 03 |

## Acceptance
- `cd core && dart analyze && dart test` clean, including the existing balance and golden tests unchanged.
- `cd app && flutter analyze && flutter test` clean.
- Manual: open a player, use each chip, train a group, see skills go up and condition go down, play a round and see a low-rated player's morale drop.

## Decisions
### Skills model
- Chosen: keep the 7 attributes in 3 display groups
- Alternatives: 15 skills like the mockup; 15 display-only mapped to 7
- Why: owner choice; no engine rebalance and training changes real match strength
- Review later: no

### Chip source
- Chosen: unlimited; counts are kept and spent, "+" adds 10 free
- Alternatives: reward per round; per-season allowance
- Why: owner chose unlimited; keeping counts lets a real source replace "+" later
- Review later: yes

### Gain rule
- Chosen: +1 on one random exercise skill per exercise, chance by intensity
- Alternatives: +1..3 on every skill; percent progress per skill
- Why: owner choice; slow steady growth, no extra state
- Review later: no

### Morale drop scope
- Chosen: only clubs in `choices` (the user)
- Alternatives: all clubs
- Why: AI clubs cannot spend chips, so their morale would only fall
- Review later: yes

### Exercise catalogue location
- Chosen: new `data/training.json`; numbers stay in `balance.json`
- Alternatives: everything in `balance.json`
- Why: `Balance` only reads non-negative ints and int lists; the catalogue has strings
- Review later: no

### Chips when loading a v1 state
- Chosen: 0 of each (the free "+" covers it); new games use `care.startChips`
- Alternatives: 10 hard-coded
- Why: `SeasonState.fromJson` has no Balance and balance numbers must not be hard-coded
- Review later: no

### Exercise selection input
- Chosen: tap to add or remove
- Alternatives: drag and drop like the reference
- Why: simpler and reliable on phones
- Review later: yes

### Visual identity
- Chosen: own layout and names, icon cards instead of photo art, Stadium Night components
- Alternatives: copy the reference screens
- Why: keep distance from the reference app (legal note 2026-12-03)
- Review later: no

## Out of scope
Exercise unlocks or levels, rewards, quick train, physio centre, academy, team bonus, playstyle, celebrations, stats/offers tabs, weight/height/foot/nationality, AI club training, chip purchase, save/load persistence in the app.

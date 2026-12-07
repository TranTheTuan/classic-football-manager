# UC-TRAIN-001: Run a training session

**Module**: training
**Actor**: Player
**Priority**: High
**Last Updated**: 2026-12-06

## Precondition

- The season is loaded; the actor is on the Training screen.

## Main Flow

1. Actor taps Choose players, filters by area (All, GK, DEF, MID, ATT) and Starters/Bench, ticks players (or Select all) and taps Done.
2. Actor taps Choose exercises, picks up to 6 exercises from Attack, Defence and Physical, and taps Done. System shows the condition cost per player.
3. Actor taps Start training.
4. For each chosen player, system takes the cost from condition and, per exercise, with a chance by intensity, adds +1 to one of its skills (max 99).
5. System shows the result: skills gained and condition before and after per player, and skipped players with the reason.

## Alternative Flows

### AF-1: Repeat
- The selection stays; the actor can start again while condition allows.

## Exception Flows

### EF-1: Not ready
- At step 3, Start is disabled until at least one player and one exercise are chosen.

### EF-2: Injured or too tired
- At step 4, an injured player or one whose condition is below the cost is skipped and unchanged.

## Postcondition

- Only the trained players changed; the session counter increased if anyone trained.

## Business Rules

- BR-009

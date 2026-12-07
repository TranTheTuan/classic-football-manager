# UC-SEASON-001: Play a round

**Module**: season
**Actor**: Player (play next round) / CLI
**Priority**: Critical
**Last Updated**: 2026-12-03

## Precondition

- A season is in progress (`isOver` is false).

## Main Flow

1. System takes the next round's fixtures.
2. For each match, system builds AI lineups and tactics and simulates it.
3. System applies post-match effects: condition recovery, injuries, red-card bans, ban countdown, yellow accumulation, and for the user's club a morale drop for players rated below 6.0.
4. System returns the new state (round + 1, results appended) and the played matches.

## Alternative Flows

### AF-1: Season finished
- After round 30, actor reads the table and starts the next season (fresh fixtures and fitness).

## Exception Flows

### EF-1: Season over
- At step 1, if no rounds remain: system throws `StateError`.

### EF-2: Invalid AI lineup
- At step 2, if an AI lineup fails validation: system throws `StateError` (should not occur).

## Postcondition

- Squad sizes unchanged; suspended and injured players did not play; points total = 3 x decisive + 2 x draws.

## Business Rules

- BR-001, BR-004, BR-005, BR-010

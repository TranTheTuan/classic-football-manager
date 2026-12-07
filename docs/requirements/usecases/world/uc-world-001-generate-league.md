# UC-WORLD-001: Generate a league

**Module**: world
**Actor**: Player (via new game) / CLI
**Priority**: Critical
**Last Updated**: 2026-12-03

## Precondition

- Valid `balance.json` and `names.json` are loaded by the caller.

## Main Flow

1. Actor supplies a seed.
2. System generates 16 clubs with 25 players each, assigns club strengths, names, ages, attributes, wage and value.
3. System returns the world.

## Alternative Flows

### AF-1: Repeat seed
- At step 1, if the seed was used before with the same data: the system returns an identical world.

## Exception Flows

### EF-1: Invalid balance
- At loading, if a constant is missing or negative: `Balance.fromJson` throws a clear message and no world is generated.

## Postcondition

- Unique club names and player ids; no denylisted names; squad composition 3/8/8/6.

## Business Rules

- BR-006, BR-007

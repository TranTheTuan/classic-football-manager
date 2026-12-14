# UC-MATCH-001: Simulate a match

**Module**: match
**Actor**: System (season runner) / CLI / Player (live match)
**Priority**: Critical
**Last Updated**: 2026-12-14

## Precondition

- Two valid team sheets and a seed.

## Main Flow

1. System runs minute by minute: ratings, possession, chance, shot, save or goal, cards, injuries, fatigue.
2. System applies half-time tactic changes and substitutions at minute 45 when supplied.
   A live match (`MatchSession`) can also be advanced minute by minute and changed in between (see UC-MATCH-002).
3. System ends after 90 minutes plus 1-5 stoppage minutes.
4. System returns score, ordered events, stats, ratings and final conditions.

## Alternative Flows

### AF-1: Injury
- At step 1, an injured player is replaced from the bench while substitutions remain; otherwise the side plays a man short.

### AF-2: Red card
- At step 1, the player is removed with no replacement; a goalkeeper sent off is replaced in goal by the best outfield keeper option.

## Exception Flows

### EF-1: Invalid input
- Lineup with wrong count, duplicate, unknown id or no goalkeeper, or an invalid half-time substitution: system throws `ArgumentError`.

## Postcondition

- Events are minute-ordered, no player acts after removal, at most 5 substitutions per side; same seed gives the same result.

## Business Rules

- BR-003, BR-004, BR-006

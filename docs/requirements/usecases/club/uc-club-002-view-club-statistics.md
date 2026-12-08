# UC-CLUB-002: View club statistics

**Module**: club
**Actor**: Player
**Priority**: Medium
**Last Updated**: 2026-12-08

## Precondition

- The user opens Club from the menu.

## Main Flow

1. Actor opens Season.
2. System shows won, drawn and lost counters and the rows: goals scored, goals conceded, average attendance (`-`), longest winning run, longest unbeaten run, biggest win, most appearances, top scorer, top assists (`-`), most goals in a match.
3. Actor opens History.
4. System shows league titles and four cup slots (`-`), then the same rows over every finished season plus the current one.

## Alternative Flows

### AF-1: No matches yet
- Counters show 0 and player rows and biggest win show `-`.

## Postcondition

- Nothing changes.

## Business Rules

- BR-018

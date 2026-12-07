# UC-SEASON-002: View the league table

**Module**: season
**Actor**: Player / CLI
**Priority**: High
**Last Updated**: 2026-12-03

## Precondition

- At least zero rounds played.

## Main Flow

1. Actor requests the table.
2. System folds all results into rows (played, won, drawn, lost, GF, GA, GD, points).
3. System sorts by points, goal difference, goals for, club id.

## Postcondition

- Every club appears once; ties are resolved deterministically.

## Business Rules

- FR-SEASON-002

# UC-SQUAD-001: Set lineup and tactics

**Module**: squad
**Actor**: Player / AI
**Priority**: Critical
**Last Updated**: 2026-12-03

## Precondition

- A club squad exists; the round number is known.

## Main Flow

1. Actor picks a formation preset.
2. System auto-picks the best available XI and 7-man bench (`autoLineup`).
3. Actor adjusts tactics (mentality, pressing, line, tempo, width).
4. System validates the lineup and returns no issues.

## Alternative Flows

### AF-1: Manual change (UI, planned)
- At step 2, actor reassigns players; system revalidates.

## Exception Flows

### EF-1: Invalid lineup
- At step 4, if validation finds issues (wrong count, duplicate, unknown id, injured, suspended, no goalkeeper, bench too large): system returns the issue list with player ids; the lineup is not used.

## Postcondition

- A valid lineup and tactics ready for a match.

## Business Rules

- BR-001, BR-002, BR-003

# UC-CLUB-001: Edit club details and kits

**Module**: club
**Actor**: Player
**Priority**: High
**Last Updated**: 2026-12-08

## Precondition

- The user opens Club from the menu (tap the logo tile in the header).

## Main Flow

1. System shows Overview: home shirt with home GK shirt, crest, away shirt with away GK shirt, and the club details.
2. Actor taps the pencil.
3. System shows Club name, Country, Fan club and City in place of the details, with Cancel and Confirm.
4. Actor changes values and taps Confirm.
5. System saves them; the new name shows on Home, Table and in matches.
6. Actor opens Store and taps a shirt.
7. System asks "Use as home" or "Use as away"; actor picks one; the check moves and the shirt is used at once; if the shirt was the other slot's, the two shirts swap slots.

## Alternative Flows

### AF-1: Crest
- At step 6 the actor taps a crest: System shows it with "Use this crest" and Cancel; on confirm it applies.

### AF-2: GK shirt
- At step 6 the actor taps a GK shirt: System asks "Use as home GK" or "Use as away GK"; the same swap rule applies.

### AF-3: Cancel
- At step 4 the actor taps Cancel: nothing changes.

## Exception Flows

### EF-1: Invalid name
- The name is shorter than 3 or longer than 24 characters, or another club has it: Confirm is disabled and the reason shows under the field.

## Postcondition

- The changes are saved and survive closing the app.

## Business Rules

- BR-016, BR-017

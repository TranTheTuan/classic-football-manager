# UC-SQUAD-002: Look after a player with chips

**Module**: squad (care)
**Actor**: Player
**Priority**: High
**Last Updated**: 2026-12-06

## Precondition

- The user opens a player card from Squad > Players or Training > Choose players.

## Main Flow

1. System shows the Overview: injury status, morale tier, condition %, each with a "+" showing its chip cost.
2. Actor taps a "+".
3. System spends the chips and updates the player: injury healed fully (5 chips), morale up one tier (1 chip) or condition +15 % up to 100 (1 chip).
4. System shows the new values and chip counts at once.

## Alternative Flows

### AF-1: Skills
- Actor opens Skills: system shows Defence (tackling, positioning, goalkeeping), Attack (passing, shooting) and Physical (pace, stamina) with group averages.

### AF-2: Out of chips
- Actor taps "+" on a chip pill: system adds 10 chips of that type (sandbox).

## Exception Flows

### EF-1: Nothing to fix or not enough chips
- At step 2, the "+" is disabled: the player is fit, morale is High, condition is 100, or chips are short.

## Postcondition

- Only that player and that chip count changed.

## Business Rules

- BR-008

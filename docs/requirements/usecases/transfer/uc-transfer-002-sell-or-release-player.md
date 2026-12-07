# UC-TRANSFER-002: Sell or release a player

**Module**: squad
**Actor**: Player
**Priority**: High
**Last Updated**: 2026-12-07

## Precondition

- The user opens one of his players' cards (Squad > Players or Training > Choose players).

## Main Flow

1. Actor opens the Offers tab.
2. System shows Sell (another club pays his value at once) and Release (no money).
3. Actor taps Sell and confirms.
4. System closes the card, removes the player, adds his value to cash and refills his lineup slot from the bench.

## Alternative Flows

### AF-1: Release
- At step 3 the actor taps Release and confirms: the player leaves and cash is unchanged.

### AF-2: Cancel
- The actor cancels the confirm: nothing changes.

## Exception Flows

### EF-1: Squad too small
- Both buttons are disabled with a reason when the squad would drop below 16 players or lose its only goalkeeper.

## Postcondition

- The squad has one player fewer; a pending signing may now be signed.

## Business Rules

- BR-014

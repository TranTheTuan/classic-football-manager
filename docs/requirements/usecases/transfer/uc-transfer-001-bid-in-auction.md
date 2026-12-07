# UC-TRANSFER-001: Bid in a player auction

**Module**: auction
**Actor**: Player
**Priority**: High
**Last Updated**: 2026-12-07

## Precondition

- The user opens Transfers from the menu (tap the logo tile in the header). Ended lots are settled and, when all lots of the list have ended, a new list of 10 players starts with a 3:00 deadline.

## Main Flow

1. System shows the list (name, position, age, quality, current price) and the deadline countdown.
2. Actor taps a player.
3. System shows the lot: bidders, the latest 3 bids, the lot countdown, "Next offer" and "Available" money.
4. Actor taps Bid.
5. System records the bid at the next price; the user now leads. AI managers may outbid him later; he may bid again each time he is outbid.
6. When the lot ends with the user leading, system takes the price from cash, shows "You won the auction!" and lists the player as waiting to sign.
7. Actor taps Sign on the waiting row; system adds the player to the squad bench.

## Alternative Flows

### AF-1: Late bid
- At step 5, a bid in the last 10 seconds of the lot moves its end to 10 seconds after that bid.

### AF-2: Lost
- The lot ends with an AI leading: the lot shows SOLD, the winning offer and the winner, and "Keep bidding on other top players".

### AF-3: App closed
- The user leaves before the deadline: on return the lots are replayed to their end and settled the same way.

## Exception Flows

### EF-1: Cannot bid
- The Bid button is disabled with "You lead" when he already leads, or "Not enough money" when the next price plus the prices of other lots he leads exceeds cash.

### EF-2: Squad full
- At step 7 with 26 players, Sign is disabled with "Squad full: sell or release a player" (see UC-TRANSFER-002). Matches use the current squad meanwhile.

## Postcondition

- Cash is reduced only for won lots; a won player is in the squad or waiting to sign.

## Business Rules

- BR-011, BR-012, BR-013

---
type: feature-spec
date: 2026-12-07
topic: Player auction, club money, sell and release
sources: docs/design/mockups/auction/{image013.jpg,image005.png,image001.png,image009.png,image007.png}, docs/design/mockups/training/image019.png
---

# Feature spec: Player auction

## Problem
The squad never changes except by aging. The owner wants a transfer market in the shape of the reference game's auction: a generated list, timed bidding against other managers, a win/lose screen, and a way to trim the squad (sell or release). The game has no club money yet, so money comes with it.

## Scout findings
- No club balance anywhere; `Player.value` and `wage` exist (`world_generator.dart`, value = (overall-30)^3 x valueK x ageFactor; overall 60 ≈ 1.08M, 70 ≈ 2.56M).
- PRD lists "auctions" as out of scope v1; must move into scope.
- Clubs start with 25 players (3/8/8/6); squad cap 26 leaves one free slot.
- Offline, deterministic core with no clock: other bidders are AI; time is passed in.
- Reusable: `NavRail`, `PlayerDetailDialog` (Overview/Skills tabs), `ChipBar`, `SeasonState` schema v2 with `copyWith`.

## User stories
- As a manager I open Transfers and see a list of auction players with a shared countdown.
- I open one player, see bidders and the next price, and bid; AI managers bid against me.
- If I win, I pay and the player waits for signing; if my squad has room I sign him.
- If my squad is full I sell (get money) or release (no money) a player from his Offers tab, then sign.
- I earn money each round from results.

## Requirements
Money
- R1. Club balance (integer currency units) for the user club, saved. Start `finance.startCash` = 5,000,000.
- R2. After each round the user club gets `finance.winPrize` 300,000 / `drawPrize` 150,000 / `lossPrize` 50,000.
- R3. Balance shown top right in the chip bar area (money tile, `1.25M` / `850K` format), on Transfers and Squad screens.

Auction list
- R4. Nav rail item "Transfers" (between Training and Table) opens the Auction list (mockup image005 minus Playstyle and Special ability columns): Name, Pos, Age, Quality (stars), Price (current price), plus a "Deadline" countdown panel mm:ss.
- R5. A list has `auction.listSize` = 10 generated players (new players, not taken from clubs), quality spread around the league range, deterministic from a seed.
- R6. List deadline = created + `auction.listSeconds` 180 s, wall clock, saved. When every auction in the list has ended, results apply and a new list is generated with a new seed. If the app was closed past the deadline, this happens on next open.

Single auction (mockup image001, tabs Overview/Skills/Offers reuse the player dialog)
- R7. Start price = value x `auction.startPerMille` 500 / 1000; each bid = current price + max(1, current x `auction.stepPerMille` 50 / 1000), rounded to 1K. Shows bidder count, the latest 3 bids (name, amount), the countdown, "Next offer X", "Available <balance>", and the Bid button.
- R8. Bidders: the user plus AI managers (names from the league's AI clubs). Each player draws 2-5 AI bidders, each with a private max = value x random(80..140)%. An AI bids when it is not leading, the next price is within its max, at seeded random moments. Any bidder may bid many times.
- R9. Anti-sniping: an auction ends at the list deadline unless a bid is placed in its last `auction.extendSeconds` 10 s; then its end moves to bid time + 10 s. Repeats. Each auction extends on its own.
- R10. User may bid only if next price + sum of prices of other auctions the user currently leads ≤ balance (incl. when he bid earlier). Button disabled with reason "Not enough money".
- R11. When the auction ends the highest bidder wins. User loses → Sold screen (image009 layout: winner name and winning offer, "Keep bidding on other top players", Bid disabled). User wins → success popup (image007, no Share button) and the price is deducted at once.

Squad size, sign, sell, release
- R12. Max squad `squad.maxPlayers` 26. A won player becomes a pending signing (saved). "Sign" adds him to the squad only if squad size < 26; otherwise disabled with "Squad full: sell or release a player". Matches use the current squad; pending players never play.
- R13. Pending signings never expire; shown at the top of the Transfers screen with a Sign button.
- R14. Player dialog gets an "Offers" tab for own players: Sell (balance += player.value, player removed) and Release (no money, player removed), each with a confirm.
- R15. Sell/Release is blocked if the squad would drop below `squad.minPlayers` 16 or leave no goalkeeper. A removed starter leaves the lineup; the existing auto-fill or lineup-issue flow handles the hole.

## Design
Core (pure Dart, deterministic, time passed in as `int nowMs`)
- `core/lib/src/transfer/auction.dart`: `AuctionList {seed, createdMs, deadlineMs, lots, userBids}`; `Lot {player, startPrice, aiBidders}`. State at any time is a pure replay: `lotState(list, lotIndex, nowMs)` merges AI scheduled decisions with user bids in time order and returns `{price, leader, bids, endMs, ended}`. Saves store only seed, times and user bids, so AI behaviour is reproducible.
- `placeBid(list, lot, nowMs, balance)` validates R10 and returns a new list. `settle(state, nowMs)` resolves ended lists: deducts cash, appends pending signings, regenerates the list (R6).
- `core/lib/src/transfer/squad_market.dart`: `signPending`, `sellPlayer`, `releasePlayer` with R12/R15 checks.
- `SeasonState` schema v3: `cash`, `auction` (nullable), `pendingSignings`; v1/v2 load with startCash, no auction, none pending. `playRound` adds R2 prize.
- `data/balance.json`: `finance`, `auction`, `squad` blocks with the values above.

App
- `GameController`: `cash`, `auction`, `bid(lot)`, `sign(id)`, `sell(id)`, `release(id)`, a 1 s `Timer` only while Transfers or the auction dialog is open that calls `settle(now)`; `DateTime.now()` lives only in the app.
- Screens: `screens/transfers/auction_list_screen.dart`, `auction_lot_dialog.dart`, `auction_result_dialog.dart`; Offers tab added to `player_detail_dialog.dart`; money tile in `ChipBar`; Transfers in `NavRail`; gavel icon from game-icons.net (CC BY, credit).

## Edge cases
- Clock moved backwards: treat `now < createdMs` as `createdMs`; never un-settle.
- User leads several lots and balance changed (sale, prize): R10 rechecks on each bid only; a won lot always fits because of R10.
- Player released while pending signings exist: fine; sign becomes enabled.
- Ties cannot happen (each bid strictly increases price).
- Next price above every AI max: AI stops; user can still win with one bid.

## Testing
- Core: replay determinism (same seed + bids → same result), extension at 9 s vs 11 s before end, R10 committed-sum rule, settle deducts and creates pending, cap 26 sign block, sell/release money and min-16/GK rules, prize per result, schema v1/v2 load.
- App widget: nav to Transfers, countdown text, bid disabled without money, win popup, sold view, sign disabled when full, Offers sell/release. Fake clock injected into controller.
- Screenshots to `docs/design/mockups/auction/app/`.

## Out of scope
Tokens as bid currency, Search/Negotiate/Assistant tabs, wages and wage budget, AI clubs buying from each other, selling to real buyers (sale is instant at value), Share button, nationality flags.

## Decisions
- Money: start cash + per-round prize, no wages (owner chose).
- Clock: wall clock with saved deadline (owner chose).
- Affordability: sum of led lots (owner chose).
- Over 26: pending signing, sign only when room, matches use old squad (owner chose).
- AI-won players leave the game (not added to AI clubs): keeps AI squads at 25. Review later: yes.
- Sale price = player.value; min squad 16 with a GK; list size 10; step 5%; start 50% of value. All in balance.json. Review later: yes.
- Timer ticks only while the Transfers screens are open; settling also runs on app start and on entering Transfers.

## Unresolved questions
None.

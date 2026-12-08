---
title: "Player auction, club money, sell and release"
status: completed
priority: high
blockedBy: [261206-1553-training-player-status-skills]
sources:
  - "spec: file:plans/reports/brainstorm-feature-spec-261207-0923-player-auction-report.md"
  - "design: file:docs/design/mockups/auction/"
authoritative: "spec: file:plans/reports/brainstorm-feature-spec-261207-0923-player-auction-report.md"
---

# Player auction, club money, sell and release

The user club gets a cash balance, earns prize money per round, bids in timed auctions against AI managers for generated players, signs won players when the squad has room, and sells or releases players. Builds on the training plan (in owner review): it edits the same files (`season_state.dart`, `game_controller.dart`, `chip_bar.dart`, `player_detail_dialog.dart`, `nav_rail.dart`), so start after that plan is committed.

Risk verdict: GO. In-game money only, no real payments; save schema bump is additive with defaults for old saves.

## Requirements
Money
- R1. The user's club has `cash` (int currency units) in `SeasonState`. New game: `finance.startCash` = 5000000. Old saves (schema 1, 2) load with `startCash`.
- R2. After each played round the user club gets `finance.winPrize` = 300000, `finance.drawPrize` = 150000 or `finance.lossPrize` = 50000 by its result. AI clubs have no cash.
- R3. Money format: >= 1,000,000 → `1.25M` (2 decimals, trailing zeros dropped: `5M`, `2.5M`); >= 1000 → `850K` (integer K, floor); else the number. A money tile (icon + amount, no "+") shows in the Home and Transfers headers.

Auction list
- R4. Nav rail item "Transfers" (gavel icon) between Training and Table, route `/transfers`. Screen: table Name, Pos, Age, Quality (stars), Price (current price, money format) and a side "Deadline" panel `mm:ss` until the list deadline. Rows of lots that have ended show "Sold" (AI won) or "Won" (user won) instead of Price. Tap a row → auction dialog.
- R5. A list has `auction.listSize` = 10 lots. Each lot is a newly generated player (not taken from a club) built with the world generator's player function at a club base drawn uniformly from [`gen.clubBaseMin`, `gen.clubBaseMax`]; positions cycle GK, DEF, DEF, MID, MID, MID, FWD, FWD, DEF, MID. Names are unique against every name in the world. Ids `auc<listNo>-<i>`.
- R6. List deadline = createdMs + `auction.listSeconds` = 180 s, wall clock, saved. A lot ends at its own end time (R9). When every lot of the list has ended and been settled, a new list is generated (listNo + 1, new seed). If the app was closed past the end, this happens on the next settle (app start or entering Transfers).

Single auction
- R7. Start price = value x `auction.startPerMille` = 500 / 1000, rounded down to 1000, min 1000. Next price = price + max(1000, price x `auction.stepPerMille` = 50 / 1000 rounded down to 1000). The first bid is at the start price.
- R8. Bidders: the user and, per lot, 2 to 5 AI managers named after distinct AI clubs of the league ("<Club name> manager"), each with a private max = value x random[800..1400] / 1000. Behaviour per replay second (Contracts): an AI that is not leading and whose max >= next price bids with chance `auction.aiBidPerMille` = 60.
- R9. Anti-sniping: a lot ends at the list deadline, unless a bid is placed in its last `auction.extendSeconds` = 10 s, then its end = bid second + 10. Repeats; each lot extends alone.
- R10. The user may bid on a lot only if it has not ended, he is not already leading it, and next price + sum of current prices of the other unended lots he leads <= cash. Otherwise Bid is disabled with reason "Not enough money" or "You lead". A user may bid many times on a lot (each time after being outbid).
- R11. Dialog (mockup image001, reuse the player dialog header): tabs Auction and Skills. Auction panel: bidder count, the latest 3 bids (name, amount; user shown as "You"), countdown `mm:ss` to the lot end, "Next offer <price>", "Available <cash - committed>", Bid button (when disabled its label is the reason).
- R12. On end the leader wins. User lost: panel shows "SOLD", "Winning offer <price>" and the winner, plus "Keep bidding on other top players", Bid disabled (image009). User won: popup "You won the auction!" with the kit and player name, close X only (image007, no Share); cash is reduced by the price at settle. A lot nobody bid on ends unsold.

Squad
- R13. Max squad `squad.maxPlayers` = 26. A won player is added to `pendingSignings` (saved). Matches use the squad only; pending players never play or train.
- R14. Pending signings show above the Transfers table with Sign. Sign moves the player to the squad only if squad size < 26, else disabled with "Squad full: sell or release a player". Pending signings never expire.
- R15. Player dialog for own players gets an "Offers" tab: Sell (cash += player.value) and Release (no money), each behind a confirm dialog. The player leaves the club; if he was in the draft lineup he is removed from it.
- R16. Sell/Release is disabled if the squad would drop below `squad.minPlayers` = 16 or would have no player with primary GK; reason shown.
- R17. PRD, SRS and use cases list auctions, club cash and sell/release as in scope.

## Contracts
`data/balance.json` new blocks:
```json
"finance": {"startCash": 5000000, "winPrize": 300000, "drawPrize": 150000, "lossPrize": 50000},
"auction": {"listSize": 10, "listSeconds": 180, "extendSeconds": 10, "startPerMille": 500, "stepPerMille": 50,
            "aiBidPerMille": 60, "aiMinBidders": 2, "aiMaxBidders": 5, "aiMaxMin": 800, "aiMaxMax": 1400},
"squad": {"maxPlayers": 26, "minPlayers": 16}
```

`SeasonState` schema 3 (additive): `cash` int, `auction` `AuctionList?`, `pendingSignings` `List<Player>`. `nextSeason` carries all three.

`AuctionList` JSON (only inputs are stored; everything else is replayed):
```json
{"listNo": 3, "seed": 123, "createdMs": 1765000000000, "deadlineMs": 1765000180000,
 "lots": [{"player": {...Player}, "startPrice": 540000, "ai": [{"name": "Riverside manager", "max": 1300000}]}],
 "userBids": [{"lot": 0, "sec": 42}], "settled": [0, 4]}
```

Replay (`lotState(list, lot, nowMs)`), integer seconds `t = max(0, (nowMs - createdMs) ~/ 1000)`, `end = deadlineSec` initially:
- for s in 0..t-1 while s < end: apply user bids with sec == s (each at next price, user becomes leader); then each AI in list order draws once from its own stream `Rng(seed).fork('lot<l>-ai<j>')` (`chance(aiBidPerMille)`, drawn every second whether or not it may bid) and bids if the draw hits, it is not leading and max >= next price. Any bid at second b with b >= end - extendSeconds sets end = b + extendSeconds.
- then apply user bids with sec == t (no AI yet at second t).
- Result `LotState {price, leader (null, 'user' or AI index), bids (list of (bidder, price, sec)), endSec, ended = t >= endSec}`.
A user bid is only stored after `placeBid` validated R10 against `lotState` at the same `nowMs`, so replay always reproduces it.

Core API (`cfm_core` exports):
- `AuctionList newAuctionList(int listNo, int seed, int nowMs, World-or-clubs, Balance, NamePools)`
- `LotState lotState(AuctionList, int lot, int nowMs, Balance)`
- `int committedCash(AuctionList, int nowMs, Balance, {int? exceptLot})`
- `BidCheck canBid(SeasonState, int lot, int nowMs, Balance)` → `ok | ended | leading | noMoney`
- `SeasonState placeBid(SeasonState, int lot, int nowMs, Balance)` (throws `StateError` when `canBid` is not ok)
- `(SeasonState, List<SettledLot>) settleAuction(SeasonState, int nowMs, Balance, NamePools)` — settles ended unsettled lots (user win: cash -= price, add to pendingSignings), creates the first list when `auction` is null, and a new list when all lots are settled. `SettledLot {lot, player, winner name, price, userWon}`.
- `SquadCheck canRemove(SeasonState, String clubId, String playerId, Balance)`, `sellPlayer`, `releasePlayer`, `canSign`, `signPending(SeasonState, String clubId, String playerId, Balance)`.

## Decisions
### Money source
- Chosen: start cash + round prize, no wages.
- Alternatives: start cash only; full wages.
- Why: owner chose; keeps money flowing without an economy system.
- Review later: no

### Clock
- Chosen: wall clock with saved deadline; core takes `nowMs`, only the app reads `DateTime.now()`.
- Alternatives: clock runs only while the screen is open.
- Why: owner chose; matches the reference game.
- Review later: no

### Affordability
- Chosen: next price + current prices of other unended lots the user leads <= cash.
- Alternatives: check each lot against cash alone.
- Why: owner chose; cash can never go negative.
- Review later: no

### Squad over 26
- Chosen: won player becomes a pending signing; sign only when squad < 26; matches use the current squad.
- Alternatives: block Play; force sell in the win popup.
- Why: owner chose.
- Review later: no

### AI-won players
- Chosen: they leave the game.
- Alternatives: join the winning AI club.
- Why: keeps AI squads at 25 and AI lineups unchanged.
- Review later: yes

### Tuning defaults
- Chosen: sale price = value; min squad 16 with a GK; 10 lots; step 5%; start 50% of value; AI max 80-140% of value; all in balance.json.
- Alternatives: none weighed.
- Why: sensible first values, tunable without code.
- Review later: yes

### Auction storage
- Chosen: store seed + user bids, replay state on demand.
- Alternatives: store every AI bid as it happens.
- Why: deterministic, small saves, offline catch-up for free; replay is about 200 seconds x 5 AIs per lot.
- Review later: no

### No self-outbid
- Chosen: the user cannot bid while leading.
- Alternatives: allow raising own bid.
- Why: raising your own lead only wastes money.
- Review later: no

### App timer and win popup
- Chosen: 1 s timer only while the Transfers screen or lot dialog is open; settle also at controller start and on entering Transfers; the won popup shows only for wins settled while on Transfers, others appear as pending signings.
- Alternatives: global app timer.
- Why: no background work; deadlines are wall-clock anyway.
- Review later: no

### Player generator reuse
- Chosen: rename the world generator's `_player` to public `generatePlayer`.
- Alternatives: copy the generation logic.
- Why: DRY; auction players match league players.
- Review later: no

### Money tile placement
- Chosen: money tile in the Home and Transfers headers only, not inside `ChipBar`.
- Alternatives: money tile inside `ChipBar` everywhere.
- Why: adding it to `ChipBar` overflowed the Squad and training headers at 844 px.
- Review later: yes

### Lot dialog tabs
- Chosen: Auction and Skills tabs; no Overview.
- Alternatives: Overview, Skills and Auction.
- Why: Overview holds chip care buttons that only apply to the user's own players.
- Review later: no

### Saves
- Chosen: schema 3 is tested by JSON round-trip only; the app has no disk saves yet.
- Alternatives: add disk saves now.
- Why: out of this feature.
- Review later: no

## Out of scope
Tokens, Search/Negotiate/Assistant tabs, wages, AI-to-AI transfers, real buyers for sales, Share button, nationality flags, transfer windows, contract negotiation.

## Phases
| Phase | Name | Status |
|-------|------|--------|
| 01 | [Core money and squad market](phase-01-core-money-and-squad-market.md) | Completed |
| 02 | [Core auction engine](phase-02-core-auction-engine.md) | Completed |
| 03 | [App transfers screens](phase-03-app-transfers-screens.md) | Completed |
| 04 | [Docs and owner review](phase-04-docs-and-owner-review.md) | Completed |

## Acceptance
- `cd core && dart analyze && dart test`
- `cd app && flutter analyze && flutter test`
- Screenshots in `docs/design/mockups/auction/app/` reviewed by the owner.

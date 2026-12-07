---
phase: 02
title: "Core auction engine"
status: completed
size: M
human_effort: 2h
dependencies: [01]
touches:
  - core/lib/src/transfer/auction.dart
  - core/lib/src/world/world_generator.dart
  - core/lib/src/season/season_state.dart
  - core/lib/cfm_core.dart
  - core/test/**
acceptance:
  - cd core && dart analyze
  - cd core && dart test
---

# Phase 02: Core auction engine

## Overview
List generation, deterministic replay, bidding with the affordability rule, settling. Size M: one module, but the timing logic needs careful tests.

## Requirements
Covers R5-R10, R12 (settle outcome), R13 (add to pending).

## Architecture
- Follow plan Contracts exactly for JSON, replay and API. `AuctionList`, `Lot`, `AiBidder`, `UserBid`, `LotState`, `BidCheck`, `SettledLot` in `transfer/auction.dart` (split into `auction-model` and `auction-replay` files if it passes ~200 lines: `auction_model.dart`, `auction_replay.dart`).
- `newAuctionList`: `Rng(seed)`; per lot `fork('lot<i>')` for club base, player, AI count, AI club picks (distinct, from all clubs except the user's; take user club id as a parameter), AI max.
- `generatePlayer` public in `world_generator.dart` (rename `_player`, update callers); pass a `used` name set built from all clubs and pending signings.
- New list seed: `Rng(list.seed).fork('next').next()` (`nextInt` caps at 2^24); first list seed from the season seed passed by the caller.
- `settleAuction` is idempotent: calling it twice at the same `nowMs` returns the same state and an empty list the second time.
- Clock earlier than `createdMs` clamps to second 0; settled lots stay settled.

## Changes
- `transfer/auction.dart` (create, or the two-file split above); `world_generator.dart` (modify: public `generatePlayer`); `season_state.dart` (modify: add `auction` field, `AuctionList?`, null when missing in JSON; copyWith and nextSeason carry it); `cfm_core.dart` exports.

## Implementation Steps
- [x] 1. Models and JSON.
- [x] 2. `generatePlayer` public; `newAuctionList`.
- [x] 3. `lotState` replay and `committedCash`.
- [x] 4. `canBid`, `placeBid`.
- [x] 5. `settleAuction`.
- [x] 6. Tests, analyze.

## Tests
`core/test/transfer/auction_test.dart`:
- Same seed + same user bids → identical `LotState` at every second; JSON round-trip keeps it.
- Start and step prices per R7 (incl. 1000 minimum).
- Bid at end-11 s does not extend; bid at end-10 s extends to bid+10; second extension works.
- AI never bids above its max; AI does not bid while leading; lot with all AI below start price and no user bid ends unsold.
- R10: user leads lot A at 2M, cash 3M; lot B next 1.2M → noMoney; 0.9M → ok; leading lot → `leading`; ended lot → `ended`.
- Settle: user win reduces cash by price and adds to pending; AI win only marks settled; all settled → new list with listNo+1 and new ids; idempotent; now far past deadline settles everything in one call.
- World generator golden/test output unchanged after the rename.

## Success Criteria
- [x] Analyze and all core tests pass.

## Risk Assessment
- Replay order (user before AI within a second, AI in list order) must match `placeBid` validation, or a stored bid could become invalid on replay. Test: bid, then replay at later `nowMs` and assert the user bid still appears at its price.

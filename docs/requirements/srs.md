# Software Requirements Specification (SRS)

**Project**: Classic Football Manager
**Type**: mobile (offline-first; only the headless core exists today)
**Version**: 1.0
**Last Updated**: 2026-12-07
**Sources**: `plans/261202-2342-core-engine-headless/reports/brainstorm-spec.md` (no PRD yet), `core/` code. Status: Done = in `core/`, Planned = later plans.

Screen descriptions and flows are intentionally omitted: UI is design-led and specified after the design system is approved.

---

## 1. Feature Specifications

### World generation (`world`)
**Description**: Create a fictional, reproducible league.

| ID | Requirement | Priority | Status |
|----|------------|----------|--------|
| FR-WORLD-001 | Generate 16 clubs x 25 players (3 GK, 8 DEF, 8 MID, 6 FWD) from a seed | Critical | Done |
| FR-WORLD-002 | Same seed + balance + names give an identical world | Critical | Done |
| FR-WORLD-003 | Clubs differ in strength (best club avg overall exceeds worst by >= 8) | High | Done |
| FR-WORLD-004 | Names are fictional; unique club names and player ids per world; none on the denylist | High | Done |

Use cases: [world](usecases/world/)

### Squad, lineup and tactics (`squad`)
**Description**: Choose who plays and how.

| ID | Requirement | Priority | Status |
|----|------------|----------|--------|
| FR-SQUAD-001 | Formation presets 4-4-2, 4-3-3, 3-5-2, 4-2-3-1 | High | Done |
| FR-SQUAD-002 | Lineup validation returns reasons: wrong count, duplicate, unknown id, injured, suspended, no goalkeeper, bench > 7 | Critical | Done |
| FR-SQUAD-003 | Auto-pick best available XI and 7-man bench | High | Done |
| FR-SQUAD-004 | Tactics: mentality (5), pressing, line, tempo, width (3 each) | High | Done |
| FR-SQUAD-006 | Season play accepts the user's lineup, tactics and half-time changes per club | High | Done |
| FR-SQUAD-005 | Manual drag-to-assign and set-piece taker | Medium | Planned (UI) |

Use cases: [squad](usecases/squad/)

### Match (`match`)
**Description**: Deterministic simulation producing a UI-agnostic event stream.

| ID | Requirement | Priority | Status |
|----|------------|----------|--------|
| FR-MATCH-001 | `simulate(MatchInput, seed)` returns score, ordered events, stats, ratings | Critical | Done |
| FR-MATCH-002 | Events: kickoff, chance, shot, save, goal, foul, yellow, red, injury, substitution, halftime, fulltime; text is rendered UI-side from `textKey` | Critical | Done |
| FR-MATCH-003 | Home advantage, tactics effects, fatigue, cards, injuries, 90 min + 1-5 stoppage | High | Done |
| FR-MATCH-004 | Half-time tactic change and substitutions (max 5 per side, including automatic ones) | High | Done |
| FR-MATCH-005 | Stats: possession, shots, shots on target, xG, per-player rating | High | Done |
| FR-MATCH-006 | Same input and seed give identical result on every platform | Critical | Done |

Use cases: [match](usecases/match/)

### Season (`season`)
**Description**: Fixtures, table and round-by-round play.

| ID | Requirement | Priority | Status |
|----|------------|----------|--------|
| FR-SEASON-001 | Double round-robin, 30 rounds for 16 clubs, home/away balanced, no more than two in a row | Critical | Done |
| FR-SEASON-002 | Table order: points, goal difference, goals for, club id | High | Done |
| FR-SEASON-003 | Playing a round applies condition recovery, injuries, red-card bans and yellow accumulation | High | Done |
| FR-SEASON-004 | AI clubs auto-pick lineup and choose tactics from relative strength | High | Done |
| FR-SEASON-005 | Next season reuses squads with fresh fixtures and fitness (no aging yet) | Medium | Done |
| FR-SEASON-006 | CLI `core/bin/sim.dart` runs seasons and prints table and stats | Medium | Done |

Use cases: [season](usecases/season/)

### Player care and training (`care`, `training`)
| ID | Requirement | Priority | Status |
|----|------------|----------|--------|
| FR-CARE-001 | The user has three chip counts (injury, morale, condition); a new game starts with `care.startChips` of each; "+" adds `care.refillChips` free (sandbox) | High | Done |
| FR-CARE-002 | Injury chips (`care.injuryChipCost`) heal an injured player fully; bans are untouched | High | Done |
| FR-CARE-003 | Morale tiers Bad < 50 <= Average < 85 <= High; a morale chip raises one tier; a user player rated below 6.0 drops one tier after the round | High | Done |
| FR-CARE-004 | A condition chip adds `care.conditionChipGain` condition, max 100 | High | Done |
| FR-TRAIN-001 | Catalogue of 12 exercises in `data/training.json` (4 each for attack, defence, physical), each with 1-3 skills and an intensity | High | Done |
| FR-TRAIN-002 | A session has 1-6 distinct exercises and at least one user player; each exercise costs 1/2/3/4 condition (easy to very hard) | High | Done |
| FR-TRAIN-003 | Per exercise and player: chance 25/50/75/100 % of +1 on one of its skills, max 99; injured or too-tired players are skipped | High | Done |
| FR-TRAIN-004 | Training is deterministic from the seed, season, round and session count | High | Done |
| FR-UI-002 | Player card (Overview: injury, morale, condition with chip buttons; Skills: 3 groups) and Training screens (hub, choose players, choose exercises, result) | High | Done |

Use cases: [UC-SQUAD-002](usecases/squad/uc-squad-002-player-care.md), [UC-TRAIN-001](usecases/training/uc-train-001-run-training-session.md)

### Money and transfers (`money`, `auction`, `squad`)
| ID | Requirement | Priority | Status |
|----|------------|----------|--------|
| FR-MONEY-001 | The user's club has cash; a new game starts with `finance.startCash` (5M); after each round it earns 300K / 150K / 50K for a win / draw / loss | High | Done |
| FR-MONEY-002 | Money shows as `5M`, `1.25M`, `850K` in the Home and Transfers headers | Medium | Done |
| FR-AUCT-001 | Transfers lists 10 generated players with one shared deadline 180 s after the list starts (wall clock, saved); when all lots end a new list starts | High | Done |
| FR-AUCT-002 | Start price 50 % of value, each bid +5 % (min 1K); 2-5 AI managers per lot, each with a private max of 80-140 % of value | High | Done |
| FR-AUCT-003 | A bid in the last 10 s of a lot extends that lot to bid + 10 s, repeatedly | High | Done |
| FR-AUCT-004 | Lot dialog: bidders, latest 3 bids, countdown, next offer, available money, Bid; ended lots show Sold / Won / Unsold and the winning offer; a win shows a popup | High | Done |
| FR-AUCT-005 | Auction state is replayed from the list seed and the user's bids, so it is deterministic and catches up after the app was closed | High | Done |
| FR-SQUAD-001 | A won player waits as a pending signing until the squad has fewer than 26 players; matches use the current squad | High | Done |
| FR-SQUAD-002 | Player card Offers tab: Sell (cash += value) or Release (no money), after a confirm; the lineup refills the hole | High | Done |

Use cases: [UC-TRANSFER-001](usecases/transfer/uc-transfer-001-bid-in-auction.md), [UC-TRANSFER-002](usecases/transfer/uc-transfer-002-sell-or-release-player.md)

### Not yet built
| ID | Requirement | Priority | Status |
|----|------------|----------|--------|
| FR-FIN-001 | Gate and sponsor income; wage costs; wage budget; board objectives (cash and round prizes are done, FR-MONEY-001) | High | Planned |
| FR-TRF-001 | Market search/filter, shortlist, offers with AI counter/accept/reject, contract renewals, AI-to-AI trades (auction, sell and release are done) | High | Planned |
| FR-LIFE-001 | Aging, progression/decline, retirement, yearly regens | High | Planned |
| FR-SAVE-001 | Season state serializes to versioned JSON (done); local multi-slot saves with versioned schema and safe refusal of corrupt saves | High | Planned |
| FR-UI-001 | Flutter client reading state and dispatching actions, no game rules; core loop screens done (Home, Squad, Match, Result, Table); other screens planned | High | In progress |

## 5. Data Models

| Entity | Key fields | Notes |
|--------|-----------|-------|
| Player | id, name, age, primary/secondary position, 7 attributes (1-99), condition 0-100, morale 0-100, injuredUntilRound, suspendedRounds, wage, contractEndSeason, value | Immutable; `copyWith` for state changes |
| Club | id, name, players[] | |
| Lineup | formation, 11 starter ids by slot (slot 0 = GK), bench ids | |
| Tactics | mentality, pressing, line, tempo, width | |
| Fixture / FixtureResult | round, homeId, awayId, goals | |
| MatchEvent | minute, type, playerIds, side, data, textKey | Frozen interface |
| Balance | schemaVersion, constants from `data/balance.json` | Versioned, additive |
| SeasonState | season, round, clubs, fixtures, results, yellows, chips, trainingSessions, cash, auction, pendingSignings | JSON schemaVersion 3; version 1 loads with zero chips, versions 1-2 with start cash and no auction |
| AuctionList | listNo, seed, createdMs, deadlineMs, lots (player, startPrice, AI bidders with max), userBids (lot, second), settled | Prices and leaders are replayed, not stored |
| Exercise | id, name, category, skills, intensity | From `data/training.json` |

Relationships: Club 1:N Player; SeasonState 1:N Club, Fixture, FixtureResult.

## 6. Business Rules & Validations

| ID | Rule | Applies To | Enforcement |
|----|------|-----------|-------------|
| BR-001 | Injured or suspended players cannot be in a lineup | squad, season | Validator + auto-pick |
| BR-002 | Goalkeeper slot must hold a goalkeeper | squad | Validator |
| BR-003 | At most 5 substitutions per side per match; at most 7 on the bench | match, squad | Engine + validator |
| BR-004 | A red card removes the player (no replacement) and bans 1-3 rounds; second yellow counts as red | match, season | Engine + season |
| BR-005 | Every 5 yellow cards give a one-round ban and reset the count | season | Season |
| BR-006 | Outcome-affecting math is integer-only with the project RNG; no `dart:math`, no I/O in `core/lib` | all | Tests |
| BR-007 | Balance constants come only from `balance.json`; missing or negative values are rejected | all | `Balance.fromJson` |
| BR-008 | Chips are spent only when the action changes the player and enough chips remain | care | `canApplyCare` |
| BR-009 | A player trains only if not injured and his condition covers the session cost; condition never goes below 0 | training | `train` |
| BR-010 | Morale drops after a round only for user-controlled clubs | season | `playRound` |
| BR-011 | A bid is allowed only if the lot has not ended, the user does not already lead it, and next price + prices of other lots he leads <= cash | auction | `canBid` |
| BR-012 | A lot ends at the list deadline unless a bid lands in its last 10 s; then it ends 10 s after that bid | auction | `lotState` |
| BR-013 | The squad holds at most 26 players; a won player is signed only below that | squad | `canSign` |
| BR-014 | Selling or releasing must leave at least 16 players and one goalkeeper | squad | `canRemove` |

## 7. Non-Functional Requirements

| Category | Requirement | Target |
|----------|------------|--------|
| Performance | One match simulation | < 100 ms on a mid-range phone (about 0.6 ms on desktop) |
| Performance | One 30-round season | < 2 s on desktop |
| Determinism | Same seed and input | Identical output; golden vectors in `core/test/match/golden/` |
| Balance | Equal sides over 2000 matches | 2.3-3.0 goals; H/D/A 40-50/20-30/25-35 %; reds < 0.15, yellows 2-5, injuries < 0.3 per match |
| Balance | +10 overall side | Wins 60-90 % |
| Reliability | 10 seasons x 20 seeds | No invariant violation |
| Product | No monetization hooks | Zero in codebase |

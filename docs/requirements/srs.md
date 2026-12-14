# Software Requirements Specification (SRS)

**Project**: Classic Football Manager
**Type**: mobile (offline-first; only the headless core exists today)
**Version**: 1.0
**Last Updated**: 2026-12-14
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
| FR-MATCH-007 | A match can be run as a session: advance minute by minute, change tactics, substitute and swap positions between minutes (all-or-nothing, same slot for a substitute); result equals `simulate` when nothing is changed and does not depend on how the minutes are chunked | High | Done |
| FR-MATCH-008 | The AI side reacts at minutes 60 and 75: one mentality step toward attack when trailing, toward defence when leading | Medium | Done |
| FR-MATCH-009 | Live match screen with Opponent, Live, Lineup and Tactics pages; one continuous clock of 2.5 s per minute with no pause, speed change, skip or auto-pause | High | Done |
| FR-MATCH-010 | Lineup and tactics changes in a live match are a draft applied only on Confirm (Cancel drops it; a stale draft applies nothing); a draft substitution shows a red down arrow on the player going off and a green up arrow on the one coming on, both glowing; after Confirm the arrows stay and players taken off are dimmed on the bench and cannot be dragged | High | Done |
| FR-MATCH-011 | Friendly against a friend's published squad (AI-controlled); no effect on season, cash, condition, injuries or table | High | Done |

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

### Saved game, club and coach (`save`, `club`, `coach`)
| ID | Requirement | Priority | Status |
|----|------------|----------|--------|
| FR-SAVE-002 | One save slot (`save.json` in the app documents directory) written after every change (at most once per 500 ms) and when the app is paused; opening the app continues it. The web build does not save | Critical | Done |
| FR-SAVE-003 | Writes go to a temp file and are renamed over the save; an unreadable or unknown-version save is renamed to `save-corrupt-<ms>.json`, a new game starts and a notice shows; a failed write shows a notice once and retries on the next change | Critical | Done |
| FR-SAVE-004 | No in-game New game: a career stays with its one club (a later account feature keeps one club per account) | High | Done |
| FR-CLUB-001 | Club Overview: home and away shirts with their GK shirts, crest, and details (club level `-`, founded, country, city, stadium "<name> Stadium", capacity `-`, coach, fan club); edit name (3-24 characters, unique ignoring case), country (fixed list), fan club, city | High | Done |
| FR-CLUB-002 | Club Store: 12 shirts, 6 crests, 6 GK shirts, all free; a shirt is used as home or away, and taking the shirt the other slot wears swaps the two (same for GK shirts); a crest applies after a confirm; item 0 is the generated look; the user club wears its away shirt when it plays away | High | Done |
| FR-CLUB-003 | Season and History tabs: won, drawn, lost, goals for and against, longest winning and unbeaten runs, biggest win, most appearances, top scorer, most goals in a match; attendance and assists show `-` until tracked. History adds league titles and four cup slots shown `-` | High | Done |
| FR-CLUB-004 | Every match records each player's appearances, goals and best goals in one match; at season end the user club's summary and its players' career totals are kept | High | Done |
| FR-COACH-001 | Coach screen: name and nationality (editable; name 2-24 characters), coach level `-`, career start, team strength, style (mentality), form (last 5), fan club, stadium, favourite formation, association `-` | Medium | Done |
| FR-UI-003 | The header logo opens a menu with Home, Squad, Training, Transfers, Table, Club and Coach | High | Done |
| FR-UI-004 | Home: a full-screen Next match hero with the Play round button; scrolling down shows the Last result card (two thirds; opens the full-time summary while its detail is in memory) and Form and Squad status (one third) | Medium | Done |

Use cases: [UC-CLUB-001](usecases/club/uc-club-001-edit-club-and-kits.md), [UC-CLUB-002](usecases/club/uc-club-002-view-club-statistics.md)

### Not yet built
| ID | Requirement | Priority | Status |
|----|------------|----------|--------|
| FR-FIN-001 | Gate and sponsor income; wage costs; wage budget; board objectives (cash and round prizes are done, FR-MONEY-001) | High | Planned |
| FR-TRF-001 | Market search/filter, shortlist, offers with AI counter/accept/reject, contract renewals, AI-to-AI trades (auction, sell and release are done) | High | Planned |
| FR-LIFE-001 | Aging, progression/decline, retirement, yearly regens | High | Planned |
| FR-SAVE-001 | Multiple save slots (one auto-saved slot is done, FR-SAVE-002) | Low | Planned |
| FR-UI-001 | Flutter client reading state and dispatching actions, no game rules; core loop, training, transfers, club and coach screens done; other screens planned | High | In progress |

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
| SeasonState | season, round, clubs, fixtures, results, yellows, chips, trainingSessions, cash, auction, pendingSignings, playerStats, history | JSON schemaVersion 4; version 1 loads with zero chips, versions 1-2 with start cash and no auction, versions 1-3 with no stats or history |
| PlayerSeasonStats | apps, goals, best (most goals in one match), assists (null until tracked) | Per player per season; reset at season end |
| ClubHistory | clubId, seasons (season, position, W/D/L, GF/GA, runs, biggest win), career (player id -> name and totals) | The user club only |
| ClubProfile / CoachProfile | fan club, city, country, home/away shirt, home/away GK shirt, crest (store indexes) / name, country | Kept in the save file, not in SeasonState |
| Save file | saveVersion 1, createdMs, seed, userClubId, state, draft (formation, starters, bench), tactics, club, coach | `save.json`; unreadable saves are kept aside |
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
| BR-015 | An unreadable save is never overwritten; it is moved aside before a new game is written | save | `openGame` |
| BR-016 | The club name is 3-24 characters after trimming and differs (ignoring case) from every other club; the coach name is 2-24 characters | club, coach | `clubNameError`, `coachNameError` |
| BR-017 | The user club wears its away shirt in matches it plays away; AI clubs keep their generated kit and crest | club | `kitFor` |
| BR-018 | History totals sum all seasons; runs and biggest win are the best single-season values (equal margins keep the earlier); player leaders tie to the lower id | club | `HistoryStatsTab`, `leader` |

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

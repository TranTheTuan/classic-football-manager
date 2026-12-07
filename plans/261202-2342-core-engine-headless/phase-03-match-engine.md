---
phase: 03
title: "Match engine"
status: completed
priority: P1
size: L
human_effort: 4-6h
dependencies:
  - 02
touches:
  - core/lib/src/match/**
  - core/lib/cfm_core.dart
  - core/test/match/**
  - data/balance.json
acceptance:
  - cd core && dart analyze
  - cd core && dart test test/match
---

# Phase 03: Match engine

## Overview
`simulate(MatchInput, seed) -> MatchResult`, probability-based per minute, emitting an ordered event list. This is the riskiest phase because of balance tuning. Size L.

## Requirements
- Functional: 90 minutes plus stoppage (rolled 1-5 min), home advantage, tactics effects, half-time tactic change and substitutions (up to 5), cards, injuries, fatigue, stats (possession, shots, shots on target, xG sum, per-player rating).
- Non-functional: deterministic, integer-only outcome math, pure function (no I/O), under 100 ms per match on a mid-range phone (measure in a benchmark test with a generous desktop threshold).

## Architecture
Interface (frozen for later phase-sim and 2D replay):
```
MatchInput { home: TeamSheet, away: TeamSheet, balance, halftimeChanges? }
TeamSheet  { lineup, tactics, players-by-id snapshot }
MatchEvent { minute, type, playerIds, teamSide, data }   // types: kickoff, chance, shot, save, goal, foul, yellow, red, injury, substitution, halftime, fulltime
MatchResult{ score, events[], stats, ratings }
```
Per-minute loop (all integers, per-mille probabilities):
1. Unit ratings per side: attack, midfield, defence, keeper, from lineup overalls weighted by slot, adjusted by condition, morale, tactics modifiers (from balance.json).
2. Possession roll weighted by midfield ratio, tempo, pressing.
3. Attacking side rolls for chance: `p_chance = base + k * (attack - opp_defence)`, clamped; mentality raises own chance and opponent's counter chance.
4. Chance -> shot quality (shooter overall, pressure) -> on target -> keeper save roll -> goal; xG recorded per shot.
5. Fouls/cards/injuries from pressing, tackling and random rate; red-carded or injured players removed, ratings recomputed.
6. Fatigue: condition drops per minute by stamina and pressing; low condition scales ratings.
7. Auto substitution for injury or red; manual subs at half-time through `halftimeChanges`.
Narrative text is NOT produced here; events carry data and a `textKey` for UI-side commentary.

## Related Code Files
- Create: `core/lib/src/match/match-input.dart`, `match-event.dart`, `match-result.dart`, `team-ratings.dart`, `match-simulator.dart`, `match-stats.dart`, tests, a `tool/` or test helper that runs N matches and prints aggregates.
- Modify: `data/balance.json` (match constants), barrel.

## Implementation Steps
1. Types and the frozen interface plus event ordering rules.
2. Team ratings calculation with unit tests (stronger lineup -> higher ratings; tactics modifiers apply).
3. Simulator main loop; start with goals only, then add cards, injuries, substitutions, fatigue one at a time with tests each.
4. Statistical test harness over 2000 matches between generated clubs; tune `balance.json` until targets hold.
5. Determinism and golden-vector tests (fixed input + seed -> fixed score and event hash) stored in `core/test/match/golden/` for the future Go port.
6. Benchmark test.

## Success Criteria
- [ ] Mean total goals per match between 2.3 and 3.0.
- [ ] Home win share 40-50 percent, draw 20-30, away win 25-35 for equal-strength sides.
- [ ] A side with +10 average overall wins at least 60 percent against an equal-tactics opponent, and not more than 90 percent.
- [ ] Red cards per match under 0.15, yellow 2-5, injuries under 0.3.
- [ ] Never more than 11 players on the pitch per side; no player acts after removal; events are minute-ordered.
- [ ] Determinism and golden tests pass.

## Risk Assessment
Tuning can sprawl: stop when the numeric targets hold; do not add mechanics beyond the list. Tactic effects must be measurable (test that each tactic setting moves a stat in the intended direction) but small. Changing the event interface later breaks UI and the future Go port, so freeze it here.

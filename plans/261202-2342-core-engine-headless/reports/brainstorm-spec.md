# Spec: Classic Football Manager (mobile) — brainstorm

Date: 2026-12-02 | Status: draft for review | Flags: none
Note: unrelated to the Wikichart repo; greenfield, new repo needed.

## 1. Problem
- Top Eleven today = monetization-first (gacha, paywalls, timers). Core fun (squad, tactics, transfers) diluted.
- Goal: "classic" manager game, core loop only, no pay-to-win, no money-extraction mini-games.
- Players: football fans who want depth + fairness; solo offline first, online later.

## 2. Decisions (confirmed with user)
| # | Topic | Decision |
|---|---|---|
| 1 | Pacing | Hybrid: offline turn-based ("play next round"); online later = scheduled matches. Engine uses abstract game clock. |
| 2 | Match view | Text commentary + key events first; 2D replay later (engine emits event stream, UI-agnostic). |
| 3 | Data | Fully fictional players/clubs/leagues, procedurally generated. No import. |
| 4 | Tech | Flutter client + Go server. Engine in Go = canonical; Dart port for offline only. Balance constants shared as JSON; golden tests. (User was still weighing Dart vs Go; final stack choice open — see §10.) |
| 5 | Sim depth | v1 probability-based from aggregate ratings; internal swap to per-phase sim later without changing event interface. |
| 6 | MVP scope | Option B: core + transfers, **offline vs AI only**. |

## 3. Out of scope (v1)
- Online play, accounts, server, PvP, player auctions.
- 2D match view.
- Training, youth academy, scouting, facilities (post-MVP depth).
- Any real-money feature, gacha, ads, countdown timers, VIP.
- Real names/logos/licensing.

## 4. MVP features (offline, vs AI)
1. **New game**: generate world: 1 league (16 clubs), ~25 players/club, user picks a club.
2. **Players**: position(s), age, attributes, overall, condition (fitness), morale, injury, suspension, contract (wage, expiry), market value.
3. **Squad**: 11 + bench, formation presets (4-4-2, 4-3-3, 3-5-2, 4-2-3-1, …), drag to assign, auto-pick.
4. **Tactics**: mentality, pressing, defensive line, tempo, width; set-piece taker; roles minimal. Changes allowed at half-time and via substitutions.
5. **Match**: simulated, text commentary, events (goal, chance, card, injury, sub), post-match report (score, possession, shots, xG, ratings).
6. **Season**: fixtures, table, round-by-round play, season end, promotion/relegation stub (single league: reset + new season with aging).
7. **Finance**: single in-game currency (earned only by play); income (gate, sponsors, prize), costs (wages); wage budget; board objectives.
8. **Transfers (vs AI)**: market list/search/filter, shortlist, make offer, AI counter/accept/reject based on value + need, sell own players, free agents, contracts (renew, release). AI clubs trade with each other.
9. **Player lifecycle**: aging, progression/decline, retirement, regens added each season.
10. **Save/load**: local, multiple slots.

## 5. Post-MVP backlog (ordered)
Training, youth academy, scouting, facilities, board/sacking, 2D replay, per-phase sim, **online** (leagues of real users + AI fill, scheduled matches, player auctions, leaderboards, server-authoritative results).

## 6. Architecture
- `engine/` pure, deterministic, seeded RNG, no I/O/UI. Input: squads+tactics+seed. Output: ordered event list + stats.
- `game-core` (season, finance, transfers, AI): depends on engine; pure state transitions; serializable state.
- `ui` (Flutter): reads state, dispatches actions. No game rules.
- `storage`: local DB/JSON saves, versioned schema + migrations.
- Shared: `balance.json` (constants, formulas params), golden test vectors.
- Online later: Go server runs canonical engine; client never self-reports results.

## 7. Key interface
`simulate(match_input, seed) -> { events[], stats, final_score }` where event = `{minute, type, players[], text_key, data}`. Stable across sim-depth upgrades and 2D replay.

## 8. Edge cases / errors
- Invalid lineup (position, <11, suspended/injured players) → block with reason; auto-fix option.
- Wage budget exceeded on signing/renewal → reject with reason.
- AI never creates impossible state (squad < 16 or > 30 → auto sign/release).
- Corrupt/old save → versioned migration, else refuse load safely (no overwrite).
- Determinism: same seed + input = same result; use integers/fixed-point for outcome-affecting math.

## 9. Testing
- Engine: unit + statistical tests (goals/match ≈ 2.6, home advantage, stronger team wins ≈ expected rate), golden vectors.
- Game-core: season simulation of N seasons, invariants (budgets ≥ rules, squad sizes, no duplicate players).
- AI transfers: soak test over many seasons; economy shouldn't inflate/deflate unbounded.
- UI: widget tests for lineup/tactics/transfer flows; save/load round-trip.

## 10. Risks / open questions
- Dart vs Go client/engine final choice not locked (user undecided on stack; §2 row 4 is the working assumption: Flutter + Go).
- Balance tuning is the main time sink; start with simple formulas + telemetry in tests.
- Dual engine (Dart offline + Go online) means two implementations to keep roughly consistent.
- AI transfer market economy can drift; needs soak testing.
- Procedural name/data generation quality (cultural variety, no real-person collisions).

## 11. Success criteria (MVP)
- Complete 10 consecutive seasons without crash or invalid state.
- A match sim < 100 ms on mid-range phone.
- Stronger/better-tactics team wins significantly more often (statistical test).
- A new player can start, set lineup, play a round, and make a transfer within 5 minutes.
- Zero monetization hooks in the codebase.

## 12. Next steps
- Confirm stack (§10), then `/adf-plan` for sub-project 1 (engine + data model), then game-core, UI, transfers.

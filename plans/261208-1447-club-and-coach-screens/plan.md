---
title: "Saved game, Club screen and Coach screen"
status: in-review
priority: high
sources:
  - "spec: file:plans/reports/brainstorm-feature-spec-261208-1447-club-and-coach-screens-report.md"
  - "design: file:docs/design/mockups/club-manager/"
authoritative: "spec: file:plans/reports/brainstorm-feature-spec-261208-1447-club-and-coach-screens-report.md"
---

# Saved game, Club screen and Coach screen

The game saves itself to one file and continues on the next launch. The user club gets an identity (name, country, city, fan club, chosen kits and crest), a Club screen with four tabs (Overview, Store, Season, History) and a Coach screen. Season and career statistics are recorded from now on. Builds on the completed auction plan (same `season_state.dart`, `game_controller.dart`, `nav_rail.dart`).

Risk verdict: GO. Local single-player data only; save schema bump is additive (old `SeasonState` versions load with defaults); corrupt saves are kept, never overwritten.

## Requirements
Save
- R1. One save slot. The game saves after every change of game state and when the app goes to the background; opening the app continues the saved game. No save on web (web starts fresh every launch).
- R2. The save holds: `saveVersion` = 1, `createdMs`, `seed`, `userClubId`, `SeasonState`, lineup draft (formation name, starters, bench), tactics, club profile, coach profile (format in Contracts). Not saved: training selections, last round playback, open dialogs.
- R3. Writes are atomic (write `save.json.tmp`, then rename over `save.json` in the app documents directory) and coalesced: at most one write per 500 ms of changes; pending changes are written at once when the app is paused.
- R4. A save that fails to parse, or has an unknown `saveVersion` or `SeasonState` schema, is never overwritten: it is renamed to `save-corrupt-<ms>.json`, a new game starts and a notice shows once: "Your saved game could not be read. A new game was started." A write error shows once "Could not save the game." and the next change tries again.
- R5. New game: confirm dialog "Start a new game? Your current career is lost." (Cancel / Start). Start builds a fresh world (seed from the clock, as today) and replaces the save.
- R6. `SeasonState` schema 4 adds `playerStats` and `history` (Contracts). Schema 1-3 load with empty `playerStats` and no history.

Club screen: menu item "Club", tabs Overview, Store, Season, History
- R7. Overview top: home shirt with the home GK shirt (left), crest (middle), away shirt with the away GK shirt (right). Below: panel "Club details" with a pencil (edit) button.
- R8. Club details rows in this order (two columns): Club level `-`; Founded = `createdMs` as dd/MM/yyyy; Country; City (`-` when empty); Stadium = "<club name> Stadium"; Capacity `-`; Coach = coach name; Fan club (`-` when empty).
- R9. Edit replaces the panel ("Edit club", X cancels, Confirm saves): Club name (trimmed, 3-24 characters, not equal ignoring case to another club's name), Country (pick from the country list, Contracts), Fan club (0-30 characters), City (0-24 characters). While the name is invalid Confirm is disabled and the reason shows under the field: "3 to 24 characters" or "Another club has this name". A rename shows everywhere (Home, Table, Match, Result).
- R10. Store: sections "Shirts", "Crests", "GK shirts", each a grid of item cards (picture + label). Items in use show a check mark: Shirts 2 (home, away), GK shirts 2 (home GK, away GK), Crests 1. All items are free and unlocked.
- R11. Tapping a shirt or a GK shirt opens a small choice "Use as home" / "Use as away" (GK: "Use as home GK" / "Use as away GK"); tapping a crest applies it. The change applies at once and is saved. The same item may be both home and away.
- R12. Catalogs (app side): 12 shirts, 6 GK shirts, 6 crests. Item 0 of Shirts is the club's generated kit (`Kit.of(userClubId)`) and item 0 of Crests is today's generated crest, so a new game looks as today. Defaults: home shirt 0, away shirt 1, home GK 0, away GK 1, crest 0.
- R13. Where the user's shirt is drawn (Home, Table, Squad lineup, Match, Result, score header, player card, auction won popup), it is the home shirt, except in Match, Result, score header and Home's next-fixture card when the user club is the away side: then the away shirt. The crest is the chosen crest everywhere a `Crest` of the user club is drawn. AI clubs keep their single generated kit and crest. GK shirts appear only on the Club screen (Overview and Store).
- R14. Season tab (current season, user club): counters Won / Drawn / Lost; rows Goals scored, Goals conceded, Average attendance `-`, Longest winning run, Longest unbeaten run, Biggest win (e.g. "4-0 v Riverside", `-` if no win), Most appearances, Top scorer, Top assists `-`, Most goals in a match. Player rows show "Name (n)"; ties go to the lower player id; `-` when nobody qualifies (n = 0).
- R15. Player season stats are recorded in every played match for every player: appearances (+1 if the player id is in `MatchResult.ratings`), goals (+1 per goal event with the player as `playerIds.first`), best goals in one match. `assists` exists and stays null.
- R16. At season end the user club's summary is appended to the history: season, final position, W/D/L, GF/GA, longest winning and unbeaten runs, biggest win; and each user-club player's season stats are added to career totals (apps, goals, best match goals, name kept).
- R17. History tab: trophy row with five slots: "League titles" = number of history seasons with position 1, and "Cup", "Super Cup", "Champions Cup", "World Cup" shown with `-`. Below: the same counters and rows as R14, over all finished seasons plus the current season: totals summed; runs = the longest single-season value; Biggest win = the largest goal difference (ties: the earlier season); player rows from career totals plus current season stats of user-club players, and players who left keep their stored name.

Coach screen: menu item "Coach", one tab "Overview"
- R18. Header card: avatar placeholder (drawn silhouette, not editable), coach name with a pencil button, Nationality, Coach level `-`, Career started = `createdMs` as dd/MM/yyyy.
- R19. Rows: Team strength (`ownStrength` with stars, as in the Squad header), Style (current tactics mentality: "Ultra defensive", "Defensive", "Balanced", "Attacking", "Ultra attacking"), Form (`lastFive` as W/D/L chips, padded with `-` slots to 5), Fan club, Stadium, Favourite formation (current formation name), Association `-`. No "favourite achievements" panel.
- R20. Edit (pencil) replaces the header text with: coach name (trimmed, 2-24 characters; reason "2 to 24 characters") and nationality from the country list; X cancels, check saves.
- R21. A secondary button "New game" on the Coach screen runs R5.

Navigation and defaults
- R22. The logo menu lists 7 items in order: Home, Squad, Training, Transfers, Table, Club, Coach. Item height 50 px, icon 22 px, label at least 13 px, so 7 items fit a 360 px tall screen. Routes `/club`, `/coach`.
- R23. New game defaults: Country "England", City "", Fan club "<club name> Fans", coach name "Manager", coach nationality "England", `createdMs` = launch time.
- R24. PRD, SRS (saved game, club, coach, stats rows) and the component catalog describe the feature; screenshots in `docs/design/mockups/club-manager/app/`.

## Contracts
Save file `save.json`:
```json
{"saveVersion": 1, "createdMs": 1765180000000, "seed": 123456, "userClubId": "c07",
 "state": {...SeasonState schema 4},
 "draft": {"formation": "4-4-2", "starters": ["p1", "..."], "bench": ["p12", "..."]},
 "tactics": {"mentality": "balanced", "pressing": "medium", "line": "medium", "tempo": "medium", "width": "medium"},
 "club": {"fanClub": "Riverside Fans", "city": "", "country": "England",
          "homeShirt": 0, "awayShirt": 1, "homeGk": 0, "awayGk": 1, "crest": 0},
 "coach": {"name": "Manager", "country": "England"}}
```

`SeasonState` schema 4 additions:
```json
"playerStats": {"p1": {"apps": 3, "goals": 2, "best": 2}},
"history": {"clubId": "c07",
  "seasons": [{"season": 1, "position": 3, "won": 15, "drawn": 6, "lost": 9, "gf": 48, "ga": 35,
               "winRun": 5, "unbeatenRun": 9, "bigWin": {"for": 4, "against": 0, "opponent": "c03"}}],
  "career": {"p1": {"name": "J. Smith", "apps": 30, "goals": 12, "best": 3}}}
```
`assists` is omitted from JSON while null. `bigWin` is omitted when the season had no win.

Core API (`cfm_core` exports):
- `class PlayerSeasonStats {int apps, goals, best; int? assists}` (immutable, JSON).
- `class ClubSeasonStats {won, drawn, lost, gf, ga, winRun, unbeatenRun; BigWin? bigWin}`; `ClubSeasonStats clubSeasonStats(List<FixtureResult> results, String clubId)` (results in round order).
- `class SeasonSummary`, `class CareerEntry {name, apps, goals, best}`, `class ClubHistory {clubId, seasons, career}` (JSON).
- `SeasonState.nextSeason(int seed, {String? historyClubId})`: when given, appends the summary (position from `table`) and career totals for players of that club, then starts with empty `playerStats`; history carries over.
- `SeasonState renameClub(SeasonState s, String clubId, String name)`.
- `Tactics.toJson/fromJson`, `Formation.byName(String)` (over `f442, f433, f352, f4231`).
- `ClubProfile`, `CoachProfile` (JSON, `copyWith`) in `core/lib/src/model/club_profile.dart`.

Country list (app constant, sorted): Argentina, Australia, Belgium, Brazil, Canada, Croatia, Denmark, England, France, Germany, Italy, Japan, Mexico, Netherlands, Nigeria, Norway, Portugal, Scotland, Senegal, South Korea, Spain, Sweden, United States, Uruguay, Vietnam, Wales.

## Decisions
### Save storage
- Chosen: one JSON file via `path_provider` documents dir + `dart:io`, temp file then rename, auto-save with a New game button.
- Alternatives: `shared_preferences`; SQLite; several save slots.
- Why: owner chose one auto-saved slot; a fresh state is about 136 KB, too big for preferences and too simple for SQL.
- Review later: no

### Unknown values
- Chosen: every mockup label stays; values without a system show `-`; each has a nullable field so a later system only fills the value.
- Alternatives: hide the rows; invent simple formulas.
- Why: owner chose.
- Review later: no

### Store behaviour
- Chosen: all items free and applied at once; shirts ask home or away.
- Alternatives: confirm dialog; paid items.
- Why: owner chose "change at once"; two shirt slots share one list, so the slot must be asked.
- Review later: yes

### Navigation
- Chosen: Club and Coach both in the logo menu (7 items, 50 px each).
- Alternatives: Coach reached from Club; both from Home.
- Why: owner chose.
- Review later: no

### New game button place
- Chosen: on the Coach screen.
- Alternatives: Home; a settings screen.
- Why: "start a new career" belongs to the coach; no settings screen exists.
- Review later: yes

### Where stats live
- Chosen: `playerStats` for all players and `history` for the user club inside `SeasonState`, updated by core `playRound` / `nextSeason`; no RNG use, so match results do not change.
- Alternatives: collect stats in the app controller.
- Why: deterministic, tested in core, saved with the state.
- Review later: no

### Profiles outside SeasonState
- Chosen: `ClubProfile` / `CoachProfile` are core JSON models stored in the save wrapper, not in `SeasonState`; the club name stays in `Club.name`.
- Alternatives: put them in `SeasonState`.
- Why: they are user settings, not simulation state; keeps `SeasonState` about the league.
- Review later: no

### Assists
- Chosen: not recorded; "Top assists" shows `-`.
- Alternatives: add an assister to goal events.
- Why: the match event interface and RNG sequence are frozen (code standards); changing them breaks golden vectors.
- Review later: yes

### Text and flags
- Chosen: English UI like the other screens; country names without flags.
- Alternatives: Vietnamese text; flag images.
- Why: consistency; no flag assets and the font has no emoji.
- Review later: no

### Coach avatar
- Chosen: drawn placeholder, not editable.
- Alternatives: pick from avatars.
- Why: the request lists editing name and nationality only.
- Review later: no

### Built differently from the phase notes
- Chosen: `kitFor` / `crestFor` / `gkKit` are an extension on `GameController` in `app/lib/ui/kit_store_catalog.dart`; `Crest` looks up the user's crest through `GameScope.maybeOf`, so its call sites did not change.
- Chosen: New game resets the controller in place (`seed` and `userClubId` are no longer `late final`), so `GameScope` and `AutoSave` keep the same controller; New game then returns to Home.
- Chosen: the coach avatar placeholder is the tie icon on a charcoal tile; edit buttons are labelled Cancel / Save; "New game" sits in the Coach header; menu labels scale down to one line if a font is too wide.
- Chosen: a new game is written at launch (not only after the first change), so the next launch continues the same world.
- Chosen: tests are grouped as `core/test/season/club_stats_test.dart`, `app/test/game/save_test.dart`, `app/test/ui/kit_lookup_test.dart` and `app/test/screens/club_coach_test.dart` instead of the file names listed in the phases.
- Alternatives: the controller-owned lookups, a new controller for New game, and per-requirement test files as written in the phase notes.
- Why: smaller diffs, no extra dependency; behaviour matches R1-R23.
- Review later: no

### Owner changes after review (2026-12-08)
- Chosen: New game is removed (R5, R21 dropped; `newGame()` deleted): a career stays with its one club, and a later account feature keeps one club per account. Picking the shirt the other slot wears swaps home and away (shirts and GK shirts). A crest applies only after a confirm dialog (Cancel / "Use this crest").
- Alternatives: keep New game; block picking a shirt already in the other slot; crest applies at once.
- Why: owner's request.
- Review later: no

## Out of scope
Assists, attendance, capacity, club and coach levels, associations, other competitions, achievements; paid or locked store items; kit editor; flag images; several save slots, cloud sync, web saves; editing AI clubs; resuming a match playback after the app was killed; GK shirts in lineup or match views.

## Phases
| Phase | Name | Status |
|-------|------|--------|
| 01 | [Core stats, history and profiles](phase-01-core-stats-history-and-profiles.md) | Completed |
| 02 | [App saved game and kit lookups](phase-02-app-saved-game-and-kit-lookups.md) | Completed |
| 03 | [App Club and Coach screens](phase-03-app-club-and-coach-screens.md) | Completed |
| 04 | [Docs and owner review](phase-04-docs-and-owner-review.md) | In Review |

## Acceptance
- `cd core && dart analyze && dart test`
- `cd app && flutter analyze && flutter test`
- Screenshots in `docs/design/mockups/club-manager/app/` reviewed by the owner.

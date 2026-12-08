# Feature spec: Club and Coach screens, saved game

- Date: 2026-12-08
- Type: feature spec (with one technical decision: how to save)
- Mockups: `docs/design/mockups/club-manager/` (7 screenshots: club overview, club edit, kit store, season stats, all-time stats, coach overview, coach edit)
- Status: waiting for owner review

## Problem

1. The app builds a new world on every launch (`app/lib/main.dart` seeds from the clock). Nothing is saved, so progress, cash, auction wins and any club identity are lost.
2. The user's club has no identity beyond a generated name: kit and crest come from a hash of the club id (`Kit.of`, `Crest`), and there is no club or coach page.
3. There are no season or history statistics; match events are dropped after each round and `nextSeason()` throws the season's results away.

## Scout facts the design relies on

- `SeasonState` (schema 3) already round-trips to JSON; a fresh state is about 136 KB.
- `GameController` holds data outside `SeasonState` that a save also needs: `seed`, `userClubId`, the lineup draft (formation, starters, bench) and tactics.
- `Club` has only `id`, `name`, `players`. `Kit.of(clubId)` / `Crest` are used in 10 files (home, table, lineup, match, result, score header, player card, auction won).
- Match engine goal events carry the scorer only, no assister; `MatchResult.ratings` lists every player who appeared. Adding assists would change the RNG sequence of every match, so it is out of scope.
- `FixtureResult` holds the score only. The nav menu holds 5 items at 68 px (sized for a 360 px tall screen).

## Requirements

### Save
- R1. One save slot. The game saves itself after every change of game state and when the app goes to the background; opening the app continues the saved game.
- R2. The save holds: save format version, `seed`, `userClubId`, `SeasonState`, lineup draft (formation, starters, bench), tactics, club profile, coach profile. Transient UI state (training selections, last round playback, open dialogs) is not saved.
- R3. Writes are atomic: write a temp file, then rename over `save.json` in the app documents directory. Writes are coalesced (at most one write per 500 ms of changes; flush on app pause).
- R4. A save that fails to parse or has an unknown version is never overwritten: it is renamed to `save-corrupt-<ms>.json`, a new game starts, and a one-line notice says the old save could not be read.
- R5. "New game" (with a confirm dialog: "Start a new game? Your current career is lost.") replaces the save with a fresh world.
- R6. `SeasonState` schema 4 adds player season stats and the user club history (R14, R16); schema 1-3 saves load with empty stats and history.

### Club screen (menu item "Club", 4 tabs: Overview, Store, Season, History)
- R7. Overview: home shirt with the home GK shirt on the left, crest in the middle, away shirt with the away GK shirt on the right; below, a "Club details" panel with an edit (pencil) button.
- R8. Club details rows, in mockup order: Club level, Founded, Country, City, Stadium, Capacity, Coach, Fan club. Founded = date the save was created (dd/MM/yyyy). Stadium = "<club name> Stadium". Coach = coach name. Club level and Capacity have no system yet: label shown, value `-`.
- R9. Edit form (replaces the panel, X cancels, Confirm saves): Club name (trimmed, 3-24 characters, not equal to another club's name), Country (pick from a fixed list), Fan club (0-30 characters), City (0-24 characters). Confirm is disabled with the reason shown while the name is invalid. Renaming changes the name everywhere (table, home, match).
- R10. Store: three sections, "Shirts", "Crests", "GK shirts", each a grid of item cards; the items in use carry a check mark (shirts: 2, home and away; GK shirts: 2; crests: 1). All items are free and unlocked.
- R11. Tapping a shirt (or GK shirt) asks "Use as home" / "Use as away"; tapping a crest applies it. The change applies at once and shows everywhere the user's kit or crest is drawn. Item 0 of each list is the club's current generated look, so a new game looks as it does today.
- R12. The user's away shirt is drawn when the user club plays away; AI clubs keep their single generated kit.
- R13. Season tab (current season, user club): Won / Drawn / Lost counters; rows Goals scored, Goals conceded, Average attendance (`-`), Longest winning run, Longest unbeaten run, Biggest win (score, `-` if none), Most appearances, Top scorer, Top assists (`-`), Most goals in a match (player and count). Player rows show "Name (n)".
- R14. Player season stats are recorded for every player in every match: appearances (player is in `ratings`), goals (goal events), best goals in one match. Assists exist as a field that stays empty until the engine records them.
- R15. History tab: trophy row with five slots: League titles (count of seasons finished 1st) and four other cups shown with `-`; then the same counters and rows as R13 over all finished seasons plus the current one. Runs are the longest within one season; player rows use career totals while the player was at the user club (name kept after he leaves).
- R16. At season end (`nextSeason`), the user club's season summary (season, final position, W/D/L, GF/GA, runs, biggest win) is appended to the history and its players' season stats are added to career totals.

### Coach screen (menu item "Coach", one tab: Overview)
- R17. Header card: avatar placeholder (drawn silhouette, not editable), coach name with edit button, Nationality, Coach level (`-`), Career started (= save creation date).
- R18. Rows: Team strength (the same value and stars as the Squad header), Style (current tactics mentality), Form (last 5 results of the user club as W/D/L chips, `-` slots when fewer), Fan club, Stadium, Favourite formation (current formation), Association (`-`). No "favourite achievements" panel.
- R19. Edit (pencil): coach name (trimmed, 2-24 characters) and nationality from the same list as R9; X cancels, check saves.
- R20. A "New game" secondary button on the Coach screen runs R5.

### Navigation
- R21. The logo menu lists 7 items: Home, Squad, Training, Transfers, Table, Club, Coach. Item height 50 px and icon 22 px so 7 items fit a 360 px tall screen; text stays at least 13 px.

## Out of scope
- Assists, attendance, stadium capacity, club and coach levels, associations, other competitions, achievements (labels only, R8/R13/R15/R17/R18).
- Paid or locked store items; custom kit editor; flag images (country names only).
- Multiple save slots, cloud sync, saving on web (the web build is for development and starts fresh).
- Editing AI clubs; resuming a match playback after the app was killed (the round is already played and saved).

## Design

### Core (`core/`, pure Dart)
- `model/club_profile.dart`: `ClubProfile {fanClub, city, country, foundedMs, homeShirt, awayShirt, homeGk, awayGk, crest}` (ints are store item indexes; colors stay in the app) and `CoachProfile {name, country, careerStartMs}`; JSON both ways.
- `season/club_stats.dart`: `PlayerSeasonStats {apps, goals, bestMatchGoals, assists?}`; `ClubSeasonStats clubSeasonStats(SeasonState s, String clubId, Map<String,String> names)` computed from `results` and `playerStats` (W/D/L, GF/GA, runs, biggest win, leaders); `SeasonSummary` and `CareerStats` for history; all nullable fields mean "no system yet".
- `SeasonState` schema 4: `playerStats: Map<String, PlayerSeasonStats>`, `history: ClubHistory?` (summaries + career totals of the user club). `playRound` updates `playerStats` from each `MatchResult` (no RNG use, so match outcomes do not change). `nextSeason(seed, {String? historyClubId})` appends the summary and career totals, then clears `playerStats`.
- No new constants in `balance.json`: lengths (R9, R19) are UI validation and live in the app.

### App (`app/`)
- `game/save_store.dart`: `load()` / `write(String json)` on `path_provider` documents dir + `dart:io` (temp + rename, corrupt-file rename). Web and tests get an in-memory store passed to the controller.
- `GameController`: `toSaveJson()` / `GameController.fromSave(...)`; `clubProfile`, `coachProfile`, `updateClub(...)`, `updateCoach(...)`, `setShirt(slot, index)`, `setCrest(index)`, `newGame()`; `kitFor(clubId, {bool away = false})` and `crestFor(clubId)` replace direct `Kit.of` / `Crest` lookups in the 10 call sites. A listener in `main.dart` coalesces writes (R3); `AppLifecycleListener` flushes on pause.
- `ui/kit_store_catalog.dart`: the store lists (shirts as pattern + token colors, GK shirts, crest designs); item 0 = generated look.
- `screens/club/` (overview + edit panel, store tab, season tab, history tab sharing one stats table widget) and `screens/coach/coach_screen.dart`.
- New icons from game-icons.net (CC BY 3.0) for Club and Coach menu items, credited in `app/assets/icons/CREDITS.txt`; `nav_rail.dart` item sizes per R21.

### Data flow
User action → `GameController` mutates `state` / profiles → `notifyListeners()` → UI rebuilds and the save listener schedules a write → `save.json`. Launch: `main.dart` → `SaveStore.load()` → `fromSave` or a new game.

### Error handling and edge cases
- Corrupt or future-version save (R4); disk full or write error: keep playing, show a notice once, retry on the next change.
- Rename to a name another club uses, empty or whitespace name: Confirm disabled with reason.
- Player who left the club (sold, released) still appears in history by stored name.
- Season with no wins: Biggest win `-`; fewer than 5 matches: Form shows `-` slots.
- Same item chosen for home and away: allowed.

## Testing
- Core: `playerStats` after a round (apps, goals, best); `clubSeasonStats` runs and biggest win from hand-built results; `nextSeason` appends a summary and career totals and clears season stats; schema 4 round-trip; schema 3 save loads with empty stats; match outcomes unchanged by stat recording (same seed, same scores as before).
- App: save → `fromSave` round-trip equals (state, draft, tactics, profiles); corrupt file renamed and a new game starts; club edit validation and rename shown in Table; store pick applies (home/away) and survives a reload; away kit drawn when away; Club tabs show `-` for unknown rows; Coach screen rows; New game confirm; menu with 7 items fits 360 px.
- Screenshots to `docs/design/mockups/club-manager/app/`.

## Decisions
- Save: one JSON file with auto-save and a New game button (owner's choice). `path_provider` + atomic rename over `shared_preferences` (not meant for 136 KB+) and SQLite (overkill for one JSON document). Check the `path_provider` version against its docs at implementation.
- Unknown values: keep every mockup label and show `-`; each has a nullable field so a later system only fills the value (owner's choice). The "favourite achievements" panel is removed (owner's request).
- Store: items apply at once and are free (owner's choice); shirts ask home or away because two shirt slots share one list. Review later: yes.
- Navigation: Club and Coach both in the menu (owner's choice), menu items shrink to 50 px.
- New game button lives on the Coach screen ("start a new career"). Review later: yes.
- UI text in English like the existing screens; country names without flags (no flag assets; the font has no emoji).
- History runs are per season, not joined across seasons; leaders use career totals at the user club.

## Suggested phases (for the plan)
1. Core: player stats, club stats, history, schema 4.
2. App: save store, controller save/load, New game, kit and crest lookups.
3. App: Club screen (4 tabs) and Coach screen, menu items, icons.
4. Docs, screenshots, owner review.

## Unresolved questions
None blocking; the two "Review later" decisions above can be changed during review.

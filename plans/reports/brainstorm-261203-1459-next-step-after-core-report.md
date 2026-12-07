# Next step after the headless core

Output: decision report. Context: core done (world, match, season, CLI); docs and SRS written; user wants to control UI design.

## Findings
- `playRound` auto-picks lineup and tactics for every club, including the user's: no way to inject user choices or half-time changes yet.
- State is not serializable (no `toJson`), so saves and a Flutter state layer have nothing to hold.
- Finance, contracts, transfers and aging do not exist; the UI needs them only for later screens.
- Design work is human-paced (approve palette, mockups), so it should start early and run in parallel with code.

## Options
A. Design first, then everything else: clean, but the code sits idle and design is made without knowing data shapes.
B. More headless core first (finance, transfers, aging, saves), UI last: keeps momentum with the model, but the user's main concern (UI control) waits and API gaps surface late.
C. Vertical slice: small core additions, design only 3-4 screens, Flutter app that plays a season. Then finance/transfers as further slices.

## Recommendation: C
1. Small core plan (S): user overrides for lineup, tactics and half-time in `playRound`; `toJson/fromJson` for `SeasonState`.
2. Design track, human-led, in parallel: `ui-ux-pro-max` options, `/adf-design-system create`, mockups for Squad/Lineup, Tactics, Match, Table.
3. Flutter slice: `app/`, custom `ThemeData` from approved tokens, new game, lineup, play round, match events, table.
4. Then finance/contracts, transfers, aging, saves as separate plans.

## Risks
- Flutter's Dart must be >= 3.14 to use the core: check `flutter --version` first.
- The design-system skill has no Flutter export: a manual `app_theme.dart`.

## Unresolved
- Which screens belong in the first slice.
- Visual direction (user input needed).

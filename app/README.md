# cfm_app

Flutter UI for Classic Football Manager (landscape, offline). It only reads game state and calls `GameController` actions; all rules live in `../core`.

## Run

```bash
export PATH=$HOME/flutter/bin:$PATH
cd app
flutter pub get
flutter run -d chrome            # dev
flutter build web                # release build in build/web
flutter analyze && flutter test
```

## Structure

- `lib/game/`: `GameController` (state, lineup editing, chips and player care, training, money, auction, sign/sell/release, club and coach profiles, play round, next season, save and restore; wall clock injectable for tests), `GameScope`, `GameData` (loads `assets/data/balance.json`, `names.json`, `training.json`), `SaveStore` / `AutoSave` (saved game)
- `lib/theme/`: "Stadium Night" design tokens (mirror of `docs/design/design-system/tokens.json`, guarded by a test), text styles, theme
- `lib/ui/`: shared widgets (see `docs/design/design-system/component-catalog.md`)
- `lib/screens/`: `home`, `squad` (lineup, players, tactics), `training`, `transfers`, `club` (overview, store, season, history), `coach`, `match`, `result`, `table`
- `test/`: unit and widget tests; `test/web/` golden match vectors

## Saved game

The game saves itself to `save.json` in the app documents directory (Android: the app's private data folder) after every change and when the app goes to the background, and continues it on the next launch. A save that cannot be read is renamed `save-corrupt-<ms>.json` and a new game starts. The web build does not save.

## Assets

- `assets/fonts/`: Barlow Condensed (SIL OFL 1.1, `BarlowCondensed-OFL.txt`)
- `assets/icons/`: game-icons.net SVGs (CC BY 3.0, `CREDITS.txt`); the attribution must ship with any release (an in-app credits screen is still to do)
- `assets/data`: symlink to `../../data`, the same JSON the core uses

## Other checks

- Engine determinism on the web (the browser runner serves no assets, so the data comes in as defines):

  ```bash
  m(){ python3 -c "import json;print(json.dumps(json.load(open('../data/$1')),separators=(',',':')))"; }
  flutter test --platform chrome test/web "--dart-define=BALANCE=$(m balance.json)" "--dart-define=NAMES=$(m names.json)"
  ```
- Screenshots for design review (written to `docs/design/mockups/{core-loop,training,auction,club-manager}/app/`): `flutter test tool/screenshots.dart --update-goldens`

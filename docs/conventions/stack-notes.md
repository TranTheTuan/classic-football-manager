---
adf-template: .claude/templates/docs/conventions/stack-notes.md@9dafa832695939f5
description: This project's stack, the libraries chosen for each job, known pitfalls and commands; read before writing code against a library or platform
---

# Stack notes

Agents read the version of each library from the lockfile and check its APIs against that version's docs. This file holds what the docs cannot tell them: which libraries this project chose, how it uses them, and what went wrong before. Keep it short. Split a stack into its own `docs/conventions/<stack>.md` when its notes grow past a screen.

## Stack

- Core engine: pure Dart `cfm_core`, SDK ^3.14.2, versions in `core/pubspec.lock`; dev deps `test`, `lints`
- UI: Flutter 3.50.1 (Dart 3.14.0) app in `app/`, design-led; imports `package:material_ui/material_ui.dart` (`package:flutter/material.dart` is deprecated in this SDK). Core SDK constraint is `^3.14.0` to match Flutter's Dart.
- Flutter lives at `$HOME/flutter/bin` (not on PATH by default); run and test on Chrome (no Android SDK or Linux toolchain installed)

## Chosen libraries

- Fonts: Barlow Condensed static TTFs (500-800, OFL) in `app/assets/fonts`, declared per weight in `pubspec.yaml`; use `barlow()` in `app/lib/theme/app_theme.dart`. It has no `▾` or `✓` glyphs: use Material icons for those.
- Icons: `flutter_svg` renders game-icons.net SVGs from `app/assets/icons` (background square removed, tinted with `ColorFilter`); keep `CREDITS.txt` in sync when adding one.
- `BoxDecoration` cannot combine a `borderRadius` with a `Border` whose sides differ in color: draw bevel edges with a solid offset `BoxShadow` (`edgeShadow()` in `app_theme.dart`).
- Data: `data/*.json` is the only copy; `app/pubspec.yaml` declares `../data/...` as assets (works; served at `/data/` on web).
- Online: `supabase_flutter` 2.18.5 (Supabase, first network dependency), only through `app/lib/online/`. Without `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` defines the session is `disabled` and the game runs offline as before.
- Tests: `package:test`; lints: `package:lints/recommended`. No runtime dependencies.

## Pitfalls

- All colors and sizes in `app/lib` come from `app/lib/theme/tokens.dart`; a test guards it against `docs/design/design-system/tokens.json` and against raw color literals.
- `core` tests that read files (`dart:io`) cannot run with `-p chrome`; only `test/rng` does.
- Use the project `Rng`, never `dart:math` Random, so results match across platforms.
- `Balance.ints` and `integer` reject negative values; store signed modifiers as per-mille multipliers (for example 970).

## Online pitfalls

- `Supabase.initialize` takes `publishableKey`; `anonKey` is deprecated in 2.18.x. Never pass a service role key.
- The session is stored on the device by the package, so call `signInAnonymously()` only when `auth.currentSession` is null, otherwise every launch makes a new account.
- `rpc` returns the decoded JSON (`Map`); the friend functions answer `{error: code}` instead of throwing, which `SupabaseFriendsApi` maps to `FriendsFailure`.
- Google link and sign-in go through the browser and return to `redirectTo` (`authRedirect` in `app/lib/online/account_link.dart`): the app origin on the web, the deep link `io.cfm.app://login-callback` on Android (intent-filter in `AndroidManifest.xml`, `launchMode="singleTop"`; `supabase_flutter` reads the link through `app_links`). Both must be in Supabase Authentication, URL Configuration, Redirect URLs, or Supabase falls back to its Site URL (`localhost:3000` by default). Linking also needs Manual linking enabled. Other platforms have no account panel.
- Friend rules live in `supabase/migrations/`; run `supabase/local/run-tests.sh` after changing them.

## Commands

In `app/` (with `export PATH=$HOME/flutter/bin:$PATH`): `flutter pub get`, `flutter analyze`, `flutter test`, `flutter run -d chrome`, `flutter build web`. In `core/`: `dart pub get`, `dart analyze`, `dart test`, `dart run bin/sim.dart --seed 1 --seasons 3`, `dart run tool/match_stats.dart 2000`.

## Flutter app pitfalls (app/)

- `flutter test --platform chrome` cannot run tests that import `dart:io` and serves no assets; pass data as `--dart-define` (see `app/README.md`). Multi-line JSON in a define crashes the compiler, so minify it first.
- Widget tests render a boxy font unless `loadAppFonts()` (test/test_fonts.dart) is called; the screenshot tool also loads the MaterialIcons font from the Flutter cache.
- `Draggable` on the horizontally scrolling bench row needs `affinity: Axis.vertical`, otherwise horizontal drags never scroll.
- The bench is a lazy `ListView`: in tests only on-screen cards exist, so pick the card to drag from what is built.
- A repeating `Timer` (match playback) does not block `pumpAndSettle`; advance it with `tester.pump(Duration)` and dispose it with the screen.

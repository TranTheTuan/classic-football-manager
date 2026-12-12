---
adf-template: .claude/templates/docs/conventions/deployment/local.md@e6e7e7048323cbb3
description: How to set up, run and test this project on a developer machine
environment: local
last_verified: "2026-12-12"
---

# Local

## Prerequisites

- Flutter at `$HOME/flutter/bin` (3.50.1) and Dart SDK ^3.14; Chrome for `flutter run -d chrome`.
- Docker, for the database tests of the friends backend (`supabase/`).
- Supabase CLI (optional, `npx supabase`): runs the full local stack and `supabase test db`.

## Setup

`cd app && flutter pub get`; `cd core && dart pub get`. The app needs no secrets to run offline. To use the online features, pass the Supabase URL and publishable key with `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`; never commit them.

## Run and test

- App: `export PATH=$HOME/flutter/bin:$PATH; cd app; flutter run -d chrome`; tests `flutter test`, analysis `flutter analyze`.
- Core: `cd core; dart test`.
- Friends database (RLS, RPC): `supabase/local/run-tests.sh` starts a throwaway Postgres 17 with pgTAP in Docker, loads `supabase/migrations/*.sql` and runs `supabase/tests/*.test.sql`; it removes the container on exit and needs network for the pgTAP package (about a minute). With the CLI, `supabase test db` runs the same tests on the full stack.

- Online smoke test (real Supabase dev project, from `app/`): `flutter test tool/online_smoke.dart --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`. It needs anonymous sign-ins enabled (Authentication, Sign In / Providers) and the migrations pushed with `npx supabase db push --remote`. Each run leaves two throwaway anonymous users.

## Seed data

None. A new game generates its own world.

## Common problems

- The database tests need the Docker daemon running; "Cannot connect to the Docker daemon" means start it.
- `auth.users` rows in the tests carry only an id; the local script stubs `auth.uid()` (`supabase/local/auth-stub.sql`), which matches what Supabase provides.
- Google sign-in on a device: build `flutter build apk --debug` (or `flutter run` with the same `--dart-define`s), install it, then Link Google on the Coach screen. For the web run `flutter run -d chrome --web-port 9090` with the defines. Supabase Redirect URLs must list `http://localhost:9090` and `io.cfm.app://login-callback`.

---
phase: 02
title: "App online layer: session, API, snapshot, publishing"
status: completed
size: M
human_effort: 3-4h
dependencies: [01]
touches:
  - app/pubspec.yaml
  - app/lib/online/**
  - app/lib/game/auto_save.dart
  - app/lib/main.dart
  - app/test/online/**
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test
---

# Phase 02: App online layer

## Overview
Everything non-visual: the Supabase dependency, anonymous session, `FriendsApi`, snapshot builder and throttled publishing. Size M: first network code, kept behind interfaces.

## Requirements
Covers R1, R3, R4, R12, R13, R15.

## Architecture
- `OnlineSession`: initialises `supabase_flutter` from `--dart-define` URL and key; signs in anonymously when no session; exposes the friend code. Absent defines or no network leave it "offline", never an exception into the game.
- `FriendsApi` (abstract) with a Supabase implementation calling the plan.md RPCs and selects; a fake for tests. Error codes map to an enum.
- `ProfileSnapshot.fromGame(GameController)`: pure, `profileVersion: 1`, all R4 fields.
- `ProfilePublisher`: called after each auto-save, throttled to 60 s with an injected clock, failures swallowed and retried at the next save.
- Friend code helpers: normalise input, format for display (R3).

## Changes
- `app/pubspec.yaml` (modify): add `supabase_flutter` at the version the docs confirm.
- `app/lib/online/` (create): `online_session.dart`, `friends_api.dart`, `supabase_friends_api.dart`, `profile_snapshot.dart`, `profile_publisher.dart`, `friend_code.dart`; `app/test/online/fake_friends_api.dart` (test double reused by phase 03).
- `app/lib/game/auto_save.dart`, `app/lib/main.dart` (modify): hook the publisher and start the session.

## Implementation Steps
- [x] 1. Check `supabase_flutter` initialisation, anonymous sign-in and RPC APIs against the pinned version's docs; record pitfalls in `docs/conventions/stack-notes.md`.
- [x] 2. Friend code helpers and tests.
- [x] 3. `ProfileSnapshot` and tests.
- [x] 4. `FriendsApi`, Supabase implementation, fake.
- [x] 5. `OnlineSession` and `ProfilePublisher` with injected clock; wire into auto-save.

## Tests
- `app/test/online/`: code normalisation and display (R3); snapshot fields and XI order from a seeded game (R4); publisher throttle and retry-after-failure (R4, R13).

## Success Criteria
- [x] Analyze and tests pass (94); `flutter build web` compiles; with no defines the session is disabled and nothing connects. Checked against a real Supabase dev project with `app/tool/online_smoke.dart` (two anonymous accounts: codes, lookup, snapshot round trip, request, accept, friends, blocked friend-code edit, remove): all pass on 2026-12-12. Anonymous sign-ins had to be switched on in the dashboard first.

## Risk Assessment
Dependency may not support the web build as expected; verify `flutter build web`. Keys must come only from defines (R15).

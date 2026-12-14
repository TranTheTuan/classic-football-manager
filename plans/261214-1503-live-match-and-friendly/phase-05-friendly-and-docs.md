---
phase: 5
title: "Friendly vs a friend and docs"
status: in-review
size: M
human_effort: 3-4h
dependencies: [4]
touches:
  - app/lib/online/**
  - app/lib/game/game_controller.dart
  - app/lib/screens/friends/**
  - app/lib/screens/match/**
  - app/test/online/**
  - app/test/screens/friends_test.dart
  - docs/requirements/**
  - docs/architecture/**
acceptance:
  - cd app && $HOME/flutter/bin/flutter analyze
  - cd app && $HOME/flutter/bin/flutter test test/online test/screens
  - cd core && dart test
---

# Phase 5: Friendly vs a friend and docs

## Overview
Publish a full-squad match snapshot, start a friendly from the friend popup, and bring the docs up to date. Size M: no migration (the snapshot column and friend read access already exist), one additive snapshot object.

## Requirements
Covers R16 (friendly part), R17, R18, R19, R20.

## Architecture
- `app/lib/online/match_snapshot.dart` (create): `buildMatchSnapshot(GameController g)` returns `{matchVersion: 1, formation, xi: [ids], bench: [ids], tactics, players: [Player.toJson ...]}`; `parseMatchSnapshot(Map?)` returns a core `TeamSheet` plus the club view or null when missing, malformed, or `matchVersion` greater than 1. `buildProfileSnapshot` adds `'match': buildMatchSnapshot(g)` (the existing `profileVersion` is unchanged: the field is additive). `ProfilePublisher` needs no change: it uploads whatever the builder returns and skips unchanged JSON.
- Size guard: a test builds a 25-player squad and asserts `jsonEncode(snapshot)` is below 64 KB (the column check); if close, drop `morale` and the training fields from the player JSON in the match object.
- `ClubView` gets `matchSheet` (parsed lazily) so the popup can check availability.
- `GameController.startFriendly(PlayerCard friend)` builds the user's `TeamSheet` from the current lineup and tactics, calls `core.startFriendly` with a seed from `seed` and a friendly counter (kept in memory only), and creates a `LiveMatchController` with `friendly = true`. `finishMatch` is not called for friendlies: `finishFriendly()` just discards the live match.
- The match screen reads `friendly` from the controller: the "See result" button becomes "Back to friends" and pops; the opponent name, kit and crest come from the friend's `ClubView`; page 1 lists the friend's squad from the live `SideView` as for league matches.
- Popup: the `Invite to friendly` button (currently a stub in `club_comparison_popup.dart`) is enabled when the friend has a usable match snapshot and the user's lineup has no issues, otherwise disabled with a one-line reason below it.
- Docs (R20): `docs/requirements/usecases/match/uc-match-001-simulate-match.md` (live match, changes with Confirm, pauses), add `uc-match-002-friendly-match.md` if a second use case reads better; `docs/architecture/system-architecture.md` (live session, round split, friendly), `codebase-summary.md` (new files), `docs/requirements/prd.md` (scope: live match, friendly vs snapshot), `roadmap.md` (8b status), `srs.md` (FR ids for session, confirm rule and friendly, rows "Done" only when shipped). No `CHANGELOG.md` edit.

## Changes
- `app/lib/online/match_snapshot.dart` (create); `profile_snapshot.dart`, `club_view.dart` (modify).
- `app/lib/game/game_controller.dart` (modify): `startFriendly`, `finishFriendly`.
- `app/lib/screens/friends/club_comparison_popup.dart` (modify): enable the button.
- `app/lib/screens/match/match_screen.dart` (modify): friendly labels and exit.
- Tests: `app/test/online/match_snapshot_test.dart` (create), `app/test/screens/friends_test.dart` (extend).
- Docs listed above.

## Implementation Steps
- [x] 1. Write tests first (below).
- [x] 2. Match snapshot build and parse; add to the profile snapshot; size test.
- [x] 3. `startFriendly`; popup button; match screen labels.
- [x] 4. Update docs and run `node .claude/scripts/validate-docs.cjs docs`.

## Tests
- R17: round trip: a snapshot built from a game parses to a sheet whose lineup, tactics and players equal the source; missing or malformed `match`, or a newer `matchVersion`, parses to null; the size stays under 64 KB.
- R18: starting a friendly leaves `SeasonState`, cash, conditions, injuries and the table equal to before (compare `toJson`); the button is disabled without a snapshot and with an invalid lineup, with the reason shown.
- R19: the friend's side starts from the published formation and tactics and reacts at 60' and 75' (core test from phase 2 plus one app test).
- Friendly flow in a widget test with the fake friends API (`fake_friends_api.dart`): popup, start, play to full time, "Back to friends".
- If the friends migration tests are run: `supabase/local/run-tests.sh` needs no change (no schema change); skip unless a policy changed.

## Success Criteria
- [x] A friend's published squad can be played as an AI opponent and nothing in the career changes.
- [x] Docs describe the shipped behaviour; validate-docs reports no broken links.

## Risk Assessment
- Privacy: friends can read each other's full squad attributes; names are fictional, risk low; mention in `docs/architecture/system-architecture.md`.
- A stale or hand-edited snapshot: `parseMatchSnapshot` validates ids (XI and bench exist in `players`), the formation name (`Formation.byName`) and counts, returning null otherwise.
- Unknown: whether `Player.toJson` keeps the snapshot under 64 KB for large attribute sets; the size test decides.

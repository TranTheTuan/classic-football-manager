---
phase: 03
title: "Friends UI: button, screen, add dialog, comparison popup"
status: in-review
size: L
human_effort: 4-6h
dependencies: [02]
touches:
  - app/lib/screens/friends/**
  - app/lib/screens/home/home_screen.dart
  - app/lib/ui/screen_header.dart
  - app/test/screens/friends_test.dart
  - docs/design/design-system/component-catalog.md
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test
---

# Phase 03: Friends UI

## Overview
The three user-facing surfaces and the Home button, following the screenshots in `docs/design/mockups/friends/` and the project's design system (tokens only, `material_ui`, `AppDialog`, compact buttons).

## Requirements
Covers R6-R13.

## Architecture
- `FriendsScreen` reads from `FriendsApi`; states: loading, offline (Retry), empty, list. Pull to refresh.
- `AddFriendDialog` -> `lookup_code` -> `ClubComparisonPopup(relation)`; the popup's action button depends on relation (none: Add friend with confirm; sent: disabled "Request sent"; received: Accept; friend: Remove friend with confirm; friends also get a disabled-for-now "Invite to friendly" until the friendlies plan).
- Popup tabs reuse `TabPager`; Squad tab uses `FormationPitch` without drag.
- Badge count loads when Home opens (R12).

## Changes
- `app/lib/screens/friends/` (create): `friends_screen.dart`, `add_friend_dialog.dart`, `club_comparison_popup.dart`, `comparison_rows.dart`.
- `app/lib/screens/home/home_screen.dart`, `app/lib/ui/screen_header.dart` (modify): friends button with badge.
- `docs/design/design-system/component-catalog.md` (modify): new components.

## Implementation Steps
- [x] 1. Friends button and badge on Home.
- [x] 2. Friends screen with the four states, filter, requests section.
- [x] 3. Add-friend dialog with every R8 error.
- [x] 4. Comparison popup, both tabs, per-relation button, stale-snapshot note (R11).
- [x] 5. Screenshot the screens through `tool/screenshots.dart`; owner reviews the design.

## Tests
- `app/test/screens/friends_test.dart` with a fake `FriendsApi`: empty state, requests section and accept moving a row, filter, each R8 error, popup tabs and button per relation, offline state with Retry.

## Success Criteria
- [ ] Tests pass; screenshots match the reference layout and design principles; owner approves.

## Risk Assessment
Design review may need rounds (as with earlier screens); keep the popup rows data-driven so layout changes are cheap.

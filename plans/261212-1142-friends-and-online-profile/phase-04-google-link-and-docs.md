---
phase: 04
title: "Google link and docs"
status: in-review
size: S
human_effort: 2-3h
dependencies: [02]
touches:
  - app/lib/screens/coach/coach_screen.dart
  - app/lib/online/**
  - app/test/screens/coach_test.dart
  - docs/requirements/prd.md
  - docs/requirements/roadmap.md
  - docs/architecture/system-architecture.md
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test
---

# Phase 04: Google link and docs

## Overview
Account linking on the Coach screen and the documents that change direction. Size S, but needs an OAuth client set up with the owner.

## Requirements
Covers R2; updates PRD and roadmap for the online step.

## Architecture
`OnlineSession.linkGoogle()` and `signInWithGoogle()` over the pinned package's identity-linking API; a "already belongs to another player" result shows a message and keeps the current account. The Coach screen explains that without a link, clearing app data loses the account.

## Changes
- `app/lib/online/online_session.dart`, `app/lib/screens/coach/coach_screen.dart` (modify): link and restore actions.
- `docs/requirements/prd.md` (modify): move friends from out of scope; `roadmap.md` (modify): step 8 split; `system-architecture.md` (modify): backend section.

## Implementation Steps
- [ ] 1. Check identity linking and OAuth redirect docs for the pinned version; set up the Google OAuth client for web with the owner.
- [x] 2. Implement link and restore, including the conflict message.
- [x] 3. Coach screen UI and test with a fake session.
- [x] 4. Update PRD, roadmap, architecture.

## Tests
- `app/test/screens/coach_test.dart`: link button states, conflict message with a fake session.
- Manual: link on one browser, sign in on another, same code and friends.

## Success Criteria
- [ ] Tests pass; manual restore works; docs match the shipped behaviour.

## Risk Assessment
OAuth setup per platform is the unknown that can grow effort; web first.

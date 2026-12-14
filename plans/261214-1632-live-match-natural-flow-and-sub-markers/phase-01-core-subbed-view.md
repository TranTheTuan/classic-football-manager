---
phase: 1
title: "Engine view: subbed off and on"
status: completed
size: S
human_effort: 1h
dependencies: []
touches:
  - core/lib/src/match/match_session.dart
  - core/lib/src/match/side_view.dart
  - core/test/match/match_session_test.dart
acceptance:
  - cd core && dart analyze
  - cd core && dart test test/match
---

# Phase 1: Engine view: subbed off and on

## Overview
Expose who has been substituted so the app can keep the arrows after Confirm. Size S: two lists on `SideView`, bookkeeping in `_Team`, no RNG or event change.

## Requirements
Covers R4.

## Architecture
- `_Team` gets `leftPitch` (list of `Player`, order of leaving) and `cameOn` (set of ids). `_substitute` adds `out.player` to `leftPitch` and `inn.id` to `cameOn`. `_removeOrSub`'s no-replacement branch adds the player to `leftPitch` when `allowSub` is true (an injury); the sent-off branch keeps using `sentOff`.
- `SideView(…, subbedOff, subbedOn)`: `subbedOff` = `leftPitch`; `subbedOn` = ids in `cameOn` that are still on the pitch. `view()` builds both; `check()` builds the preview with the same rules (a `Sub` op adds to both, a swap changes neither).
- Golden vectors must stay identical: these lists are never read by the simulation.

## Changes
- `core/lib/src/match/side_view.dart` (modify): two new fields.
- `core/lib/src/match/match_session.dart` (modify): bookkeeping, `view`, `check`.
- `core/test/match/match_session_test.dart` (modify): tests below.

## Implementation Steps
- [x] 1. Write the tests first.
- [x] 2. Add the fields and the bookkeeping; run `dart test test/match` (golden and session vectors must pass).

## Tests
- R4: at kickoff both are empty; after a live `Sub(out, in)` `subbedOff` holds `out` and `subbedOn` holds `in`; the `check` preview of the same op shows the same without changing `view`.
- R4: a replacement who is then injured and replaced appears in `subbedOff` and no longer in `subbedOn`; an injury without a replacement (no subs left) appears in `subbedOff`; a straight red appears only in `sentOff`.
- R4: golden and `session_vectors.json` hashes unchanged.

## Success Criteria
- [x] New tests pass; golden vectors untouched.

## Risk Assessment
- A search for a seed with an injury and no sub left may need a loop over seeds (as the red-card test does); bound it and fail with a clear message.

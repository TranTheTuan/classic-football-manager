---
phase: 05
title: "Match playback and result"
status: completed
priority: P1
size: M
human_effort: 3-4h
dependencies:
  - 04
touches:
  - app/lib/screens/match/**
  - app/lib/screens/result/**
  - app/lib/ui/**
  - app/test/screens/match/**
  - app/test/screens/result/**
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test test/screens/match test/screens/result
---

# Phase 05: Match playback and result

## Overview
Replay the user's match event list as a live feed, then show the result. Size M.

## Requirements
Covers R13, R14, R15, part of R19.

## Architecture
- Route `/match` reads `controller.userMatch` (set by `playRound` in phase 02).
- `MatchPlayback` (small class, testable without widgets): given the events and a speed, exposes `visibleEvents` for a virtual minute clock. A `Timer.periodic` advances the clock so 90 plus stoppage minutes take about 20 seconds; `skipToEnd()` jumps to the last event. Pure function `eventsUpTo(events, minute)` is the core of it.
- Score shown in the header is derived from visible goal events (not the final score) so it grows with the feed.
- `describeEvent(MatchEvent, Map<String,String> playerNames, Map<Side,String> clubNames) -> EventLine(icon, title, subtitle)` in `app/lib/screens/match/event_text.dart`: one mapping for all `textKey`s listed in R14. Unknown keys fall back to the key text (never throw).
- Layout per `match.html`: left (score header, pitch with both teams' dots using `FormationPitch` and the lineups from the `PlayedMatch`, status line, Skip button), right (key moments, newest on top, goal rows highlighted yellow, See result button shown at full time).
- Result per `result.html` from `MatchResult.stats`, `ratings`, and `controller.lastRound` for the other results (club names from the state).
- Notable events only in the feed: show chance (big only), goal, save is hidden, shot is hidden, foul hidden, yellow, red, injury, substitution, halftime, fulltime; the full list stays available in the result data. (Shots and saves would flood the feed.)

## Changes
- `app/lib/screens/match/match_screen.dart`, `match_playback.dart`, `event_text.dart`, `app/lib/screens/result/result_screen.dart` (create).
- `app/lib/ui/event_tile.dart`, `score_header.dart` (create).

## Implementation Steps
- [x] 1. `eventsUpTo` and `MatchPlayback` with tests.
- [x] 2. `describeEvent` for every event type.
- [x] 3. Match screen with timer, skip, See result.
- [x] 4. Result screen and navigation (Continue goes Home, View table goes Table).
- [x] 5. Widget tests; Chrome check.

## Tests
- `eventsUpTo`: at minute 0 only kickoff; at minute 45 includes halftime; at the end equals all events; monotonic.
- `describeEvent`: each event type yields non-empty text using real names; unknown key does not throw.
- Header score at a given minute equals goals so far; final equals `MatchResult` score.
- Widget: pump time with `tester.pump(Duration)`: feed grows, Skip shows everything, See result appears at full time and opens Result.
- Result: possession and shots match `MatchStats`; xG equals `xgMilli / 1000` to one decimal; player of the match is the user club's top rating; other results list 7 matches.

## Success Criteria
- [x] Acceptance commands pass.
- [x] Full path in Chrome: Home, Play round, feed, See result, Continue.

## Risk Assessment
Timer-driven UI needs fake time in tests (`tester.pump`). Dispose the timer when leaving the screen. No engine change: the feed only reads events.

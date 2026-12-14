# Product Requirements: Classic Football Manager

**Last Updated**: 2026-12-03
**Source**: `plans/261202-2342-core-engine-headless/reports/brainstorm-spec.md`

## Problem

Mobile football managers such as Top Eleven are built around monetization (gacha, paywalls, timers), which dilutes the core fun: squad, tactics and transfers. Football fans who want depth and fairness have no classic alternative.

## Goal

A classic manager game with the core loop only, no pay-to-win and no money-extraction mini-games. Offline single player first; online leagues later.

## Users

Football fans who want depth and fairness; solo offline play first.

## MVP scope (offline, versus AI)

New game with a generated world (one 16-club league), players with attributes, condition, morale, injuries and contracts, squad and formation, tactics, simulated matches with text events and reports, seasons with fixtures and table, finance with a wage budget, transfers against AI clubs, player aging and regens, a saved game that continues on the next launch (one auto-saved slot; a career stays with its club). Player care and training: chips heal injuries, lift morale and restore condition; training sessions spend condition to raise skills. Club cash (start money plus round prizes), timed player auctions against AI managers, and selling or releasing players. Friends (online): an anonymous account with a friend code, friend requests by code, a friend list and a club comparison (overview and squad), with an optional Google link to keep the account across devices; the career itself stays offline. Live matches: the player's match runs minute by minute (about 4 minutes), with an Opponent page, a two-sided Live page, and Lineup and Tactics pages where changes apply only after Confirm; friendlies play a friend's published squad against the AI. Club identity (name, country, city, fan club, chosen shirts and crest from a free store), a Club screen with season and all-time statistics, and a Coach screen.

Requirement detail: [srs.md](srs.md).

## Out of scope (v1)

Online leagues, real-time PvP matches, gifts, chat, token bids in auctions, paid or locked store items, multiple save slots, cloud saves, 2D match view, exercise unlocks and training rewards, youth academy, scouting, facilities, any real-money feature, real names or logos.

## Success criteria

- Ten consecutive seasons without a crash or invalid state.
- A match simulates in under 100 ms on a mid-range phone.
- A stronger or better-tactics team wins significantly more often.
- A new player can start, set a lineup, play a round and make a transfer within five minutes.
- Zero monetization hooks in the codebase.

## Open decisions

- Engine language for the online phase (Go port from Dart golden vectors) is deferred; offline MVP uses Dart only.
- UI look and feel is design-led: design system and mockups are approved by the owner before Flutter screens are built.

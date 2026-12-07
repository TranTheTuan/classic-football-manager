---
adf-template: .claude/templates/docs/conventions/agent-rules.md@78bf9a6fe096bb17
description: This project's own rules for every AI agent; ADF's shared rules are in the ADF block of AGENTS.md
---

# Agent rules

ADF's rules for every agent (safety, git, workflow, plans and reports, estimates) are in the ADF block of `AGENTS.md` at the repo root. The installer refreshes that block, so do not copy them here. This file holds what is specific to this project.

## Project rules

- `core/lib/` has no `dart:io`, no Flutter, no `dart:math` Random; outcome-affecting math is integer-only. Dart files use snake_case names (Dart lint).

## Commands

- Dart SDK is at `~/dart-sdk/bin` (add to PATH). In `core/`: `dart pub get`, `dart analyze`, `dart test`, `dart run bin/sim.dart --seed 1 --seasons 3`.

## Never

<!-- Things an agent must not do in this project, for example: "edit generated files under dist/". -->

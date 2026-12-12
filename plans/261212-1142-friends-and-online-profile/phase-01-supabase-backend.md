---
phase: 01
title: "Supabase schema, RLS, RPC and tests"
status: completed
size: M
human_effort: 3-5h
dependencies: []
touches:
  - supabase/**
  - docs/conventions/deployment.md
  - docs/conventions/deployment/
  - .gitignore
acceptance:
  - supabase/local/run-tests.sh
---

# Phase 01: Supabase schema, RLS, RPC and tests

## Overview
The database side of friends: tables, row level security, RPC functions and their tests. Size M: one migration set, but RLS needs care.

## Requirements
Covers R3, R5, R9, R14, R15. Tables, RPC names and error codes are in plan.md "Shared contract".

## Architecture
- Friend code: generated in a trigger from the R3 alphabet with `gen_random_bytes`, retried on a unique violation.
- RLS: `profiles` select for owner and for friends (via `friendships`); update only own row and only `snapshot`, `updated_at` (column privileges or a `before update` guard). `friend_requests` select for sender and receiver, no direct insert/update/delete. `friendships` select for members, no direct writes.
- RPCs lock rows in a fixed order to make a simultaneous mutual request become one friendship, never two rows.

## Changes
- `supabase/config.toml` (create): local project config, anonymous sign-in enabled.
- `supabase/local/run-tests.sh`, `supabase/local/auth-stub.sql` (create): run the tests on a throwaway Postgres in Docker.
- `supabase/migrations/<ts>_friends.sql` (create): tables, trigger, RLS, RPC functions.
- `supabase/tests/friends.test.sql` (create): pgTAP tests.
- `docs/conventions/deployment.md`, `docs/conventions/deployment/local.md` (modify): secrets, migrations and local test commands; staging and production stay unfilled until those Supabase projects exist.

## Implementation Steps
- [x] 1. Check Supabase CLI, anonymous auth and RLS docs for the current version (`stack-docs.md`).
- [x] 2. Write the migration: tables, constraints, code trigger.
- [x] 3. Write RLS policies and column limits.
- [x] 4. Write the RPC functions with every error code and the R14 limits.
- [x] 5. Write pgTAP tests, run `supabase test db`.
- [x] 6. Write the deployment doc; no secrets in the repo.

## Tests
- A stranger cannot select or update another profile; `lookup_code` still returns it (R5).
- Code format and uniqueness (R3); each error code of `send_request`; mutual requests give one friendship; accept, decline, cancel, remove are mutual (R9); limits at 100 and 50 (R14).

## Success Criteria
- [x] 45 pgTAP assertions pass through `supabase/local/run-tests.sh`; no service key committed. `supabase test db` itself was not run (no Supabase CLI here).

## Risk Assessment
Docker is needed for local tests. A weak RLS policy leaks profiles: the stranger tests guard it.

---
title: "Friends and online club profile"
status: in-progress
priority: high
blockedBy: []
sources:
  - "spec: file:plans/reports/brainstorm-feature-spec-261212-1134-friends-and-online-profile-report.md"
  - "design: file:docs/design/mockups/friends/"
authoritative: "spec: file:plans/reports/brainstorm-feature-spec-261212-1134-friends-and-online-profile-report.md"
---

# Friends and online club profile

First multiplayer step: anonymous accounts on Supabase, a published club snapshot, friend codes, requests, a friend list and a club comparison popup. The career game stays offline and local. Friendlies, gifts and online leagues are later plans.

Risk verdict: CAUTION. First backend, first network dependency, personal data (club snapshot visible to others), auth and RLS. Audit the schema and RLS before building if the owner wants a second look.

## Requirements
Identity
- R1. First launch with network signs in anonymously to Supabase; the account and its friend code persist across restarts on that device. No sign-up screen.
- R2. "Link Google account" on the Coach screen links the anonymous account to Google; signing in with Google on another device restores account, code and friends. If the Google account already belongs to another player, show a message and change nothing.
- R3. Friend code: 10 chars from `23456789ABCDEFGHJKMNPQRSTUVWXYZ`, generated once per account by the server, unique; displayed `XXXX-XXXX-XX`, stored without dashes; input is case-insensitive and ignores spaces and dashes.

Published profile
- R4. After each auto-save (at most once per 60 s) and on launch, the app publishes a snapshot (JSON, `profileVersion: 1`): coach name and nationality; club name, country, city, founded date, stadium, capacity, fan club, crest, home/away/GK shirts; cash; squad value; strength and stars; last 5 form; average age; season and league position; last season finish and trophies; starting XI with formation (per player: slot position, name, positions, age, quality).
- R5. Only the owner writes their profile. It is readable by the owner, their friends, and through exact-code lookup (same snapshot).

Friends
- R6. Home header gets a two-person friends button with a badge of pending incoming requests; it opens the Friends screen.
- R7. Friends screen: "Your code" with copy button, "Add friend" button, name filter over the list, incoming requests (Accept/Decline) when any, friends numbered 1..n sorted by coach name (crest, coach name, club name, cash). Empty state explains how to add a friend.
- R8. "Add friend" dialog: enter code, paste button, Send. A valid code of another player opens the comparison popup with an "Add friend" button instead of "Invite to friendly"; confirming sends a request. Errors: unknown code, own code, already friends, request already pending (if they already asked you, offer Accept).
- R9. Accept makes both friends at once; decline deletes the request silently; a sender can cancel; a friend can be removed from the popup after a confirm dialog, mutually.
- R10. Comparison popup (from a friend row or code lookup): header with their crest, club name and action (Add friend / Request sent / Remove friend); two cards (mine left, theirs right: crest, home and GK shirt, coach name); tabs Overview and Squad. Overview rows: Nationality, City, Current club, Stars, Strength, Form, Average age, League position, Founded, Cash, Stadium, Capacity, Fan club, Squad value, Last season; labels centred, mine left, theirs right, missing = "-". Squad: their XI table (position, name, positions, age, quality) and a small pitch with formation dots.
- R11. Popup shows "updated N days ago" when the snapshot is older than 24 h.
- R12. Pending requests load when Home opens and when the Friends screen opens or is pulled to refresh; no push or realtime.

Offline and limits
- R13. Offline: career game unchanged; friends button visible; Friends screen shows "Needs an internet connection" with Retry; publishing retries on the next auto-save.
- R14. At most 100 friends and 50 outgoing pending requests per player; the server refuses beyond that.
- R15. Only the Supabase URL and publishable key ship in the app via `--dart-define`; RLS on every table; no service key in the app or repo.
- R16. Google link and sign-in work both on the web (the app's own origin, for development) and on Android (deep link `io.cfm.app://login-callback`, the real target). Each platform passes its own `redirectTo`; the same `AccountLink` code serves both. Where neither exists (Linux desktop) the account panel is hidden.

## Shared contract
Tables (migrations in `supabase/migrations/`): `profiles(user_id pk, friend_code unique, snapshot jsonb, updated_at)`; `friend_requests(id, from_user, to_user, created_at, unique(from_user,to_user))`; `friendships(user_a, user_b, created_at, pk(user_a,user_b), check user_a < user_b)`. A trigger on `auth.users` insert creates the profile and code.

RPC (`security definer`, check `auth.uid()`), each returns `{ok: true, ...}` or `{error: <code>}`:
- `lookup_code(code)` -> `{user_id, snapshot, relation}` where relation is `none | friend | sent | received`
- `send_request(code)`, `respond_request(id, accept)`, `cancel_request(id)`, `remove_friend(user_id)`
- Error codes: `unknown_code`, `own_code`, `already_friends`, `already_pending`, `their_list_full`, `my_list_full`, `too_many_requests`, `not_found`.
Reads of profiles and friends go through RLS selects; the app writes only `snapshot` and `updated_at` of its own profile.

## Decisions
### Supabase with anonymous auth, Google link later
- Chosen: Supabase (Postgres, RLS, RPC); anonymous sign-in then identity link. Owner's choice.
- Alternatives: Firebase; own Go server.
- Why: fastest, relational data fits friends, Postgres carries over to a Go server later.
- Review later: no

### Friends only this round
- Chosen: friendlies, gifts, leagues are separate later plans (owner's choice).
- Alternatives: friends plus friendlies, or everything including chip gifts.
- Why: friends is the base the rest needs; gifts need an anti-cheat decision of their own.
- Review later: no

### Server logic in RPC functions, not in the app
- Chosen: all friend rules (R8, R9, R14) in `security definer` SQL functions; the app only calls them.
- Alternatives: direct table writes guarded by RLS alone.
- Why: rules like "mutual request becomes friendship" need atomic multi-row changes that RLS cannot express.
- Review later: no

### Refresh on screen open, no realtime
- Chosen: R12 (fetch on screen open).
- Alternatives: Supabase realtime subscription, push notifications.
- Why: simplest; requests are rare.
- Review later: yes

### Limits 100 friends / 50 pending
- Chosen: R14 (100 friends, 50 pending).
- Alternatives: no limits.
- Why: bounds abuse and table growth cheaply.
- Review later: yes

### Tests of the database
- Chosen: pgTAP files in `supabase/tests/`, run by `supabase/local/run-tests.sh` (throwaway Postgres 17 in Docker with a minimal `auth` stub) and by `supabase test db` on the full stack; app tests use a fake `FriendsApi`.
- Alternatives: test only through the app against a live project.
- Why: RLS and RPC rules are the security boundary and need fast repeatable tests.
- Review later: no

### Receivers can read the requester's profile
- Chosen: the `profiles` select policy also lets the receiver of a pending request read the sender's profile, so the request list (R7) can show who asks. Not in the spec's R5 wording; nothing else is widened.
- Alternatives: return name and club from an RPC.
- Why: smaller than another RPC and one policy line covers it.
- Review later: no

### Publishing without a trailing timer
- Chosen: the publisher runs after saves and on launch and skips calls inside the 60 s window; a change made in the last minute before the player stops playing is published at the next save. Defines are `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`.
- Alternatives: a timer that publishes the last change when the window ends.
- Why: simpler and no wall-clock timer to test; the cost is a friend seeing a slightly older club.
- Review later: yes

### One AccountLink, redirect chosen by platform
- Chosen: `redirectTo` is `Uri.base.origin` on the web, `io.cfm.app://login-callback` on Android; `supabase_flutter` completes the sign-in from the deep link (it already depends on `app_links`). Panel hidden on other platforms. Owner's choice of scheme.
- Alternatives: native Google sign-in (`google_sign_in` + `signInWithIdToken`), which needs per-platform client IDs and SHA-1 setup and a second code path.
- Why: no new dependency or Google Cloud change; the browser flow Supabase already ran on web works the same on Android.
- Review later: yes

## Out of scope
- Friendlies, gifts, chat, online leagues, push notifications, Facebook invites, player levels, association row.
- Searching by name (only exact code; the name field filters the friend list).
- Moving the career save to the server.

## Phases
| Phase | Name | Status |
|---|---|---|
| 01 | Supabase schema, RLS, RPC and tests | completed |
| 02 | App online layer: session, API, snapshot, publishing | completed |
| 03 | Friends UI: button, screen, add dialog, comparison popup | in-review |
| 04 | Google link and docs | in-review |
| 05 | Google sign-in on Android (deep link) | in-review |

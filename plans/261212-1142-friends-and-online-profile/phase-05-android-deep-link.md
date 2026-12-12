---
phase: 05
title: "Google sign-in on Android (deep link)"
status: in-review
size: S
human_effort: 1-2h
dependencies: [04]
touches:
  - app/lib/online/account_link.dart
  - app/android/app/src/main/AndroidManifest.xml
  - app/test/online/account_redirect_test.dart
  - docs/conventions/stack-notes.md
  - docs/conventions/deployment/local.md
acceptance:
  - cd app && flutter analyze
  - cd app && flutter test
  - cd app && flutter build apk --debug
---

# Phase 05: Google sign-in on Android (deep link)

## Overview
Link and Sign in with Google from an installed APK, using the deep link `io.cfm.app://login-callback`; the web flow from phase 04 stays for development. Size S: one function and one manifest entry, but only a real device proves it.

## Requirements
Covers R16.

## Architecture
After Google, Supabase redirects to `redirectTo`. On the web that is the app's origin. On Android it is a custom scheme URL: an `intent-filter` on `MainActivity` (already `launchMode="singleTop"`, so the link reaches the running app instead of starting a second one) opens the app, and `supabase_flutter` reads the incoming link through `app_links` and finishes the sign-in. No Google Cloud change: Google still calls Supabase's own callback.

`account_link.dart` gets one pure function, `authRedirect({required bool web, required String origin, required TargetPlatform platform})`, returning the origin on web, `io.cfm.app://login-callback` on Android and null elsewhere, and a `supportsAccountLink` flag from the same inputs. `openAccountLink` uses them; `main.dart` passes no account link when it is false (panel hidden).

## Changes
- `app/lib/online/account_link.dart` (modify): `authRedirect`, replace the web-only `_backHere`; both `linkIdentity` and `signInWithOAuth` use it.
- `app/lib/main.dart` (modify): no account link where the platform is unsupported.
- `app/android/app/src/main/AndroidManifest.xml` (modify): second `intent-filter` on `MainActivity` with action VIEW, categories DEFAULT and BROWSABLE, data scheme `io.cfm.app` host `login-callback`.
- `app/test/online/account_redirect_test.dart` (create).
- `docs/conventions/stack-notes.md`, `docs/conventions/deployment/local.md` (modify): the redirect URLs to allow in Supabase (`http://localhost:<port>` and `io.cfm.app://login-callback`), the scheme, and the APK test steps.

## Implementation Steps
- [x] 1. Check the pinned `supabase_flutter` docs for the deep link setup on Android (intent-filter, any `AndroidManifest` flags) and note the result in `stack-notes.md`.
- [x] 2. Write `authRedirect` and the test; use it in `AccountLink`.
- [x] 3. Add the intent-filter; keep the existing launcher filter and `singleTop`.
- [x] 4. Hide the account panel on platforms without a redirect.
- [ ] 5. Owner adds `io.cfm.app://login-callback` to Supabase Redirect URLs, builds and installs the APK, and runs the manual check below.
- [x] 6. Update docs.

## Tests
- `app/test/online/account_redirect_test.dart`: web gives the origin; Android gives `io.cfm.app://login-callback`; Linux gives null and unsupported.
- Manual on a device: Link Google, panel shows linked; clear data, Sign in with Google, same friend code and friends. A Google account that belongs to another player shows the conflict message. The app returns to the foreground and does not open twice.

## Success Criteria
- [x] Analyze, tests and `flutter build apk --debug` pass.
- [ ] Manual device check passes; web flow still works.

## Risk Assessment
The conflict error may not arrive through the auth stream after a deep link, as in phase 04 (unverified there too); fix once the real behaviour is seen. Some Android browsers or in-app webviews swallow custom schemes; use the system browser. The redirect must be in Supabase Redirect URLs exactly, or Supabase falls back to Site URL.

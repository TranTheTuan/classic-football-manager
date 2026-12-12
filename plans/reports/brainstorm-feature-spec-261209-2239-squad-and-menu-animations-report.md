---
type: feature-spec
topic: Squad lineup and navigation menu animations
date: 2026-12-09
status: awaiting owner review
---

# Feature spec: smoother motion for player swaps and the menu

## Problem
Every change in the app is instant: the menu pops in and out (`transitionDuration: Duration.zero`, `app/lib/ui/nav_rail.dart`), and in the Squad lineup a swap redraws at once, so players jump between slots (`app/lib/screens/squad/lineup_tab.dart`). The owner finds it stiff compared with the reference app. The two reference recordings in `docs/design/mockups/animation/` were not viewed (no frame tool allowed); the owner chose to build the proposal below and tune it after seeing the real build.

## User stories
- As a manager, when I open the menu I see it slide in, so it feels attached to the screen edge.
- As a manager, when I swap two players on the pitch, I see the other player move to the freed slot, so I understand what changed.
- As a manager, when I bring a substitute on, the player going off visibly leaves the pitch and appears on the bench.
- As a manager, when a swap is not allowed, the player I dragged visibly refuses, not just a text message.

## Requirements
- R1. Motion tokens: `motion.duration.fast` 180 ms, `motion.duration.base` 250 ms; curves ease-out-cubic for entering and moving, ease-in-cubic for leaving. They live in `docs/design/design-system/tokens.json` and are mirrored in `T` (`tokens.dart`) and checked by `tokens_test.dart`, like the other tokens.
- R2. Menu open: the rail slides in from the left edge over `base` with ease-out; the barrier fades in over the same time. Close (tap outside, or pick an item): slides out to the left over `fast` with ease-in.
- R3. Menu items appear one after another: each fades in and moves 12 px from the left, starting 30 ms after the previous one, all done within the open duration.
- R4. Pitch to pitch swap: the displaced player slides from its slot to the dragged player's old slot over `base`. The dragged player lands where it was dropped without a second movement.
- R5. Bench to pitch: the incoming player lands where it was dropped; the player going off fades and shrinks out at the slot (`fast`), and its bench card fades and scales in (`base`).
- R6. Pitch to bench (drop a starter on a bench card): the same as R5 from the other side.
- R7. Rejected drop: the dragged player's slot (or bench card) shakes sideways (3 quick moves, about 300 ms total) and the existing SnackBar still shows.
- R8. Drag feedback stays as it is (lifted marker at 1.15x, faded marker left behind, gold ring on the target).
- R9. When the system asks for reduced motion (`MediaQuery.disableAnimationsOf`), all of R2-R7 happen instantly.
- R10. No new package; Flutter's own animation widgets only.

## Out of scope
- Screen-to-screen route transitions (still instant).
- Match playback, result screen, dialogs (dialogs already use Flutter's default fade).
- Tab paging (already animated by `PageView`).
- Copying the reference app's exact timings; tuned after the owner sees the build.

## Design
- Tokens: `T.motionFast`, `T.motionBase` (`Duration`), `T.easeIn`, `T.easeOut` (`Curve`) next to the other tokens; a helper `motion(context, d)` returns `Duration.zero` when reduced motion is on.
- Menu (`nav_rail.dart`): `showGeneralDialog` gets `transitionDuration: T.motionBase` and a `transitionBuilder` with a `SlideTransition` from `Offset(-1, 0)` (curve ease-out, reverse curve ease-in). `NavRail` takes the route `Animation<double>` and wraps each item in `FadeTransition` + a 12 px slide on an `Interval` staggered by index (R3). Flutter's `showGeneralDialog` uses one duration for both directions; the reverse feels shorter because of the ease-in curve, which is accepted instead of a custom route.
- Pitch (`formation_pitch.dart`): each starter is a `Positioned` keyed by player id instead of by slot index, wrapped in `AnimatedPositioned` with `T.motionBase`. A swap then moves the same keyed child to a new slot and Flutter animates it (R4). The lineup tab remembers the id of the player just dropped and gives that child duration zero on that one rebuild (no second movement).
- Bench and on/off (`lineup_tab.dart`): the pitch slot and the bench card use `AnimatedSwitcher` keyed by player id with fade + scale transitions (R5, R6).
- Reject (R7): a small `Shake` widget (one `AnimationController`, sideways offset sequence) wraps each slot and bench card; the reject handler triggers it for the source by key.

## Error handling and edge cases
- Drop on the player's own slot: already refused by `onWillAcceptWithDetails`, no animation.
- Drop while a previous swap is still animating: the `AnimatedPositioned` restarts from its current spot; no queueing.
- Formation change while animating: slots move to new positions with the same animation; acceptable.
- Leaving the screen mid-animation: controllers are disposed with their widgets.

## Testing
- `test/ui/motion_test.dart`: menu after `pump(T.motionBase ~/ 2)` is partly on screen (rail x < 0); after `pumpAndSettle` it is at x 0; with `disableAnimations: true` it is at x 0 after one `pump()`.
- `test/screens/squad_test.dart`: after a pitch swap, halfway through `T.motionBase` the displaced player's marker is between the two slots; after settle it is at the old slot of the dragged one. Rejected drop: the source marker's x changes during the shake and returns to the start.
- Existing helper `goTab` in `test/test_fonts.dart` taps the menu item after `pump()`; it must `pumpAndSettle()` after opening the menu.
- `tokens_test.dart` covers the new motion tokens.
- Screenshots (`tool/screenshots.dart`) are taken after settling, so goldens do not change.

## Risks
- Re-keying pitch children by player id changes how `DragTarget` state is kept per slot; the gold highlight must still follow the slot, not the player. Covered by the squad tests.
- `AnimatedSwitcher` on the bench row inside a horizontal list may shift cards while they animate; keep its size fixed (card width) during the transition.

## Size
M: four files changed, tokens and two test files; no core or data change.

## Unresolved questions
- Exact timings and the swap style of the reference app (unseen); tune after the owner's review of the build.

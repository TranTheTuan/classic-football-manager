---
title: "Squad lineup and menu animations"
status: in-review
priority: medium
sources:
  - "spec: file:plans/reports/brainstorm-feature-spec-261209-2239-squad-and-menu-animations-report.md"
  - "design: file:docs/design/mockups/animation/"
authoritative: "spec: file:plans/reports/brainstorm-feature-spec-261209-2239-squad-and-menu-animations-report.md"
---

# Squad lineup and menu animations

Today the app changes instantly: the navigation menu pops in and out, and in the Squad lineup a swap redraws so players jump between slots. This plan adds smooth motion to the menu and to player swaps, using only Flutter's own animation widgets. The reference recordings in `docs/design/mockups/animation/` were not viewed; timings are the spec's proposal and get tuned after the owner sees the build.

Risk verdict: GO. UI only; no core, data or save change.

## Requirements
Motion tokens
- R1. Three durations: `fast` = 180 ms, `base` = 250 ms, `slow` = 420 ms (lineup swaps, added after the owner's review). Two curves: `easeOut` = `Curves.easeOutCubic` (entering, moving), `easeIn` = `Curves.easeInCubic` (leaving). Stored in `docs/design/design-system/tokens.json` under `motion` (`motion.duration.fast`, `.base`, `.slow` as `"180ms"`, `"250ms"`, `"420ms"`; `motion.curve.ease-out`, `motion.curve.ease-in` as cubic-bezier arrays `[0.215, 0.61, 0.355, 1]` and `[0.55, 0.055, 0.675, 0.19]`), mirrored in `T` as `T.motionFast`, `T.motionBase`, `T.motionSlow`, `T.easeOut`, `T.easeIn`, and checked by `app/test/theme/tokens_test.dart`.
- R2. Reduced motion: when `MediaQuery.disableAnimationsOf(context)` is true, every animation in R3-R8 takes zero time.

Menu
- R3. Opening: the rail slides in from the left edge (from `Offset(-1, 0)` to `Offset.zero`) over `base` with `easeOut`; the barrier (`T.stadiumNight` at 70%, as today) fades in over the same time. Closing (tap outside or pick an item) plays it backwards with `easeIn`.
- R4. Items appear one after another: item `i` (0 = Home) fades from 0 to 1 and moves from 12 px left to its place, over the interval starting at `i * 30 ms` and ending at `i * 30 ms + 70 ms`, measured on the `base` opening (7 items end by 250 ms).

Lineup
- R5. Pitch to pitch swap (drag a starter onto another starter): the dragged player glides from where it was let go to its new slot, and the displaced player glides from its slot to the dragged player's old slot, both over `slow` with `easeOut`. When they land, a gold ring (56 px, 3 px border) grows from 0.8x to 1.3x and fades out over 380 ms around both: the swap worked.
- R6. Bench to pitch (drag a bench player onto a starter): the incoming player glides from where it was let go to the slot over `slow`, then gets the landing ring; the bench card where the starter goes fades and scales in from 0.8 to 1.0 over `base`.
- R7. Pitch to bench (drag a starter onto a bench card): the bench player glides from that bench card to the slot over `slow`, then gets the landing ring; the starter appears in the bench card fading and scaling in over `base`.
- R8. Rejected drop (any swap that returns a `LineupIssue`): the source (dragged slot or bench card) shakes sideways with offsets 0, -6, 6, -4, 4, 0 px over 300 ms; the existing SnackBar still shows.
- R9. Drag feedback stays as today: lifted marker at 1.15x scale, a 0.3-opacity marker left behind, gold ring on the hovered target.
- R10. No new package dependency.

## Decisions
### Menu animation through showGeneralDialog
- Chosen: keep `showGeneralDialog`, set `transitionDuration: T.motionBase` (or zero under R2) and a `transitionBuilder` with `SlideTransition`; pass the route animation to `NavRail` for the stagger.
- Alternatives: a custom `PopupRoute` with separate reverse duration.
- Why: one widget, smallest diff; `showGeneralDialog` has one duration for both ways, and the `easeIn` reverse curve makes closing feel quicker, which is enough. Revisit if closing feels slow when the owner tries it.
- Review later: yes

### Swap motion by keying starters by player id
- Chosen: in `FormationPitch` each starter is an `AnimatedPositioned` keyed by the player id at its slot; a swap moves the keyed child, which Flutter animates. `FormationPitch.startAt(id)` gives a global start point: for one frame that player is placed there with no animation, then it glides to its slot. The lineup tab passes the drop point for the carried player and the bench card centre for a player leaving the bench.
- Alternatives: an overlay that flies a copy of the marker between measured global positions.
- Why: works with formation changes too and needs only one measured point per drop. First built with the dragged player landing at once; the owner found that too fast and unclear ("không biết đã được đổi chỗ thành công chưa"), so both players now move visibly and a ring confirms.
- Review later: no

### Bench and pitch entrance as fade and scale, not flight
- Chosen: a player arriving on the pitch glides in (R6, R7, through `startAt`); a player arriving on a bench card fades and scales in, since the bench is a scrolling list a marker cannot glide into.
- Alternatives: fly a copy into the bench card through an overlay.
- Why: the pitch side is where the owner looks; the overlay costs position measuring inside a lazy list. Revisit against the reference recordings.
- Review later: yes

### Timings from the spec, not from the reference app
- Chosen: R1-R8 values as written; swap duration raised from `base` to `slow` after the owner's first try.
- Alternatives: wait for frame-by-frame timings from the recordings.
- Why: the owner chose to build the proposal and tune it after review.
- Review later: yes

### Built differently from the phase notes
- Chosen: `Shake` takes an `int tick` from the lineup tab state (the refused source's id and a counter) instead of one `ValueNotifier` per slot and bench card; it wraps the `Draggable`, not its child, because the `Draggable` rebuilds its child fresh after a drop and the trigger was lost. `Entrance` (fade and grow) sits in `ui/shake.dart` next to it instead of an `AnimatedSwitcher`: keyed by player id, it plays only when first built for the arriving player. `motion()` lives in `app_theme.dart` (tokens stay widget-free). `tool/screenshots.dart` also settles after opening the menu.
- Alternatives: as written in phase 02.
- Why: fewer objects, and the switcher would also need the carried player excluded; behaviour matches R5-R8.
- Review later: no

## Out of scope
- Screen-to-screen route transitions (`app/lib/app.dart` keeps `Duration.zero`).
- Match playback, result screen, dialogs, tab paging (`PageView` already animates).

## Phases
| Phase | Name | Status |
|-------|------|--------|
| 01 | [Motion tokens and menu](phase-01-motion-tokens-and-menu.md) | Completed |
| 02 | [Lineup swap motion](phase-02-lineup-swap-motion.md) | Completed |
| 03 | [Docs and owner review](phase-03-docs-and-owner-review.md) | In Review |

## Acceptance
- `cd app && flutter analyze` clean and `cd app && flutter test` green.
- Screenshots from `app/tool/screenshots.dart` unchanged (they are taken after animations settle).
- The owner tries the build and accepts or lists timing changes.

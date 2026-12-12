# Design principles

**Status:** approved direction "Stadium Night", 2026-12-03. Replaces the earlier light "Pitch Fresh" palette (owner decision after comparing the first build with reference screenshots of established manager games). Font Barlow Condensed. Dark theme only.

## Direction

Night stadium broadcast: deep navy-to-blue background, charcoal bars, light grey data rows, neon green headings and gold highlights. Dense, bevelled, game-like; numbers are big and condensed. The core loop stays the hero: see the next match, set the team, play, read the result.

The reference screenshots in `docs/design/mockups/core-loop/` (`7uzd13j6w2ih1.png`, `word-image-3.png`, `image001.png`, `doi-hinh(1)-800x370.jpg`, `strategy.jpg`, `PlayerPopup_3-1.jpg`) show the target feel. Learn the style, never copy their assets, names or exact layouts.

## Principles

1. **Three layers, always.** Stadium background (navy-to-blue gradient), charcoal bars (screen header, panel headers, table headers, tabs), light grey flat rows for data. Content never sits directly on the background without one of these.
2. **Uppercase condensed for structure.** Screen titles, panel headers, tabs, column headers and buttons are uppercase Barlow Condensed 700-800. Names and sentences stay in normal case.
3. **Few accents with fixed meaning.** Neon green = headings and the selected tab on charcoal (never on light rows). Gold = highlights: the user's row, goals, stars, info. Green gradient button = the one primary action. Red = loss, red card, injury. Blue = substitution and info.
4. **Superseded by 13.** Earlier rows, chips and buttons had bevels; depth now follows principle 13.
5. **Positions are chips** with dark letters on the position color (GK blue, DEF green, MID gold, FWD red); letters always shown, never color alone.
6. **Pictures over words where football has a symbol.** Shirts in club colors (drawn, with squad number), shields for crests, stars for quality, bars for fitness, game icons for events.
7. **Readable first.** Dark ink on light rows (14:1), white or neon on charcoal (11:1 or better), dark ink on gold. Minimum text 13 px.
8. **Landscape only.** Design size 844 x 390. Horizontal pitch, own goal on the left, attack to the right, shared by the lineup and the match view.
9. **Squad is a full-screen workspace.** Header with menu tile and the readouts (formation, strength); the three tabs are pages (principle 12). Lineup is pitch plus bench row; players are dragged between them. No auto-pick button. Tactics are setting rows (label left, choice right) grouped in Attack and Defence panels.
10. **Simple navigation.** No fixed side rail: the logo tile in the header opens a menu with Home, Squad, Training, Transfers, Table, Club and Coach. Match and Result are full screen and return Home.
11. **Unknown is a dash.** A label whose value the game does not track yet stays on screen with `-`, so a later system only fills the value.
12. **Tabs are pages.** Screens with tabs (Squad, Club) show the tab name under the title, one dot per tab (current one green), and change tab by swiping sideways; tapping a dot also jumps. Small in-dialog tabs keep the charcoal `DarkTabs`.
13. **Small radius, two tones, short shadow.** Corners are rounded 4 px (6 px for dialogs): never sharp, never pill-like. Depth comes from two cues only: a split gradient (a lighter face over a darker base strip with a hard edge, `splitGradient` / `raisedDecoration` / `lightCard` in `app_theme.dart`) and one short soft drop shadow (`raisedShadow`). No bevels, gloss, textures or hatching on top. Data rows stay flat and square with a 1 px line. An item in use gets a dark corner tab with a tick, not a colour fill.
14. **Motion explains a change.** Three durations, `fast` 180 ms, `base` 250 ms and `slow` 420 ms; ease-out-cubic for entering and moving, ease-in-cubic for leaving (`motion` in `tokens.json`, `T.motionFast` / `T.motionBase` / `T.motionSlow` / `T.easeOut` / `T.easeIn`). The menu slides in from the left with its items entering 30 ms apart; in the lineup both swapped players glide to their new slots over `slow` (the dragged one from where it was let go, a substitute from its bench card) and a gold ring confirms the landing, a player moving onto a bench card fades and grows in, and a refused drop shakes. When the system asks for reduced motion (`motion()` in `app_theme.dart`) everything is instant. Screen changes stay instant.

## Don'ts

- No default Material colors or surface tints: every color comes from tokens.
- No text straight on the stadium background or on grass without a charcoal tag behind it.
- No more than one green primary button per screen.
- No monetization visuals: no currency counters, timers, loot boxes or "+" purchase buttons, even though the reference games have them.

## Tokens and assets

- `tokens.json` is the only source of truth (one theme, so no `themes/` overrides). `app/lib/theme/tokens.dart` mirrors it; `app/test/theme/tokens_test.dart` fails when they drift.
- Font: Barlow Condensed 500/600/700/800 (SIL OFL), bundled in `app/assets/fonts/`.
- Icons: game-icons.net SVGs (CC BY 3.0, credits in `app/assets/icons/CREDITS.txt`) through `flutter_svg`; Material icons for small UI glyphs (arrows, stars).
- Shirts, shields and grass are drawn in code (`club_kit.dart`, `crest.dart`, `formation_pitch.dart`, `stadium_background.dart`), so no image files are needed.

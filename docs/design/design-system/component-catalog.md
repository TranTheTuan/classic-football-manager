# Component Catalog

Components of the "Stadium Night" design (see design-principles.md). Source is the Flutter file in `app/lib/ui/`.

| Component | Description | Status | Source |
|-----------|-------------|--------|--------|
| AppButton | Bevelled uppercase button: green gradient primary (one per screen), charcoal secondary | stable | app/lib/ui/primary_button.dart |
| AppCard, Panel, PanelHeader | Light bevelled row block; panel with a charcoal neon header and hatch marks | stable | app/lib/ui/app_card.dart |
| ScreenHeader, DarkTabs | Charcoal top bar with icon tile or back tile, neon title, readouts; charcoal tabs with neon underline | stable | app/lib/ui/screen_header.dart |
| StadiumBackground | Navy-to-blue gradient with a floodlight row | stable | app/lib/ui/stadium_background.dart |
| NavRail (menu), RailScaffold | No fixed side rail. Tapping the logo tile in the header opens the menu (Home, Squad, Training, Transfers, Table) as an overlay over a dimmed scrim; the current tab is marked. RailScaffold gives the header and background for Home, Training, Transfers and Table | stable | app/lib/ui/nav_rail.dart (`showNavMenu`), app/lib/ui/rail_scaffold.dart, app/lib/ui/screen_header.dart |
| PositionBadge | Position chip, dark letters on the position color | stable | app/lib/ui/position_badge.dart |
| StarRating | Overall as 0-5 stars in half steps | stable | app/lib/ui/star_rating.dart |
| ConditionBar | Fitness bar in a recessed track: green, gold, orange | stable | app/lib/ui/condition_bar.dart |
| Kit, KitShirt | Club kit (body, trim, pattern) from the club id; drawn shirt with squad number | stable | app/lib/ui/club_kit.dart |
| Crest | Shield in the club kit colors with the initial | stable | app/lib/ui/crest.dart |
| FormationPitch | Horizontal mowed-grass pitch with full markings and goals; optional mirrored second team | stable | app/lib/ui/formation_pitch.dart |
| PlayerMarker | Shirt, slot chip and name tag on the pitch | stable | app/lib/ui/player_marker.dart |
| BenchCard | Draggable bench card: shirt, name, position, overall, stars, fitness, injury tag | stable | app/lib/ui/bench_card.dart |
| SegmentedChoice | Bevelled options; selected is charcoal with neon text | stable | app/lib/ui/segmented_choice.dart |
| ScoreHeader | Charcoal scoreboard, neon digits in recessed boxes | stable | app/lib/ui/score_header.dart |
| EventTile | Key-moment row: minute box, game icon, title, detail; goals on gold | stable | app/lib/ui/event_tile.dart |
| ResultChip, TagChip, InfoPill | W/D/L square; small bevelled label; charcoal readout | stable | app/lib/ui/result_chip.dart, tag_chip.dart, info_pill.dart |
| GameIcon | Tinted game-icons.net SVG | stable | app/lib/ui/game_icon.dart |
| ChipBar, PlusTile | Chip counts (injury, morale, condition) as readouts with a green "+"; the "+" square with an optional cost caption | stable | app/lib/ui/chip_bar.dart |
| MoneyTile | Charcoal readout with a money icon and the club cash (`5M`) | stable | app/lib/ui/chip_bar.dart |
| Player card | Dialog: kit, name, club, quality; Overview care panels, Skills groups, Offers (sell, release) for own players; `PlayerCardFrame` and `PlayerCardHeader` are shared with the auction lot | screen-local | app/lib/screens/player/ |
| Transfers screens | Auction list with deadline panel and pending-signing rows, lot dialog (bids, countdown, next offer, Bid with reason), won popup | screen-local | app/lib/screens/transfers/ |
| Training screens | Hub, choose players (filters, ticks), choose exercises (cards and 6 slots), result dialog | screen-local | app/lib/screens/training/ |
| League table rows, player list rows | Screen-local rows built from the row and charcoal decorations | screen-local | app/lib/screens/table/table_screen.dart, app/lib/screens/squad/players_tab.dart |

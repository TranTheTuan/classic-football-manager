# Component Catalog

Components of the "Stadium Night" design (see design-principles.md). Source is the Flutter file in `app/lib/ui/`.

| Component | Description | Status | Source |
|-----------|-------------|--------|--------|
| TabPager | Tabs as swipeable pages: band under the header with the current tab name (left) and one dot per tab (current green, tappable); used by Club and Squad | stable | app/lib/ui/tab_pager.dart |
| AppButton | Two-tone raised uppercase button (4 px radius, short shadow): green primary (one per screen), charcoal secondary; `compact` (34 px, 15 px medium-weight text) in dialogs and edit forms | stable | app/lib/ui/primary_button.dart |
| AppDialog | Dark dialog, centred neon title, compact buttons centred in one row, or stacked full width (`stacked`), with a gap | stable | app/lib/ui/app_dialog.dart |
| AppCard, Panel, PanelHeader | Light flat row block; panel (4 px radius, short shadow) with a charcoal neon header | stable | app/lib/ui/app_card.dart |
| ScreenHeader, DarkTabs | Charcoal top bar with icon tile or back tile, neon title, readouts; charcoal tabs with neon underline (dialogs only; screens use TabPager) | stable | app/lib/ui/screen_header.dart |
| StadiumBackground | Navy-to-blue gradient | stable | app/lib/ui/stadium_background.dart |
| NavRail (menu), RailScaffold | No fixed side rail. Tapping the logo tile in the header opens the menu (Home, Squad, Training, Transfers, Table, Club, Coach; 50 px items) sliding in from the left (items staggered) as an overlay over a dimmed scrim. Charcoal top-lit rail with a lit right rim and engraved lines between items; the current tab is a full-width square charcoal tile with the buttons' two-tone face and short shadow, a neon left bar and neon icon. RailScaffold gives the header and background for Home, Training, Transfers, Table, Club and Coach | stable | app/lib/ui/nav_rail.dart (`showNavMenu`), app/lib/ui/rail_scaffold.dart, app/lib/ui/screen_header.dart |
| PositionBadge | Position chip, dark letters on the position color | stable | app/lib/ui/position_badge.dart |
| StarRating | Overall as 0-5 stars in half steps | stable | app/lib/ui/star_rating.dart |
| ConditionBar | Fitness bar in a recessed track: green, gold, orange | stable | app/lib/ui/condition_bar.dart |
| Kit, KitShirt | Club kit (body, trim, pattern) from the club id; drawn shirt with squad number | stable | app/lib/ui/club_kit.dart |
| Crest | Club initial on a shield, round or diamond in two kit colors; the user club shows its chosen store crest | stable | app/lib/ui/crest.dart |
| FormationPitch | Horizontal mowed-grass pitch with full markings and goals; optional mirrored second team; with `keyOf` slots are keyed by player and glide when a player moves, from a `startAt` point when given | stable | app/lib/ui/formation_pitch.dart |
| Shake, Entrance, LandingPulse | Sideways shake for a refused action; fade-and-grow for an arriving item; gold ring after a swap lands (all instant or skipped under reduced motion) | stable | app/lib/ui/shake.dart |
| PlayerMarker | Shirt, slot chip and name tag on the pitch | stable | app/lib/ui/player_marker.dart |
| BenchCard | Draggable bench card: shirt, name, position, overall, stars, fitness, injury tag | stable | app/lib/ui/bench_card.dart |
| SegmentedChoice | Flat options; selected is charcoal with neon text | stable | app/lib/ui/segmented_choice.dart |
| ScoreHeader | Charcoal scoreboard, neon digits in recessed boxes | stable | app/lib/ui/score_header.dart |
| EventTile | Key-moment row: minute box, game icon, title, detail; goals on gold | stable | app/lib/ui/event_tile.dart |
| ResultChip, TagChip, InfoPill | W/D/L square; small flat label; charcoal readout | stable | app/lib/ui/result_chip.dart, tag_chip.dart, info_pill.dart |
| GameIcon | Tinted game-icons.net SVG | stable | app/lib/ui/game_icon.dart |
| ChipBar, PlusTile | Chip counts (injury, morale, condition) as readouts with a green "+"; the "+" square with an optional cost caption | stable | app/lib/ui/chip_bar.dart |
| MoneyTile | Charcoal readout with a money icon and the club cash (`5M`) | stable | app/lib/ui/chip_bar.dart |
| Player card | Dialog: kit, name, club, quality; Overview care panels, Skills groups, Offers (sell, release) for own players; `PlayerCardFrame` and `PlayerCardHeader` are shared with the auction lot | screen-local | app/lib/screens/player/ |
| Transfers screens | Auction list with deadline panel and pending-signing rows, lot dialog (bids, countdown, next offer, Bid with reason), won popup | screen-local | app/lib/screens/transfers/ |
| Store catalog | Shirts, GK shirts and crest designs the user can pick; item 0 is the generated look; `kitFor` / `crestFor` lookups | stable | app/lib/ui/kit_store_catalog.dart |
| Club screens | Overview (kit shelf, details panel edited in place), Store (light two-tone cards; in use shows Home/Away and a dark ticked corner; shirts swap slots, crest asks to confirm), Season and History (W/D/L counters, two-column record rows, trophy row) | screen-local | app/lib/screens/club/ |
| Coach screen | Header card (avatar placeholder, name, nationality, career start; edited in place), info rows with form chips | screen-local | app/lib/screens/coach/ |
| InfoGrid, ProfileField, CountryField | Two-column light label/value rows; charcoal text input with error line; country picker | screen-local | app/lib/screens/club/profile_fields.dart |
| Training screens | Hub, choose players (filters, ticks), choose exercises (cards and 6 slots), result dialog | screen-local | app/lib/screens/training/ |
| League table rows, player list rows | Screen-local rows built from the row and charcoal decorations | screen-local | app/lib/screens/table/table_screen.dart, app/lib/screens/squad/players_tab.dart |
| Friends screens | Home header friends button with request badge; Friends screen (your code with copy, Add friend, requests with Accept/Decline, numbered friend list with filter; loading, offline with Retry, disabled states); add-friend dialog (code field, paste, inline errors); comparison popup (Overview and Squad tabs, mine left and theirs right, header action by relation: Add friend, Request sent, Accept, Invite to friendly and Remove friend) | screen-local | app/lib/screens/friends/ |

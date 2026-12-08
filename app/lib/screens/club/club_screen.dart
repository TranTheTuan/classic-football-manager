import 'package:material_ui/material_ui.dart';

import '../../ui/game_icon.dart';
import '../../ui/nav_rail.dart';
import '../../ui/rail_scaffold.dart';
import '../../ui/tab_pager.dart';
import 'club_overview_tab.dart';
import 'club_stats_tabs.dart';
import 'club_store_tab.dart';

/// The user club: identity and kits (Overview, Store) and its record (Season, History); swipe between them.
class ClubScreen extends StatelessWidget {
  const ClubScreen({super.key});

  @override
  Widget build(BuildContext context) => const RailScaffold(
        selected: NavItem.club,
        title: 'Club',
        icon: GameIcons.shield,
        padding: EdgeInsets.zero,
        child: TabPager(
          labels: ['Overview', 'Store', 'Season', 'History'],
          pages: [ClubOverviewTab(), ClubStoreTab(), SeasonStatsTab(), HistoryStatsTab()],
          pagePadding: EdgeInsets.fromLTRB(12, 8, 12, 10),
        ),
      );
}

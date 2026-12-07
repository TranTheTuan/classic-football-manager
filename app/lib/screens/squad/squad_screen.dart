import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../ui/chip_bar.dart';
import '../../ui/game_icon.dart';
import '../../ui/info_pill.dart';
import '../../ui/nav_rail.dart';
import '../../ui/screen_header.dart';
import '../../ui/stadium_background.dart';
import '../../ui/star_rating.dart';
import 'lineup_tab.dart';
import 'players_tab.dart';
import 'tactics_tab.dart';

enum SquadTab { lineup, players, tactics }

/// Full-screen workspace: back arrow, three tabs, tab content.
class SquadScreen extends StatefulWidget {
  const SquadScreen({super.key});

  @override
  State<SquadScreen> createState() => _SquadScreenState();
}

class _SquadScreenState extends State<SquadScreen> {
  SquadTab tab = SquadTab.lineup;

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    return Scaffold(
      body: StadiumBackground(
        child: SafeArea(
          child: Column(children: [
            ScreenHeader(
              title: 'Squad',
              icon: GameIcons.shirt,
              onMenu: () => showNavMenu(context, NavItem.squad),
              trailing: [
                DarkTabs(
                  labels: const ['Lineup', 'Players', 'Tactics'],
                  selected: tab.index,
                  onSelect: (i) => setState(() => tab = SquadTab.values[i]),
                ),
                const SizedBox(width: 4),
                if (tab == SquadTab.lineup) FormationPill(g),
                // ponytail: chips only on Players (where the player card opens); the header has no room on the others
                if (tab == SquadTab.players)
                  const ChipBar()
                else
                  InfoPill('${g.ownStrength}', leading: StarRating(g.ownStrength, size: 15)),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: switch (tab) {
                  SquadTab.lineup => const LineupTab(),
                  SquadTab.players => const PlayersTab(),
                  SquadTab.tactics => const TacticsTab(),
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

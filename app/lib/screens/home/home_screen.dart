import 'package:material_ui/material_ui.dart';

import '../../game/game_controller.dart';
import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_card.dart';
import '../../ui/chip_bar.dart' show MoneyTile;
import '../../ui/nav_rail.dart';
import '../../ui/primary_button.dart';
import '../../ui/rail_scaffold.dart';
import '../../ui/result_chip.dart';
import '../../ui/game_icon.dart';
import '../../ui/info_pill.dart';
import '../friends/friends_button.dart';
import '../lineup_issue_text.dart';
import 'last_result_card.dart';
import 'next_match_hero.dart';

String ordinal(int n) {
  final s = (n % 100 >= 11 && n % 100 <= 13)
      ? 'th'
      : switch (n % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return '$n$s';
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    return RailScaffold(
      selected: NavItem.home,
      title: g.userClub.name,
      icon: GameIcons.house,
      trailing: [
        const FriendsButton(),
        const MoneyTile(),
        InfoPill('Season ${g.season} · ${g.isOver ? 'Complete' : 'Round ${g.round + 1}/${g.state.fixtures.length}'}'),
        InfoPill(
          ordinal(g.position),
          color: T.accentGold,
          leading: const GameIcon(GameIcons.trophyCup, size: 20, color: T.accentGold),
        ),
      ],
      // The match hero fills the screen; the rest is a scroll away.
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(height: box.maxHeight, child: NextMatchHero(g)),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: LastResultCard(g)),
                  const SizedBox(width: 12),
                  Expanded(flex: 1, child: _Right(g)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _tight = EdgeInsets.symmetric(horizontal: T.spaceMd, vertical: 4);

class _Right extends StatelessWidget {
  final GameController g;
  const _Right(this.g);

  @override
  Widget build(BuildContext context) {
    final issue = g.issues.isEmpty ? null : issueText(g.issues.first, g.playersById);
    final chips = g.lastFive;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: _tight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Form', style: AppText.caption),
              const SizedBox(height: 2),
              chips.isEmpty
                  ? Text('No matches played yet', style: AppText.row)
                  : Row(
                      children: [for (final r in chips) Padding(padding: const EdgeInsets.only(right: 6), child: ResultChip(r))],
                    ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        AppCard(
          padding: _tight,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Squad status', style: AppText.caption),
                    Text(
                      issue == null ? 'Squad ready' : 'Lineup needs attention',
                      style: barlow(T.fontBody, 800, color: issue == null ? T.inkStrong : T.resultLoss),
                    ),
                    Text(
                      issue ?? '${g.injuredCount} injured · ${g.suspendedCount} suspended',
                      style: AppText.caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              AppButton.secondary('Edit', expand: false, height: 36, onPressed: () => Navigator.of(context).pushNamed('/squad')),
            ],
          ),
        ),
      ],
    );
  }
}

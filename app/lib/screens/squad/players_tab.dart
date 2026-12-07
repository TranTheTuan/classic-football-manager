import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/star_rating.dart';
import 'lineup_tab.dart' show number;
import '../../ui/condition_bar.dart';
import '../../ui/position_badge.dart';
import '../../ui/tag_chip.dart';
import '../player/player_detail_dialog.dart';

/// Starting XI first (slot order), then the bench row order. Tap a row for the player card.
class PlayersTab extends StatelessWidget {
  const PlayersTab({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final byId = g.playersById;
    final xi = g.starters.toSet();
    final ids = [...g.starters, ...g.benchRow];
    const flex = [2, 1, 5, 1, 3, 3, 3, 1];
    Widget cell(Widget w, int i) => Expanded(
        flex: flex[i], child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: Align(alignment: Alignment.centerLeft, child: w)));
    Widget head(String t) => Text(t.toUpperCase(), style: AppText.columnHeader);

    return Column(children: [
      Container(
        height: 32,
        decoration: charcoalDecoration(),
        child: Row(children: [
          for (var i = 0; i < flex.length; i++) cell(head(const ['Pos', 'No', 'Name', 'Age', 'Quality', 'Fitness', 'Status', 'XI'][i]), i)
        ]),
      ),
      const SizedBox(height: 4),
      Expanded(
        child: ListView.builder(
          itemCount: ids.length,
          itemBuilder: (_, k) {
            final p = byId[ids[k]]!;
            final inXi = xi.contains(p.id);
            final ovr = p.attributes.overall(p.primary, g.data.balance);
            final yellows = g.state.yellows[p.id] ?? 0;
            final status = p.isInjured(g.round)
                ? TagChip.danger('Injured ${p.injuredUntilRound - g.round}')
                : (p.isSuspended ? const TagChip.danger('Suspended') : (yellows > 0 ? TagChip('$yellows yellow') : null));
            final cells = [
              PositionBadge(p.primary),
              Text(number(g, p.id), style: AppText.rowMuted),
              Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.rowStrong),
              Text('${p.age}', style: AppText.row),
              Row(children: [StarRating(ovr, size: 15), const SizedBox(width: 4), Text('$ovr', style: AppText.row)]),
              ConditionBar(p.condition, width: 90),
              status ?? const SizedBox(),
              inXi ? const TagChip('XI') : const SizedBox(),
            ];
            return GestureDetector(
              onTap: () => showPlayerDetail(context, p.id),
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: T.rowHeight,
                margin: const EdgeInsets.only(bottom: 4),
                decoration: rowDecoration(),
                child: Row(children: [for (var i = 0; i < cells.length; i++) cell(cells[i], i)]),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

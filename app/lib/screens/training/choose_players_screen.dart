import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/chip_bar.dart';
import '../../ui/condition_bar.dart';
import '../../ui/game_icon.dart';
import '../../ui/position_badge.dart';
import '../../ui/primary_button.dart';
import '../../ui/screen_header.dart';
import '../../ui/segmented_choice.dart';
import '../../ui/stadium_background.dart';
import '../../ui/star_rating.dart';
import '../player/player_detail_dialog.dart';
import '../player/player_status_tabs.dart' show moraleColors, moraleIcons;

const _areas = ['All', 'GK', 'DEF', 'MID', 'ATT'];
const _areaPositions = [null, Position.gk, Position.def, Position.mid, Position.fwd];

/// Pick who trains: filter by area and starters/bench, tick rows, Done.
class ChoosePlayersScreen extends StatefulWidget {
  const ChoosePlayersScreen({super.key});

  @override
  State<ChoosePlayersScreen> createState() => _ChoosePlayersScreenState();
}

class _ChoosePlayersScreenState extends State<ChoosePlayersScreen> {
  int area = 0;
  int group = 0; // 0 starters, 1 bench

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final xi = g.starters.toSet();
    final chosen = g.trainingPlayers.toSet();
    final pos = _areaPositions[area];
    final rows = [
      for (final id in [...g.starters, ...g.benchRow])
        if ((group == 0) == xi.contains(id) && (pos == null || g.playersById[id]!.primary == pos)) g.playersById[id]!
    ];
    const flex = [1, 2, 5, 3, 1, 2, 3];
    Widget cell(Widget w, int i) => Expanded(
        flex: flex[i], child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: Align(alignment: Alignment.centerLeft, child: w)));

    return Scaffold(
      body: StadiumBackground(
        child: SafeArea(
          child: Column(children: [
            ScreenHeader(
              title: 'Choose players',
              icon: GameIcons.shirt,
              onBack: () => Navigator.of(context).pop(),
              trailing: const [ChipBar()],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(
                    child: Column(children: [
                      Container(
                        height: 32,
                        decoration: charcoalDecoration(),
                        child: Row(children: [
                          for (var i = 0; i < flex.length; i++)
                            cell(Text(const ['', 'Pos', 'Name', 'Condition', 'Age', 'Morale', 'Quality'][i].toUpperCase(),
                                style: AppText.columnHeader), i)
                        ]),
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: ListView(children: [
                          for (final p in rows)
                            GestureDetector(
                              onTap: () => showPlayerDetail(context, p.id),
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                height: T.rowHeight,
                                margin: const EdgeInsets.only(bottom: 4),
                                decoration: rowDecoration(highlight: chosen.contains(p.id)),
                                child: Row(children: [
                                  cell(_Tick(on: chosen.contains(p.id), label: 'Select ${p.name}', onTap: () => g.togglePlayer(p.id)), 0),
                                  cell(PositionBadge(p.primary), 1),
                                  cell(Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.rowStrong), 2),
                                  cell(Row(children: [
                                    ConditionBar(p.condition, width: 56),
                                    const SizedBox(width: 4),
                                    Text('${p.condition}%', style: AppText.row),
                                  ]), 3),
                                  cell(Text('${p.age}', style: AppText.row), 4),
                                  cell(Builder(builder: (_) {
                                    final t = moraleTier(p.morale, g.data.balance);
                                    return Icon(moraleIcons[t], color: moraleColors[t], size: 22);
                                  }), 5),
                                  cell(StarRating(p.attributes.overall(p.primary, g.data.balance), size: 14), 6),
                                ]),
                              ),
                            ),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(width: T.spaceMd),
                  SizedBox(
                    width: 190,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SegmentedChoice(options: const ['Starters', 'Bench'], selected: group, onChanged: (i) => setState(() => group = i)),
                      const SizedBox(height: T.spaceSm),
                      SegmentedChoice(options: _areas, selected: area, fontSize: T.fontCaption, onChanged: (i) => setState(() => area = i)),
                      const Spacer(),
                      AppButton.secondary('Select all', height: 40, onPressed: () => g.selectPlayers([for (final p in rows) p.id])),
                      const SizedBox(height: 6),
                      AppButton.secondary('Clear', height: 40, onPressed: chosen.isEmpty ? null : g.clearPlayers),
                      const SizedBox(height: 6),
                      AppButton.primary('Done', onPressed: () => Navigator.of(context).pop()),
                    ]),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Tick extends StatelessWidget {
  final bool on;
  final String label;
  final VoidCallback onTap;
  const _Tick({required this.on, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        checked: on,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: on ? T.actionBottom : T.panelRowTop,
              borderRadius: BorderRadius.circular(T.radiusSm),
              boxShadow: edgeShadow(on ? T.actionEdge : T.panelRowEdge, 2),
            ),
            child: on ? const Icon(Icons.check, color: T.inkOnDark, size: 22) : null,
          ),
        ),
      );
}

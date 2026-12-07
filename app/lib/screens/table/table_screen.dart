import 'package:cfm_core/cfm_core.dart' as core show TableRow;
import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/crest.dart';
import '../../ui/game_icon.dart';
import '../../ui/info_pill.dart';
import '../../ui/nav_rail.dart';
import '../../ui/rail_scaffold.dart';

class TableScreen extends StatelessWidget {
  const TableScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final rows = g.table;
    return RailScaffold(
      selected: NavItem.table,
      title: 'League table',
      icon: GameIcons.trophyCup,
      trailing: [InfoPill('Season ${g.season} · Round ${g.round}/${g.state.fixtures.length}')],
      child: Column(children: [
        const _Row(cells: ['#', 'Club', 'P', 'W', 'D', 'L', 'GF', 'GA', 'GD', 'Pts'], header: true),
        const SizedBox(height: 4),
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, i) => _Row(
              cells: _cells(i, rows[i], g.clubById(rows[i].clubId).name),
              clubId: rows[i].clubId,
              me: rows[i].clubId == g.userClubId,
            ),
          ),
        ),
      ]),
    );
  }

  List<String> _cells(int i, core.TableRow r, String name) => [
        '${i + 1}', name, '${r.played}', '${r.won}', '${r.drawn}', '${r.lost}', '${r.gf}', '${r.ga}',
        r.gd > 0 ? '+${r.gd}' : '${r.gd}', '${r.points}',
      ];
}

/// Charcoal header row with neon labels, or a bevelled data row (gold for the user's club).
class _Row extends StatelessWidget {
  final List<String> cells;
  final String? clubId;
  final bool header, me;
  const _Row({required this.cells, this.clubId, this.header = false, this.me = false});

  @override
  Widget build(BuildContext context) => Container(
        height: header ? 32 : 34,
        margin: EdgeInsets.only(bottom: header ? 0 : 4),
        decoration: header ? charcoalDecoration() : rowDecoration(highlight: me),
        child: Row(children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: i == 1 ? 8 : 2,
              child: Container(
                height: double.infinity,
                alignment: i == 1 ? Alignment.centerLeft : Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: i == 0 && !header
                    ? BoxDecoration(
                        color: T.inkStrong.withValues(alpha: 0.08),
                        border: Border(right: BorderSide(color: T.panelRowEdge.withValues(alpha: 0.8))),
                      )
                    : null,
                child: Row(mainAxisAlignment: i == 1 ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
                  if (i == 1 && clubId != null)
                    Padding(padding: const EdgeInsets.only(right: 8), child: Crest(clubId: clubId!, name: cells[1], size: 22)),
                  Flexible(
                    child: Text(header ? cells[i].toUpperCase() : cells[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: header
                            ? AppText.columnHeader
                            : barlow(T.fontBody, i == 1 || i == cells.length - 1 ? 800 : 600,
                                color: i == 0 ? T.inkMuted : T.inkStrong)),
                  ),
                ]),
              ),
            ),
        ]),
      );
}

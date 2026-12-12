import 'package:cfm_core/cfm_core.dart' show formatMoney;
import 'package:material_ui/material_ui.dart';

import '../../online/club_view.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/result_chip.dart';
import '../../ui/star_rating.dart';
import '../club/profile_fields.dart' show formatDate, orDash;
import '../home/home_screen.dart' show ordinal;

/// Overview rows of the comparison: the label in the middle, mine on the left, theirs on the right.
class OverviewRows extends StatelessWidget {
  final ClubView mine, theirs;
  const OverviewRows(this.mine, this.theirs, {super.key});

  static Widget _txt(Object? v) => Text(orDash(v), style: AppText.row, maxLines: 1, overflow: TextOverflow.ellipsis);

  static final _fields = <(String, Widget Function(ClubView))>[
    ('Nationality', (v) => _txt(v.coachCountry)),
    ('City', (v) => _txt(v.city)),
    ('Current club', (v) => _txt(v.published ? v.clubName : null)),
    ('Stars', (v) => v.strength == null ? _txt(null) : StarRating(v.strength!)),
    ('Strength', (v) => _txt(v.strength)),
    ('Form', (v) => v.form.isEmpty ? _txt(null) : Row(mainAxisSize: MainAxisSize.min, children: [for (final r in v.form) ResultChip(r)])),
    ('Average age', (v) => _txt(v.averageAge?.toStringAsFixed(1))),
    ('League position', (v) => _txt(v.position == null ? null : ordinal(v.position!))),
    ('Founded', (v) => _txt(v.foundedMs == null ? null : formatDate(v.foundedMs!))),
    ('Cash', (v) => _txt(v.cash == null ? null : formatMoney(v.cash!))),
    ('Stadium', (v) => _txt(v.stadium)),
    ('Capacity', (v) => _txt(v.capacity)),
    ('Fan club', (v) => _txt(v.fanClub)),
    ('Squad value', (v) => _txt(v.squadValue == null ? null : formatMoney(v.squadValue!))),
    ('Last season', (v) => _txt(v.lastSeasonPosition == null ? null : ordinal(v.lastSeasonPosition!))),
  ];

  @override
  Widget build(BuildContext context) => Container(
        color: T.panelRowTop,
        child: Column(children: [
          for (final (label, cell) in _fields)
            Container(
              height: 36,
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: T.panelRowEdge))),
              child: Row(children: [
                Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: T.spaceMd), child: Align(alignment: Alignment.centerLeft, child: cell(mine)))),
                Container(
                  width: 170,
                  height: double.infinity,
                  alignment: Alignment.center,
                  color: T.panelRowBottom,
                  child: Text(label, style: AppText.rowStrong),
                ),
                Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: T.spaceMd), child: Align(alignment: Alignment.centerRight, child: cell(theirs)))),
              ]),
            ),
        ]),
      );
}

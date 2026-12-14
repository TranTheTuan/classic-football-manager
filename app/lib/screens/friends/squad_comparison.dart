import 'package:cfm_core/cfm_core.dart' show Formation, Position, Slot;
import 'package:material_ui/material_ui.dart';

import '../../online/club_view.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/formation_pitch.dart';
import '../../ui/position_badge.dart';
import '../../ui/star_rating.dart';

/// A starting XI as a table (then the bench, when given), with the formation on a small pitch.
class SquadComparison extends StatelessWidget {
  final List<XiPlayer> xi, bench;
  final String formation;
  const SquadComparison({super.key, required this.xi, required this.formation, this.bench = const []});

  /// A friend's published club.
  SquadComparison.club(ClubView club, {Key? key}) : this(key: key, xi: club.xi, formation: club.formation ?? '');

  @override
  Widget build(BuildContext context) {
    if (xi.isEmpty) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        color: T.panelRowTop,
        child: Text('This player has not published a lineup yet.', style: AppText.rowMuted),
      );
    }
    final pitch = Formation(formation, [for (final p in xi) Slot(p.position, p.x, p.y)]);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(children: [
          Container(
            height: 30,
            color: T.panelHeader,
            padding: const EdgeInsets.symmetric(horizontal: T.spaceMd),
            child: Row(children: [
              SizedBox(width: 56, child: Text('POS', style: AppText.columnHeader)),
              Expanded(child: Text('NAME', style: AppText.columnHeader)),
              SizedBox(width: 90, child: Text('ROLES', style: AppText.columnHeader)),
              SizedBox(width: 40, child: Text('AGE', style: AppText.columnHeader)),
              SizedBox(width: 110, child: Text('QUALITY', style: AppText.columnHeader)),
            ]),
          ),
          for (final p in [...xi, ...bench])
            Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: T.spaceMd),
              decoration: rowDecoration(),
              child: Row(children: [
                SizedBox(width: 56, child: Text(bench.contains(p) ? 'SUB' : p.position.name.toUpperCase(), style: AppText.rowStrong)),
                Expanded(child: Text(p.name, style: AppText.row, maxLines: 1, overflow: TextOverflow.ellipsis)),
                SizedBox(
                  width: 90,
                  child: Row(children: [
                    PositionBadge(p.position),
                    if (p.pos2 != null) ...[const SizedBox(width: 4), PositionBadge(Position.values.asNameMap()[p.pos2!] ?? Position.mid)],
                  ]),
                ),
                SizedBox(width: 40, child: Text('${p.age}', style: AppText.row)),
                SizedBox(
                  width: 110,
                  child: Row(children: [
                    SizedBox(width: 34, child: Text('${p.quality}', style: AppText.rowStrong)),
                    StarRating(p.quality, size: 12),
                  ]),
                ),
              ]),
            ),
        ]),
      ),
      const SizedBox(width: T.spaceMd),
      SizedBox(
        width: 250,
        child: AspectRatio(
          aspectRatio: 1.35,
          child: FormationPitch(
            formation: pitch,
            slotSize: 22,
            slotBuilder: (_, i) => Center(
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(shape: BoxShape.circle, color: positionColor(xi[i].position), border: Border.all(color: T.inkOnDark, width: 1.5)),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

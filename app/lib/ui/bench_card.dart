import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'club_kit.dart';
import 'condition_bar.dart';
import 'position_badge.dart';
import 'star_rating.dart';
import 'tag_chip.dart';

/// Bench player card: shirt, name, position chip, stars and overall, fitness, injury or ban tag.
class BenchCard extends StatelessWidget {
  final Player player;
  final int overall;
  final int round;
  final Kit kit;
  final String? number;
  final bool highlight; // a starter is hovering over this card

  const BenchCard({
    super.key,
    required this.player,
    required this.overall,
    required this.round,
    required this.kit,
    this.number,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final out = !player.isAvailable(round);
    final tag = player.isInjured(round)
        ? TagChip.danger('Inj ${player.injuredUntilRound - round}')
        : (player.isSuspended ? const TagChip.danger('Ban') : null);
    return Opacity(
      opacity: out ? 0.6 : 1,
      child: Container(
        width: 132,
        height: 70,
        padding: const EdgeInsets.fromLTRB(6, 5, 6, 6),
        foregroundDecoration: highlight
            ? BoxDecoration(border: Border.all(color: T.accentGold, width: 3), borderRadius: BorderRadius.circular(T.radiusSm))
            : null,
        decoration: rowDecoration(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            KitShirt(kit, size: 30, number: number),
            const SizedBox(width: 5),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(player.name.split(' ').last,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: barlow(T.fontLabel, 700, height: 1.1)),
                const SizedBox(height: 2),
                Row(children: [
                  PositionBadge(player.primary),
                  const Spacer(),
                  tag ?? Text('$overall', style: barlow(T.fontBody, 800, height: 1)),
                ]),
              ]),
            ),
          ]),
          const Spacer(),
          Row(children: [
            StarRating(overall, size: 11),
            const SizedBox(width: 4),
            Expanded(child: ConditionBar(player.condition)),
          ]),
        ]),
      ),
    );
  }
}

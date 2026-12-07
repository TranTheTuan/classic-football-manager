import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_scope.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'game_icon.dart';
import 'info_pill.dart';

const careLabels = {CareAction.injury: 'Injury', CareAction.morale: 'Morale', CareAction.condition: 'Condition'};
const careIcons = {CareAction.injury: GameIcons.firstAidKit, CareAction.morale: GameIcons.sun, CareAction.condition: GameIcons.heartBeats};
const careColors = {CareAction.injury: T.resultLoss, CareAction.morale: T.accentGold, CareAction.condition: T.conditionHigh};

/// The club's cash: money icon and amount (no top-up; money comes from results and sales).
class MoneyTile extends StatelessWidget {
  const MoneyTile({super.key});

  @override
  Widget build(BuildContext context) {
    final cash = GameScope.of(context).cash;
    return Semantics(
      container: true,
      label: 'Money ${formatMoney(cash)}',
      child: ExcludeSemantics(
        child: InfoPill(formatMoney(cash),
            leading: const Icon(Icons.payments, size: 22, color: T.conditionHigh)),
      ),
    );
  }
}

/// The user's chip counts, one pill per type, each with a free "+" refill.
class ChipBar extends StatelessWidget {
  const ChipBar({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final a in CareAction.values)
        Padding(
          padding: const EdgeInsets.only(left: T.spaceXs),
          child: Semantics(
            container: true,
            label: '${careLabels[a]} chips ${g.chips.of(a)}',
            child: InfoPill('${g.chips.of(a)}',
                leading: GameIcon(careIcons[a]!, size: 20, color: careColors[a]!),
                trailing: Padding(
                  padding: const EdgeInsets.only(left: T.spaceSm),
                  child: PlusTile(onTap: () => g.refill(a), label: 'Add ${careLabels[a]} chips', size: 24),
                )),
          ),
        ),
    ]);
  }
}

/// Small green "+" square; greyed out when [onTap] is null. Optional [caption] under the plus.
class PlusTile extends StatelessWidget {
  final VoidCallback? onTap;
  final String label;
  final double size;
  final String? caption;
  const PlusTile({super.key, required this.onTap, required this.label, this.size = 44, this.caption});

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Semantics(
      container: true,
      button: true,
      enabled: on,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(T.radiusMd),
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: on ? const [T.actionTop, T.actionBottom] : const [T.panelHeaderRaised, T.panelHeader]),
          ),
          child: ExcludeSemantics(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('+', style: barlow(size * 0.6, 800, color: on ? T.inkOnDark : T.inkOnDarkMuted, height: 1)),
              if (caption != null) Text(caption!, style: barlow(T.fontCaption - 2, 700, color: on ? T.inkOnDark : T.inkOnDarkMuted, height: 1)),
            ]),
          ),
        ),
      ),
    );
  }
}

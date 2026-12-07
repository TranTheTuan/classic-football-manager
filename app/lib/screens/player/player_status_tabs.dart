import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/chip_bar.dart';
import '../../ui/condition_bar.dart';
import '../../ui/game_icon.dart';

/// Skill display groups over the 7 engine attributes.
const skillGroups = {
  'Defence': ['tackling', 'positioning', 'goalkeeping'],
  'Attack': ['passing', 'shooting'],
  'Physical': ['pace', 'stamina'],
};
const _groupColors = {'Defence': T.positionDef, 'Attack': T.resultLoss, 'Physical': T.resultInfo};

String skillLabel(String name) => name[0].toUpperCase() + name.substring(1);

const moraleLabels = {MoraleTier.bad: 'Bad', MoraleTier.average: 'Average', MoraleTier.high: 'High'};
const moraleIcons = {MoraleTier.bad: Icons.arrow_downward, MoraleTier.average: Icons.arrow_forward, MoraleTier.high: Icons.arrow_upward};
const moraleColors = {MoraleTier.bad: T.resultLoss, MoraleTier.average: T.accentGold, MoraleTier.high: T.resultWin};

/// Injury, morale and condition, each with a chip button.
class PlayerOverview extends StatelessWidget {
  final Player player;
  const PlayerOverview(this.player, {super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final p = player, b = g.data.balance;
    final tier = moraleTier(p.morale, b);
    final out = p.injuredUntilRound - g.round;
    Widget status(CareAction a) => switch (a) {
          CareAction.injury => Text(p.isInjured(g.round) ? 'Injured · $out ${out == 1 ? 'round' : 'rounds'}' : 'Fit',
              style: AppText.rowStrong.copyWith(color: p.isInjured(g.round) ? T.resultLoss : T.inkStrong)),
          CareAction.morale => Row(children: [
              Icon(moraleIcons[tier], color: moraleColors[tier], size: 22),
              const SizedBox(width: 4),
              Text(moraleLabels[tier]!, style: AppText.rowStrong),
            ]),
          CareAction.condition => Row(children: [
              ConditionBar(p.condition, width: 70),
              const SizedBox(width: 6),
              Text('${p.condition}%', style: AppText.rowStrong),
            ]),
        };
    String hint(CareAction a) => switch (a) {
          CareAction.injury => p.isInjured(g.round) ? 'Use ${g.careCost(a)} chips to heal him now.' : 'He is fully fit.',
          CareAction.morale => switch (tier) {
              MoraleTier.high => 'He is in great spirits.',
              MoraleTier.average => 'A rating under 6.0 lowers morale.',
              MoraleTier.bad => 'Low morale weakens him in matches.',
            },
          CareAction.condition =>
            p.condition >= 100 ? 'He is fully rested.' : 'Each chip restores ${b.integer('care.conditionChipGain')}%.',
        };

    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final a in CareAction.values)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: T.spaceXs),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                GameIcon(careIcons[a]!, size: 22, color: careColors[a]!),
                const SizedBox(width: 6),
                Text(careLabels[a]!.toUpperCase(), style: barlow(T.fontHeading, 800, color: T.inkOnDark, spacing: 0.4)),
              ]),
              const SizedBox(height: T.spaceSm),
              Container(
                height: 52,
                decoration: rowDecoration(),
                padding: const EdgeInsets.only(left: T.spaceMd, right: 4),
                child: Row(children: [
                  Expanded(child: status(a)),
                  PlusTile(
                    onTap: g.canCare(p.id, a) ? () => g.care(p.id, a) : null,
                    label: 'Use ${careLabels[a]} chip',
                    caption: '${g.careCost(a)}',
                  ),
                ]),
              ),
              const SizedBox(height: T.spaceSm),
              Text(hint(a), style: AppText.onDark),
            ]),
          ),
        ),
    ]);
  }
}

/// The 7 skills in three groups with their averages.
class PlayerSkills extends StatelessWidget {
  final Player player;
  const PlayerSkills(this.player, {super.key});

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final e in skillGroups.entries)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: T.spaceXs),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Container(width: 4, height: 18, color: _groupColors[e.key]),
                  const SizedBox(width: 6),
                  Text(e.key.toUpperCase(), style: barlow(T.fontHeading, 800, color: T.inkOnDark, spacing: 0.4)),
                ]),
                const SizedBox(height: T.spaceSm),
                for (final s in e.value) _row(skillLabel(s), '${player.attributes.byName(s)}', e.key),
                _row('Average',
                    '${e.value.fold(0, (a, s) => a + player.attributes.byName(s)) ~/ e.value.length}', e.key,
                    footer: true),
              ]),
            ),
          ),
      ]);

  Widget _row(String k, String v, String group, {bool footer = false}) => Container(
        height: 34,
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.only(right: T.spaceSm),
        decoration: footer ? charcoalDecoration() : rowDecoration(),
        child: Row(children: [
          Container(width: 3, color: footer ? null : _groupColors[group]),
          const SizedBox(width: T.spaceSm - 3),
          Expanded(child: Text(k, style: footer ? AppText.onDark : AppText.row)),
          Text(v, style: footer ? barlow(T.fontBody, 800, color: T.accentGold) : AppText.rowStrong),
        ]),
      );
}

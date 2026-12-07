import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_card.dart';
import '../../ui/chip_bar.dart';
import '../../ui/game_icon.dart';
import '../../ui/nav_rail.dart';
import '../../ui/primary_button.dart';
import '../../ui/rail_scaffold.dart';
import 'training_result_dialog.dart';

/// Pick players, pick exercises, start the session.
class TrainingHubScreen extends StatelessWidget {
  const TrainingHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final n = g.trainingPlayers.length, e = g.trainingExercises.length;
    Widget side(String title, GameIcons icon, String status, String button, String route) => Panel(
          title: title,
          expandBody: true,
          child: Padding(
            padding: const EdgeInsets.all(T.spaceMd),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              GameIcon(icon, size: 72, color: T.panelHeaderRaised),
              Text(status, style: AppText.rowStrong),
              AppButton.primary(button, onPressed: () => Navigator.of(context).pushNamed(route)),
            ]),
          ),
        );

    return RailScaffold(
      selected: NavItem.training,
      title: 'Training',
      icon: GameIcons.whistle,
      trailing: const [ChipBar()],
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: side('Players', GameIcons.shirt, '$n selected', 'Choose players', '/training/players')),
        const SizedBox(width: T.spaceMd),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('Pick players and up to ${g.maxExercises} exercises, then start the session.',
                textAlign: TextAlign.center, style: AppText.onDark),
            const SizedBox(height: T.spaceSm),
            Text(e == 0 ? 'No exercises yet' : 'Each player uses ${g.sessionCostPerPlayer}% condition',
                style: AppText.onDarkMuted),
            const SizedBox(height: T.spaceMd),
            AppButton.primary('Start training',
                onPressed: g.canTrain ? () => showTrainingResult(context, g.startTraining()) : null),
          ]),
        ),
        const SizedBox(width: T.spaceMd),
        Expanded(
            child: side('Exercises', GameIcons.whistle,
                e == 0 ? '0/${g.maxExercises}' : '$e/${g.maxExercises} · -${g.sessionCostPerPlayer}% condition',
                'Choose exercises', '/training/exercises')),
      ]),
    );
  }
}

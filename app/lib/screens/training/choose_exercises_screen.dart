import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_card.dart';
import '../../ui/chip_bar.dart';
import '../../ui/game_icon.dart';
import '../../ui/primary_button.dart';
import '../../ui/screen_header.dart';
import '../../ui/stadium_background.dart';
import '../../ui/tag_chip.dart';
import '../player/player_status_tabs.dart' show skillLabel;

const _categoryLabels = ['Attack', 'Defence', 'Physical'];
const _categoryIcons = [GameIcons.soccerKick, GameIcons.soccerField, GameIcons.cycle];
const intensityLabels = {
  Intensity.easy: 'Easy',
  Intensity.medium: 'Medium',
  Intensity.hard: 'Hard',
  Intensity.veryHard: 'Very hard',
};

/// Tap cards to fill up to 6 slots; tap a slot to empty it.
class ChooseExercisesScreen extends StatefulWidget {
  const ChooseExercisesScreen({super.key});

  @override
  State<ChooseExercisesScreen> createState() => _ChooseExercisesScreenState();
}

class _ChooseExercisesScreenState extends State<ChooseExercisesScreen> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final b = g.data.balance;
    final chosen = g.trainingExercises;
    final cards = g.data.training.inCategory(ExerciseCategory.values[tab]);

    return Scaffold(
      body: StadiumBackground(
        child: SafeArea(
          child: Column(children: [
            ScreenHeader(
              title: 'Choose exercises',
              icon: GameIcons.whistle,
              onBack: () => Navigator.of(context).pop(),
              trailing: const [ChipBar()],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: DarkTabs(labels: _categoryLabels, selected: tab, width: 120, onSelect: (i) => setState(() => tab = i)),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final e in cards)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Semantics(
                          container: true,
                          button: true,
                          label: 'Add ${e.name}',
                          child: GestureDetector(
                            onTap: () => g.addExercise(e.id),
                            behavior: HitTestBehavior.opaque,
                            child: AppCard(
                              highlight: chosen.contains(e),
                              padding: const EdgeInsets.all(T.spaceSm),
                              child: ExcludeSemantics(child: Column(children: [
                                GameIcon(_categoryIcons[tab], size: 40, color: T.panelHeaderRaised),
                                const SizedBox(height: 4),
                                Text(e.name.toUpperCase(),
                                    textAlign: TextAlign.center, style: barlow(T.fontBody, 800, color: T.resultLoss)),
                                const SizedBox(height: 2),
                                Expanded(
                                  child: Text(e.skills.map(skillLabel).join(', '),
                                      textAlign: TextAlign.center, style: AppText.row),
                                ),
                                TagChip('${intensityLabels[e.intensity]} · -${e.cost(b)}%'),
                              ])),
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: SizedBox(
                height: 64,
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < g.maxExercises; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: i < chosen.length ? _Slot.filled(chosen[i].name, () => g.removeExerciseAt(i)) : const _Slot.empty(),
                      ),
                    ),
                  Container(
                    width: 220,
                    padding: const EdgeInsets.symmetric(horizontal: T.spaceSm),
                    decoration: charcoalDecoration(raised: true),
                    child: Row(children: [
                      Expanded(
                        child: Text('CONDITION\n-${g.sessionCostPerPlayer}%',
                            style: barlow(T.fontLabel, 800, color: T.inkOnDark, height: 1.1)),
                      ),
                      AppButton.primary('Done', expand: false, onPressed: () => Navigator.of(context).pop()),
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

class _Slot extends StatelessWidget {
  final String? name;
  final VoidCallback? onRemove;
  const _Slot.filled(String this.name, VoidCallback this.onRemove);
  const _Slot.empty()
      : name = null,
        onRemove = null;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: name != null,
        label: name == null ? 'Empty slot' : 'Remove $name',
        child: GestureDetector(
          onTap: onRemove,
          behavior: HitTestBehavior.opaque,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: name == null ? charcoalDecoration() : rowDecoration(highlight: true),
            child: ExcludeSemantics(
              child: Text(name ?? 'Empty', textAlign: TextAlign.center, maxLines: 2,
                  style: name == null ? AppText.onDarkMuted : AppText.rowStrong),
            ),
          ),
        ),
      );
}

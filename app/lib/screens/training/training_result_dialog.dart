import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_card.dart';
import '../../ui/primary_button.dart';
import '../../ui/tag_chip.dart';
import '../player/player_status_tabs.dart' show skillLabel;

Future<void> showTrainingResult(BuildContext context, TrainingReport report) =>
    showDialog(context: context, builder: (_) => TrainingResultDialog(report));

/// Per player: skills gained and condition before → after, or why he was skipped.
class TrainingResultDialog extends StatelessWidget {
  final TrainingReport report;
  const TrainingResultDialog(this.report, {super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    return Dialog(
      backgroundColor: T.stadiumNight,
      insetPadding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusLg)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PanelHeader(report.anyTrained ? 'Training complete' : 'Nobody could train'),
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(T.spaceSm), children: [
              for (final r in report.players)
                Container(
                  height: T.rowHeight,
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(horizontal: T.spaceMd),
                  decoration: rowDecoration(),
                  child: Row(children: [
                    SizedBox(
                        width: 170,
                        child: Text(g.playersById[r.playerId]?.name ?? r.playerId,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.rowStrong)),
                    Expanded(
                      child: Wrap(spacing: 4, runSpacing: 2, children: [
                        if (r.skipped != null)
                          TagChip.danger(r.skipped == SkipReason.injured ? 'Injured' : 'Too tired')
                        else if (r.gains.isEmpty)
                          Text('No gain', style: AppText.rowMuted)
                        else
                          for (final e in r.gains.entries) TagChip.win('+${e.value} ${skillLabel(e.key)}'),
                      ]),
                    ),
                    if (r.skipped == null) ...[
                      Text('${r.conditionBefore}%', style: AppText.row),
                      const Icon(Icons.arrow_forward, size: 16, color: T.inkMuted),
                      Text('${r.conditionAfter}%', style: AppText.rowStrong),
                    ],
                  ]),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(T.spaceMd, 0, T.spaceMd, T.spaceMd),
            child: AppButton.primary('Done', onPressed: () => Navigator.of(context).pop()),
          ),
        ]),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../game/live_match_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/info_pill.dart';
import '../../ui/primary_button.dart';

/// Header controls of the match screen: the minute, Cancel and Confirm on the lineup and tactics
/// pages, and the way out at full time. There is no pause, speed or skip: the match runs on its own.
class MatchControls extends StatelessWidget {
  final LiveMatchController c;
  final bool editing;
  final VoidCallback onDone;
  final VoidCallback onConfirm;
  const MatchControls({super.key, required this.c, required this.editing, required this.onDone, required this.onConfirm});

  @override
  Widget build(BuildContext context) {
    if (c.finished) {
      return AppButton.primary(c.friendly ? 'Back to friends' : 'See result', expand: false, compact: true, onPressed: onDone);
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      InfoPill("${c.minute}'", color: T.accentNeon),
      if (editing) ...[
        const SizedBox(width: 6),
        AppButton.secondary('Cancel', expand: false, compact: true, onPressed: c.draft.dirty ? c.draft.cancel : null),
        const SizedBox(width: 6),
        AppButton.primary('Confirm', expand: false, compact: true, onPressed: c.draft.dirty ? onConfirm : null),
      ],
    ]);
  }
}

/// Minute box and a progress bar carrying the latest commentary line, like the original design.
class MinuteBar extends StatelessWidget {
  final int minute, endMinute;
  final String text;
  const MinuteBar({super.key, required this.minute, required this.endMinute, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        height: 40,
        decoration: charcoalDecoration(radius: T.radiusSm),
        child: Row(children: [
          Container(
            width: 54,
            alignment: Alignment.center,
            color: T.panelRowTop,
            child: Text("$minute'", style: barlow(T.fontBody, 800, color: T.inkStrong)),
          ),
          Expanded(
            child: Stack(children: [
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: endMinute == 0 ? 0 : (minute / endMinute).clamp(0.0, 1.0),
                  child: const ColoredBox(color: T.resultInfo),
                ),
              ),
              Center(child: Text(text.toUpperCase(), style: barlow(T.fontBody, 800, color: T.inkOnDark), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
          ),
        ]),
      );
}

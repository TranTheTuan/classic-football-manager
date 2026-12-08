import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Dark dialog with a neon title and compact buttons, centred in one row or, when [stacked], one above
/// the other at full width; buttons are spaced apart.
class AppDialog extends StatelessWidget {
  final String title;
  final Widget? content;
  final List<Widget> actions;
  final bool stacked;
  const AppDialog({super.key, required this.title, this.content, required this.actions, this.stacked = false});

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: T.panelHeader,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        title: Center(heightFactor: 1, child: Text(title, style: AppText.heading, textAlign: TextAlign.center)),
        content: content,
        actionsPadding: const EdgeInsets.fromLTRB(T.spaceLg, 0, T.spaceLg, T.spaceLg),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          Flex(
            direction: stacked ? Axis.vertical : Axis.horizontal,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: stacked ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
            children: [
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(width: T.spaceSm, height: T.spaceSm),
                actions[i],
              ],
            ],
          ),
        ],
      );
}

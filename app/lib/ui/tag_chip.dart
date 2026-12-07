import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Small bevelled label (default gold with dark ink).
class TagChip extends StatelessWidget {
  final String text;
  final Color background, foreground;
  const TagChip(this.text, {super.key, this.background = T.accentGold, this.foreground = T.inkStrong});

  const TagChip.danger(this.text, {super.key})
      : background = T.resultLoss,
        foreground = T.inkOnDark;

  const TagChip.win(this.text, {super.key})
      : background = T.resultWin,
        foreground = T.inkOnDark;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(background, T.inkOnDark, 0.3)!, background]),
          borderRadius: BorderRadius.circular(T.radiusSm),
          border: Border.all(color: Color.lerp(background, T.inkStrong, 0.35)!),
        ),
        child: Text(text.toUpperCase(), style: barlow(T.fontCaption + 1, 800, color: foreground, spacing: 0.3)),
      );
}

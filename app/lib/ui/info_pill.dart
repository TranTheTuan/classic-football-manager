import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Charcoal box with an uppercase value, for header readouts (formation, strength, saved).
class InfoPill extends StatelessWidget {
  final String text;
  final Color color;
  final Widget? leading, trailing;
  const InfoPill(this.text, {super.key, this.color = T.inkOnDark, this.leading, this.trailing});

  @override
  Widget build(BuildContext context) => Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: charcoalDecoration(raised: true),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (leading != null) Padding(padding: const EdgeInsets.only(right: 8), child: leading),
          Text(text.toUpperCase(), style: barlow(T.fontBody, 700, color: color, spacing: 0.4)),
          ?trailing,
        ]),
      );
}

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// W, D or L as a small two-tone square in the result colors.
class ResultChip extends StatelessWidget {
  final String result; // 'W' | 'D' | 'L'
  const ResultChip(this.result, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = switch (result) { 'W' => T.resultWin, 'D' => T.resultDraw, _ => T.resultLoss };
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: raisedDecoration(Color.lerp(color, T.inkOnDark, 0.15)!, color, Color.lerp(color, T.inkStrong, 0.2)!, split: 0.6),
      child: Text(result, style: barlow(T.fontBody, 800, color: result == 'D' ? T.inkStrong : T.inkOnDark)),
    );
  }
}

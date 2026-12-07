import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// W, D or L as a small bevelled square in the result colors.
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
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, T.inkOnDark, 0.25)!, color]),
        borderRadius: BorderRadius.circular(T.radiusSm),
        boxShadow: raisedShadow,
      ),
      child: Text(result, style: barlow(T.fontBody, 800, color: result == 'D' ? T.inkStrong : T.inkOnDark)),
    );
  }
}

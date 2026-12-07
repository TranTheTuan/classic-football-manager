import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Night stadium: deep navy to floodlit blue, with a row of soft floodlights along the top.
class StadiumBackground extends StatelessWidget {
  final Widget child;
  const StadiumBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [T.stadiumNight, T.stadiumGlow]),
        ),
        child: CustomPaint(painter: _Floodlights(), child: child),
      );
}

class _Floodlights extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    for (var i = 0; i < 18; i++) {
      final x = s.width * (0.2 + i * 0.045);
      final y = 34 + 10 * (1 - ((i - 9).abs() / 9)) * -1 + 10;
      final glow = Paint()..shader = RadialGradient(colors: [T.stadiumLight.withValues(alpha: 0.35), T.stadiumLight.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: Offset(x, y), radius: 16));
      canvas.drawCircle(Offset(x, y), 16, glow);
      canvas.drawCircle(Offset(x, y), 3.5, Paint()..color = T.stadiumLight.withValues(alpha: 0.7));
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

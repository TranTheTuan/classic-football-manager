import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'club_kit.dart';

/// Club shield in the club's kit colors with the club's initial.
class Crest extends StatelessWidget {
  final String clubId, name;
  final double size;
  const Crest({super.key, required this.clubId, required this.name, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final kit = Kit.of(clubId);
    return SizedBox(
      width: size,
      height: size * 1.12,
      child: CustomPaint(
        painter: _Shield(kit),
        child: Center(
          child: Padding(
            padding: EdgeInsets.only(bottom: size * 0.1),
            child: Text(name.isEmpty ? '?' : name[0], style: barlow(size * 0.5, 800, color: kit.ink, height: 1)),
          ),
        ),
      ),
    );
  }
}

class _Shield extends CustomPainter {
  final Kit kit;
  _Shield(this.kit);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final shield = Path()
      ..moveTo(.08 * w, .1 * h)
      ..quadraticBezierTo(.5 * w, 0, .92 * w, .1 * h)
      ..lineTo(.92 * w, .5 * h)
      ..quadraticBezierTo(.88 * w, .82 * h, .5 * w, h)
      ..quadraticBezierTo(.12 * w, .82 * h, .08 * w, .5 * h)
      ..close();
    canvas.drawShadow(shield, T.inkStrong, 2, false);
    canvas.drawPath(shield, Paint()..color = kit.trim);
    final inner = shield.transform((Matrix4.identity()
          ..translateByDouble(.5 * w, .5 * h, 0, 1)
          ..scaleByDouble(.8, .8, 1, 1)
          ..translateByDouble(-.5 * w, -.5 * h, 0, 1))
        .storage);
    canvas.drawPath(inner, Paint()..color = kit.body);
    canvas.drawPath(
        shield,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [T.inkOnDark.withValues(alpha: 0.3), T.inkOnDark.withValues(alpha: 0)],
          ).createShader(Offset.zero & s));
  }

  @override
  bool shouldRepaint(_Shield old) => old.kit != kit;
}

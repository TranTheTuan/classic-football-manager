import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../game/game_scope.dart';
import 'club_kit.dart';
import 'kit_store_catalog.dart';

/// Club crest with the club's initial: the user's chosen store crest, else the generated
/// shield in the club's kit colors. [design] overrides the lookup (store cards).
class Crest extends StatelessWidget {
  final String clubId, name;
  final double size;
  final CrestDesign? design;
  const Crest({super.key, required this.clubId, required this.name, this.size = 44, this.design});

  @override
  Widget build(BuildContext context) {
    final d = design ?? GameScope.maybeOf(context)?.crestFor(clubId) ?? crestsFor(clubId).first;
    final kit = d.kit;
    return SizedBox(
      width: size,
      height: size * 1.12,
      child: CustomPaint(
        painter: _Shield(kit, d.shape),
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
  final CrestShape shape;
  _Shield(this.kit, this.shape);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final shield = switch (shape) {
      CrestShape.shield => Path()
        ..moveTo(.08 * w, .1 * h)
        ..quadraticBezierTo(.5 * w, 0, .92 * w, .1 * h)
        ..lineTo(.92 * w, .5 * h)
        ..quadraticBezierTo(.88 * w, .82 * h, .5 * w, h)
        ..quadraticBezierTo(.12 * w, .82 * h, .08 * w, .5 * h)
        ..close(),
      CrestShape.round => Path()..addOval(Rect.fromCircle(center: Offset(.5 * w, .5 * h), radius: .46 * w)),
      CrestShape.diamond => Path()
        ..moveTo(.5 * w, .02 * h)
        ..lineTo(.98 * w, .5 * h)
        ..lineTo(.5 * w, .98 * h)
        ..lineTo(.02 * w, .5 * h)
        ..close(),
    };
    canvas.drawShadow(shield, T.inkStrong, 2, false);
    canvas.drawPath(
        shield,
        Paint()..color = kit.trim);
    final inner = shield.transform((Matrix4.identity()
          ..translateByDouble(.5 * w, .5 * h, 0, 1)
          ..scaleByDouble(.8, .8, 1, 1)
          ..translateByDouble(-.5 * w, -.5 * h, 0, 1))
        .storage);
    canvas.drawPath(
        inner,
        Paint()..color = kit.body);
    canvas.drawPath(inner, Paint()
      ..color = T.inkStrong.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2);
    canvas.drawPath(shield, Paint()
      ..color = T.inkStrong.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2);
  }

  @override
  bool shouldRepaint(_Shield old) => old.kit != kit || old.shape != shape;
}

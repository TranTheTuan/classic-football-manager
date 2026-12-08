import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

enum KitPattern { plain, stripes, hoops, sash, halves }

/// A club's kit, derived from its id so it is stable across sessions.
class Kit {
  final Color body, trim;
  final KitPattern pattern;
  const Kit(this.body, this.trim, this.pattern);

  /// Light kits get dark ink for numbers and initials.
  Color get ink => body.computeLuminance() > 0.45 ? T.inkStrong : T.inkOnDark;

  factory Kit.of(String clubId) {
    var h = 0;
    for (final c in clubId.codeUnits) {
      h = (h * 31 + c) & 0x7FFFFFFF;
    }
    final body = T.kit[h % T.kit.length];
    var trim = T.kit[(h ~/ 7) % T.kit.length];
    // Trim must stand out from the body.
    if ((body.computeLuminance() - trim.computeLuminance()).abs() < 0.2) {
      trim = body.computeLuminance() > 0.45 ? T.kit[5] : T.kit[3];
    }
    return Kit(body, trim, KitPattern.values[(h ~/ 97) % KitPattern.values.length]);
  }
}

/// Football shirt drawn in a club's kit, with an optional number.
class KitShirt extends StatelessWidget {
  final Kit kit;
  final double size;
  final String? number;
  const KitShirt(this.kit, {super.key, this.size = 40, this.number});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _ShirtPainter(kit),
          child: number == null
              ? null
              : Padding(
                  padding: EdgeInsets.only(top: size * 0.22),
                  child: Center(
                    child: Text(number!,
                        style: barlow(size * 0.4, 800, color: T.inkOnDark, height: 1).copyWith(shadows: [
                          for (final o in const [Offset(1, 1), Offset(-1, 1), Offset(1, -1), Offset(-1, -1)])
                            Shadow(color: T.inkStrong, offset: o),
                        ])),
                  ),
                ),
        ),
      );
}

class _ShirtPainter extends CustomPainter {
  final Kit kit;
  _ShirtPainter(this.kit);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    Offset p(double x, double y) => Offset(x * w, y * h);
    final shirt = Path()
      ..moveTo(.32 * w, .08 * h)
      ..lineTo(.12 * w, .15 * h)
      ..lineTo(.0, .38 * h)
      ..lineTo(.15 * w, .47 * h)
      ..lineTo(.21 * w, .39 * h)
      ..lineTo(.21 * w, .95 * h)
      ..lineTo(.79 * w, .95 * h)
      ..lineTo(.79 * w, .39 * h)
      ..lineTo(.85 * w, .47 * h)
      ..lineTo(w, .38 * h)
      ..lineTo(.88 * w, .15 * h)
      ..lineTo(.68 * w, .08 * h)
      ..quadraticBezierTo(.5 * w, .2 * h, .32 * w, .08 * h)
      ..close();
    canvas.drawShadow(shirt, T.inkStrong, 2, false);
    canvas.save();
    canvas.clipPath(shirt);
    canvas.drawRect(Offset.zero & s, Paint()..color = kit.body);
    final trim = Paint()..color = kit.trim;
    switch (kit.pattern) {
      case KitPattern.plain:
        break;
      case KitPattern.stripes:
        for (var x = .27; x < .8; x += .16) {
          canvas.drawRect(Rect.fromLTWH(x * w, 0, .08 * w, h), trim);
        }
      case KitPattern.hoops:
        for (var y = .3; y < 1; y += .2) {
          canvas.drawRect(Rect.fromLTWH(0, y * h, w, .1 * h), trim);
        }
      case KitPattern.sash:
        canvas.drawPath(
            Path()
              ..moveTo(.2 * w, .25 * h)
              ..lineTo(.36 * w, .15 * h)
              ..lineTo(.82 * w, .9 * h)
              ..lineTo(.66 * w, 1.0 * h)
              ..close(),
            trim);
      case KitPattern.halves:
        canvas.drawRect(Rect.fromLTWH(.5 * w, 0, .5 * w, h), trim);
    }
    // Sleeve cuffs and collar in the trim color.
    final cuff = Paint()
      ..color = kit.trim
      ..strokeWidth = .06 * w;
    canvas.drawLine(p(.0, .38), p(.15, .47), cuff);
    canvas.drawLine(p(1, .38), p(.85, .47), cuff);
    // Fabric: darker toward the sides (the cloth turns away), light from the top left.
    canvas.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = LinearGradient(colors: [
            T.inkStrong.withValues(alpha: 0.35),
            T.inkStrong.withValues(alpha: 0),
            T.inkStrong.withValues(alpha: 0),
            T.inkStrong.withValues(alpha: 0.35),
          ], stops: const [0, 0.3, 0.7, 1])
              .createShader(Offset.zero & s));
    canvas.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [T.inkOnDark.withValues(alpha: 0.3), T.inkOnDark.withValues(alpha: 0), T.inkStrong.withValues(alpha: 0.2)],
          ).createShader(Offset.zero & s));
    canvas.restore();
    canvas.drawPath(
        Path()
          ..moveTo(.32 * w, .08 * h)
          ..quadraticBezierTo(.5 * w, .2 * h, .68 * w, .08 * h),
        Paint()
          ..color = kit.trim
          ..style = PaintingStyle.stroke
          ..strokeWidth = .05 * w);
    canvas.drawPath(
        shirt,
        Paint()
          ..color = T.inkStrong.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(_ShirtPainter old) => old.kit != kit;
}

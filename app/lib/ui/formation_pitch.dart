import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Horizontal pitch, own goal on the left. Slots come from the formation hints:
/// depth (hint y) runs left to right, lateral hint x runs top to bottom (a player's left is up).
class FormationPitch extends StatelessWidget {
  final Formation formation;
  final Widget Function(BuildContext context, int slot) slotBuilder;
  final double slotSize;
  final bool mirror;
  final double depthScale;
  /// Optional second team, drawn mirrored on the right half.
  final Formation? awayFormation;
  final Widget Function(BuildContext context, int slot)? awaySlotBuilder;
  /// When set, each home slot is keyed by `keyOf(slot)` (a player id) and glides to its new slot
  /// when that player moves. [startAt] gives, for a key, a global point to draw its centre at first
  /// (where the user dropped it); once it returns null the child glides from there to its slot.
  final String Function(int slot)? keyOf;
  final Offset? Function(String key)? startAt;

  const FormationPitch({
    super.key,
    required this.formation,
    required this.slotBuilder,
    this.slotSize = 60,
    this.mirror = false,
    this.depthScale = 0.86,
    this.awayFormation,
    this.awaySlotBuilder,
    this.keyOf,
    this.startAt,
  });

  /// Fractions (0-1) of the pitch for a slot's center: (left, top).
  static (double, double) place(Slot s, {bool mirror = false, double depthScale = 0.8}) {
    final depth = 0.07 + s.y / 100 * depthScale;
    // Formation hints span about x 10-90, so stretch them to the pitch height.
    final lateral = (0.06 + (s.x - 10) / 80 * 0.88).clamp(0.06, 0.94);
    return mirror ? (1 - depth, 1 - lateral) : (depth, lateral);
  }

  @override
  Widget build(BuildContext pitchContext) => Container(
        decoration: BoxDecoration(
          color: T.pitchGrassDark,
          borderRadius: BorderRadius.circular(T.radiusMd),
          border: Border.all(color: T.panelHeader, width: 2),
          boxShadow: raisedShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(builder: (context, c) {
          return Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: CustomPaint(painter: _Markings())),
            for (final (f, build, flip, home) in [
              (formation, slotBuilder, mirror, true),
              if (awayFormation != null) (awayFormation!, awaySlotBuilder!, true, false),
            ])
              for (var i = 0; i < f.slots.length; i++)
                Builder(
                  key: home && keyOf != null ? ValueKey(keyOf!(i)) : null,
                  builder: (context) {
                    final (l, t) = place(f.slots[i], mirror: flip, depthScale: depthScale);
                    final key = home ? keyOf?.call(i) : null;
                    final from = key == null ? null : startAt?.call(key);
                    final box = from == null ? null : pitchContext.findRenderObject() as RenderBox?;
                    final at = box == null || !box.hasSize ? null : box.globalToLocal(from!);
                    return AnimatedPositioned(
                      duration: key == null || at != null ? Duration.zero : motion(context, T.motionSlow),
                      curve: T.easeOut,
                      left: (at?.dx ?? l * c.maxWidth) - slotSize / 2,
                      top: (at?.dy ?? t * c.maxHeight) - slotSize / 2,
                      width: slotSize,
                      height: slotSize,
                      child: build(context, i),
                    );
                  },
                ),
          ]);
        }),
      );
}

/// Mowed grass stripes plus the full set of markings, with the goals at both ends.
class _Markings extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    const bands = 12;
    final bw = s.width / bands;
    for (var i = 0; i < bands; i++) {
      canvas.drawRect(Rect.fromLTWH(i * bw, 0, bw + 0.5, s.height), Paint()..color = i.isEven ? T.pitchGrassLight : T.pitchGrassDark);
    }
    // Light falloff towards the edges.
    canvas.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = RadialGradient(radius: 0.9, colors: [T.inkOnDark.withValues(alpha: 0.08), T.inkStrong.withValues(alpha: 0.22)])
              .createShader(Offset.zero & s));
    final p = Paint()
      ..color = T.pitchLine.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    const m = 10.0; // margin to the touchline
    final f = Rect.fromLTRB(m, m, s.width - m, s.height - m);
    canvas.drawRect(f, p);
    canvas.drawLine(Offset(s.width / 2, f.top), Offset(s.width / 2, f.bottom), p);
    canvas.drawCircle(s.center(Offset.zero), f.height * 0.17, p);
    canvas.drawCircle(s.center(Offset.zero), 3, p..style = PaintingStyle.fill);
    p.style = PaintingStyle.stroke;
    final boxW = f.width * 0.15, boxH = f.height * 0.56, smallW = f.width * 0.055, smallH = f.height * 0.28;
    for (final left in [true, false]) {
      final x = left ? f.left : f.right;
      final dir = left ? 1.0 : -1.0;
      canvas.drawRect(Rect.fromLTRB(x, f.center.dy - boxH / 2, x + dir * boxW, f.center.dy + boxH / 2), p);
      canvas.drawRect(Rect.fromLTRB(x, f.center.dy - smallH / 2, x + dir * smallW, f.center.dy + smallH / 2), p);
      canvas.drawArc(Rect.fromCircle(center: Offset(x + dir * boxW * 0.72, f.center.dy), radius: f.height * 0.14),
          left ? -0.9 : 3.14159 - 0.9, 1.8, false, p);
      // Goal with a net.
      final goal = Rect.fromLTRB(x, f.center.dy - f.height * 0.09, x - dir * (m - 2), f.center.dy + f.height * 0.09);
      canvas.drawRect(goal, Paint()..color = T.inkOnDark.withValues(alpha: 0.35));
      canvas.drawRect(goal, p);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

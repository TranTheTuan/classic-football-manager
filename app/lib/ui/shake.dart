import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Shakes its child sideways (0, -6, 6, -4, 4, 0 px over 300 ms) each time [tick] changes to a
/// new non-zero value: "this move is not allowed". Instant (no shake) under reduced motion.
class Shake extends StatefulWidget {
  final int tick;
  final Widget child;
  const Shake({super.key, required this.tick, required this.child});

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  static final _x = TweenSequence<double>([
    for (final (a, b) in const [(0.0, -6.0), (-6.0, 6.0), (6.0, -4.0), (-4.0, 4.0), (4.0, 0.0)])
      TweenSequenceItem(tween: Tween(begin: a, end: b), weight: 1),
  ]);

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (widget.tick != old.tick && widget.tick != 0 && motion(context, c.duration!) != Duration.zero) c.forward(from: 0);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, child) => Transform.translate(offset: Offset(c.isAnimating ? _x.evaluate(c) : 0, 0), child: child),
        child: widget.child,
      );
}

/// Fades and grows its child from 0.8 to full size when first built with [play] set: a player
/// arriving in a slot or a bench card. Built without [play], it shows the child as is.
class Entrance extends StatefulWidget {
  final bool play;
  final Widget child;
  const Entrance({super.key, required this.play, required this.child});

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: T.motionBase, value: 1);
  late final t = CurvedAnimation(parent: c, curve: T.easeOut);

  var _checked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_checked) return; // only the first build may play
    _checked = true;
    if (widget.play && motion(context, T.motionBase) != Duration.zero) c.forward(from: 0);
  }

  @override
  void dispose() {
    t.dispose();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: t,
        child: ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(t), child: widget.child),
      );
}

/// A gold ring that grows and fades around its child once the swap motion has landed, each time
/// [tick] becomes a new non-zero value (also on first build): "the move worked".
class LandingPulse extends StatefulWidget {
  final int tick;
  final Widget child;
  const LandingPulse({super.key, required this.tick, required this.child});

  @override
  State<LandingPulse> createState() => _LandingPulseState();
}

class _LandingPulseState extends State<LandingPulse> with SingleTickerProviderStateMixin {
  // the ring starts when the glide (motionSlow) ends
  late final c = AnimationController(vsync: this, duration: T.motionSlow + const Duration(milliseconds: 380));
  late final ring = CurvedAnimation(parent: c, curve: Interval(T.motionSlow.inMilliseconds / c.duration!.inMilliseconds, 1, curve: T.easeOut));

  void _play() {
    if (motion(context, T.motionSlow) != Duration.zero) c.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.tick != 0 && c.value == 0 && !c.isAnimating) _play();
  }

  @override
  void didUpdateWidget(LandingPulse old) {
    super.didUpdateWidget(old);
    if (widget.tick != old.tick && widget.tick != 0) _play();
  }

  @override
  void dispose() {
    ring.dispose();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        widget.child,
        IgnorePointer(
          child: AnimatedBuilder(
            animation: ring,
            builder: (_, _) => ring.value == 0 || ring.value == 1
                ? const SizedBox.shrink()
                : Transform.scale(
                    scale: 0.8 + 0.5 * ring.value,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: T.accentGold.withValues(alpha: 1 - ring.value), width: 3),
                      ),
                    ),
                  ),
          ),
        ),
      ]);
}

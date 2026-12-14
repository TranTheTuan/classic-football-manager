import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Small round arrow badge for a substitution: green and up for the player who came on, red and
/// down for the one who went off.
class SwapBadge extends StatelessWidget {
  final bool up;
  const SwapBadge.on({super.key}) : up = true;
  const SwapBadge.off({super.key}) : up = false;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: up ? 'Substituted on' : 'Substituted off',
        excludeSemantics: true,
        child: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: up ? T.resultWin : T.resultLoss,
            border: Border.all(color: T.inkOnDark, width: 1.5),
          ),
          child: Icon(up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 13, color: T.inkOnDark),
        ),
      );
}

/// Gold ring that lights a player taking part in an unconfirmed change.
class SwapGlow extends StatelessWidget {
  final Widget child;
  final bool circle;
  const SwapGlow({super.key, required this.child, this.circle = true});

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        // The ring is painted over the child's box, so it never changes the child's layout.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: circle ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: circle ? null : BorderRadius.circular(T.radiusSm),
                color: T.accentGold.withValues(alpha: 0.25),
                border: Border.all(color: T.accentGold, width: 3),
                boxShadow: [BoxShadow(color: T.accentGold.withValues(alpha: 0.7), blurRadius: 10)],
              ),
            ),
          ),
        ),
        child,
      ]);
}

import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

Color positionColor(Position p) => switch (p) {
      Position.gk => T.positionGk,
      Position.def => T.positionDef,
      Position.mid => T.positionMid,
      Position.fwd => T.positionFwd,
    };

/// Bevelled chip with the position letters in dark ink (letters always shown, never color alone).
class PositionBadge extends StatelessWidget {
  final Position position;
  final String? label;
  const PositionBadge(this.position, {super.key, this.label});

  @override
  Widget build(BuildContext context) {
    final c = positionColor(position);
    return Container(
      constraints: const BoxConstraints(minWidth: 36),
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(c, T.inkOnDark, 0.4)!, c]),
        borderRadius: BorderRadius.circular(T.radiusMd),
        border: Border.all(color: Color.lerp(c, T.inkStrong, 0.45)!),
      ),
      child: Center(widthFactor: 1, child: Text(label ?? position.name.toUpperCase(), style: barlow(T.fontLabel, 800, color: T.inkStrong))),
    );
  }
}

import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'club_kit.dart';
import 'position_badge.dart';

/// Player on the pitch: shirt in the club kit with the squad number, slot chip, name on a dark tag.
class PlayerMarker extends StatelessWidget {
  final String label, name;
  final Position position;
  final Kit kit;
  final String? number;

  const PlayerMarker({super.key, required this.label, required this.name, required this.position, required this.kit, this.number});

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Stack(clipBehavior: Clip.none, children: [
          KitShirt(kit, size: 36, number: number),
          Positioned(
            right: -14,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: positionColor(position),
                borderRadius: BorderRadius.circular(T.radiusSm),
                border: Border.all(color: T.panelHeader),
              ),
              child: Text(label, style: barlow(10, 800, color: T.inkStrong, height: 1.2)),
            ),
          ),
        ]),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(color: T.panelHeader.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(T.radiusSm)),
          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: barlow(12, 700, color: T.inkOnDark, height: 1.25)),
        ),
      ]);
}

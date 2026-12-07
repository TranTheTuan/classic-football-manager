import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Overall rating as 0-5 stars in half steps: 40 or less is half a star, 90 or more is five.
double starsFor(int overall) => ((overall - 35).clamp(5, 55) / 55 * 10).round() / 2;

class StarRating extends StatelessWidget {
  final int overall;
  final double size;
  const StarRating(this.overall, {super.key, this.size = 16});

  @override
  Widget build(BuildContext context) {
    final s = starsFor(overall);
    return Semantics(
      label: '$s stars',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 5; i++)
          Icon(
            s >= i + 1 ? Icons.star_rounded : (s > i ? Icons.star_half_rounded : Icons.star_outline_rounded),
            size: size,
            color: s > i ? T.accentGold : T.inkMuted,
            shadows: s > i ? [Shadow(color: T.accentGoldEdge, offset: const Offset(0, 1))] : null,
          ),
      ]),
    );
  }
}

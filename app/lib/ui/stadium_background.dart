import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Night stadium: deep navy to blue, nothing else.
class StadiumBackground extends StatelessWidget {
  final Widget child;
  const StadiumBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [T.stadiumNight, T.stadiumGlow]),
        ),
        child: child,
      );
}

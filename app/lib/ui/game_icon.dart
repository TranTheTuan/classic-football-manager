import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Icons from game-icons.net (CC BY 3.0, see assets/icons/CREDITS.txt), tinted to one color.
enum GameIcons { house, shirt, trophyCup, soccerBall, whistle, bandageRoll, cycle, soccerKick, soccerField, firstAidKit, sun, heartBeats, gavel, shield, tie }

class GameIcon extends StatelessWidget {
  final GameIcons icon;
  final double size;
  final Color color;
  const GameIcon(this.icon, {super.key, this.size = 24, this.color = T.inkOnDark});

  static String _file(GameIcons i) =>
      'assets/icons/${i.name.replaceAllMapped(RegExp('[A-Z]'), (m) => '-${m[0]!.toLowerCase()}')}.svg';

  @override
  Widget build(BuildContext context) => SvgPicture.asset(_file(icon),
      width: size, height: size, colorFilter: ColorFilter.mode(color, BlendMode.srcIn));
}

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'crest.dart';

/// Charcoal scoreboard: crests and names, score digits in recessed neon boxes.
class ScoreHeader extends StatelessWidget {
  final String homeId, homeName, awayId, awayName;
  final int home, away;
  const ScoreHeader(
      {super.key, required this.homeId, required this.homeName, required this.awayId, required this.awayName, required this.home, required this.away});

  Widget _digit(int v) => Container(
        width: 40,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [T.panelHeader, T.panelHeaderRaised]),
          borderRadius: BorderRadius.circular(T.radiusMd),
          border: Border.all(color: T.inkStrong, width: 2),
        ),
        child: Text('$v', style: barlow(34, 800, color: T.accentNeon, height: 1)),
      );

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: charcoalDecoration(raised: true),
        child: Row(children: [
          Crest(clubId: homeId, name: homeName, size: 30),
          const SizedBox(width: 8),
          Expanded(child: Text(homeName.toUpperCase(), style: barlow(T.fontBody + 1, 800, color: T.inkOnDark), overflow: TextOverflow.ellipsis)),
          Semantics(
            label: '$home – $away',
            excludeSemantics: true,
            child: Row(key: const Key('score'), children: [
              _digit(home),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: Text(':', style: barlow(30, 800, color: T.inkOnDark))),
              _digit(away),
            ]),
          ),
          Expanded(
              child: Text(awayName.toUpperCase(),
                  style: barlow(T.fontBody + 1, 800, color: T.inkOnDark), textAlign: TextAlign.end, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          Crest(clubId: awayId, name: awayName, size: 30),
        ]),
      );
}

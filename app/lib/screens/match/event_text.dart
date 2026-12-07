import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import '../../ui/game_icon.dart';

enum EventGlyph { goal, chance, yellow, red, injury, sub, whistle, other }

class EventLine {
  final EventGlyph glyph;
  final String title, subtitle;
  final bool goal;
  const EventLine(this.glyph, this.title, this.subtitle, {this.goal = false});

  Widget iconWidget(double size) => switch (glyph) {
        EventGlyph.goal => GameIcon(GameIcons.soccerBall, size: size, color: T.inkStrong),
        EventGlyph.chance => GameIcon(GameIcons.soccerKick, size: size, color: T.inkMuted),
        EventGlyph.injury => GameIcon(GameIcons.bandageRoll, size: size, color: T.resultLoss),
        EventGlyph.sub => GameIcon(GameIcons.cycle, size: size, color: T.resultInfo),
        EventGlyph.whistle => GameIcon(GameIcons.whistle, size: size, color: T.inkStrong),
        EventGlyph.yellow || EventGlyph.red => SizedBox(
            width: size,
            height: size,
            child: Center(
              child: Transform.rotate(
                angle: 0.15,
                child: Container(
                  width: size * 0.55,
                  height: size * 0.78,
                  decoration: BoxDecoration(
                    color: glyph == EventGlyph.yellow ? T.accentGold : T.resultLoss,
                    borderRadius: BorderRadius.circular(T.radiusSm),
                    border: Border.all(color: T.inkStrong.withValues(alpha: 0.4)),
                  ),
                ),
              ),
            ),
          ),
        EventGlyph.other => Icon(Icons.circle, size: size * 0.5, color: T.inkMuted),
      };
}

/// Short English text for one engine event. Unknown keys fall back to the key itself.
EventLine describeEvent(MatchEvent e, Map<String, String> names, Map<Side, String> clubs) {
  String who(int i) => i < e.playerIds.length ? (names[e.playerIds[i]] ?? '?') : '';
  final club = e.side == null ? '' : (clubs[e.side] ?? '');
  String xg() => e.data['xg'] == null ? '' : ' (xG ${(e.data['xg']! / 1000).toStringAsFixed(2)})';
  return switch (e.type) {
    EventType.goal => EventLine(EventGlyph.goal, 'Goal · $club', who(0) + xg(), goal: true),
    EventType.chance => EventLine(EventGlyph.chance, 'Big chance · $club', who(0)),
    EventType.yellow => EventLine(EventGlyph.yellow, 'Yellow card', '${who(0)} · $club'),
    EventType.red => EventLine(EventGlyph.red, 'Red card', '${who(0)} · $club'),
    EventType.injury => EventLine(EventGlyph.injury, 'Injury · $club', who(0)),
    EventType.substitution => EventLine(EventGlyph.sub, 'Substitution · $club', 'On: ${who(1)} · Off: ${who(0)}'),
    EventType.halftime => const EventLine(EventGlyph.whistle, 'Half time', ''),
    EventType.fulltime => const EventLine(EventGlyph.whistle, 'Full time', ''),
    _ => EventLine(EventGlyph.other, e.textKey, ''),
  };
}

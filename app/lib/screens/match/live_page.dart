import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/live_match_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/club_kit.dart';
import '../../ui/crest.dart';
import '../../ui/event_tile.dart';
import 'event_text.dart';
import 'match_controls.dart';

/// Surnames by player id for both squads of a match.
Map<String, String> surnames(LiveMatchController c) => {
      for (final s in [c.live.session.input.home, c.live.session.input.away])
        for (final p in s.players.values) p.id: p.name.split(' ').last,
    };

/// Page 2: one half per team with that team's events, commentary and the minute bar below.
class LivePage extends StatelessWidget {
  final LiveMatchController c;
  const LivePage(this.c, {super.key});

  String get _commentary {
    if (c.finished) return 'Full time';
    final latest = c.commentary;
    if (latest == null) return 'Match started';
    final e = latest.event!;
    final line = describeEvent(e, surnames(c), {for (final s in Side.values) s: c.info[s]!.name});
    return line.subtitle.isEmpty ? line.title : '${line.title} · ${line.subtitle}';
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _Half(c, Side.home)),
            const SizedBox(width: 8),
            Expanded(child: _Half(c, Side.away)),
          ]),
        ),
        const SizedBox(height: 6),
        MinuteBar(minute: c.minute, endMinute: c.endMinute, text: _commentary),
      ]);
}

class _Half extends StatelessWidget {
  final LiveMatchController c;
  final Side side;
  const _Half(this.c, this.side);

  @override
  Widget build(BuildContext context) {
    final info = c.info[side]!;
    final names = surnames(c);
    final clubs = {for (final s in Side.values) s: c.info[s]!.name};
    final items = c.feedFor(side);
    return Column(key: Key('half-${side.name}'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: T.spaceSm),
        decoration: charcoalDecoration(raised: true),
        child: Row(children: [
          Crest(clubId: info.clubId, name: info.name, size: 26),
          const SizedBox(width: 6),
          Expanded(child: Text(info.name.toUpperCase(), style: barlow(T.fontBody, 800, color: T.inkOnDark), maxLines: 1, overflow: TextOverflow.ellipsis)),
          KitShirt(info.kit, size: 28),
        ]),
      ),
      Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          color: T.panelHeader.withValues(alpha: 0.55),
          child: ListView(children: [
            for (final i in items)
              EventTile(
                minute: i.minute,
                line: i.event != null ? describeEvent(i.event!, names, clubs) : EventLine(EventGlyph.other, i.note!, ''),
              ),
          ]),
        ),
      ),
    ]);
  }
}

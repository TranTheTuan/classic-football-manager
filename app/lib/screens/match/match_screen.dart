import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_controller.dart';
import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_card.dart';
import '../../ui/club_kit.dart';
import '../../ui/kit_store_catalog.dart';
import '../../ui/game_icon.dart';
import '../../ui/info_pill.dart';
import '../../ui/stadium_background.dart';
import '../../ui/event_tile.dart';
import '../../ui/formation_pitch.dart';
import '../../ui/player_marker.dart';
import '../../ui/primary_button.dart';
import '../../ui/score_header.dart';
import '../squad/slot_labels.dart';
import 'event_text.dart';
import 'match_playback.dart';

class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key});
  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  MatchPlayback? _pb;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final m = GameScope.of(context).userMatch;
    if (_pb == null && m != null) _pb = MatchPlayback(m.result.events)..addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _pb?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final m = g.userMatch, pb = _pb;
    if (m == null || pb == null) {
      return Scaffold(body: Center(child: AppButton.primary('Back', expand: false, onPressed: () => Navigator.of(context).pop())));
    }
    final home = g.clubById(m.fixture.homeId), away = g.clubById(m.fixture.awayId);
    final names = {for (final p in [...home.players, ...away.players]) p.id: p.name.split(' ').last};
    final clubs = {Side.home: home.name, Side.away: away.name};
    final (hs, aws) = pb.score;
    final feed = pb.feed;
    return Scaffold(
      body: StadiumBackground(
        child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Expanded(
              flex: 16,
              child: Column(children: [
                ScoreHeader(homeId: home.id, homeName: home.name, awayId: away.id, awayName: away.name, home: hs, away: aws),
                const SizedBox(height: 8),
                Expanded(child: _Teams(m, g, names)),
                const SizedBox(height: 8),
                Row(children: [
                  InfoPill(pb.finished ? "Full time · ${pb.minute}'" : "${pb.minute}'", color: T.accentNeon,
                      leading: const GameIcon(GameIcons.whistle, size: 18, color: T.accentNeon)),
                  const SizedBox(width: 8),
                  Expanded(child: Text('2D match view comes later', style: AppText.onDarkMuted)),
                  if (!pb.finished) AppButton.secondary('Skip to end', expand: false, height: 38, icon: Icons.fast_forward, onPressed: pb.skipToEnd),
                ]),
              ]),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 10,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const PanelHeader('Key moments'),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                    decoration: BoxDecoration(color: T.panelHeader.withValues(alpha: 0.55)),
                    child: ListView(children: [
                      for (final e in feed) EventTile(minute: e.minute, line: describeEvent(e, names, clubs)),
                    ]),
                  ),
                ),
                const SizedBox(height: 8),
                if (pb.finished) AppButton.primary('See result', onPressed: () => Navigator.of(context).pushReplacementNamed('/result')),
              ]),
            ),
          ]),
        ),
        ),
      ),
    );
  }
}

/// Both lineups on one pitch: home on the left, away mirrored on the right.
class _Teams extends StatelessWidget {
  final PlayedMatch m;
  final GameController g;
  final Map<String, String> names;
  const _Teams(this.m, this.g, this.names);

  @override
  Widget build(BuildContext context) {
    final homeKit = g.kitFor(m.fixture.homeId);
    var awayKit = g.kitFor(m.fixture.awayId, away: true);
    // Kit clash: the away side wears its colors reversed.
    if (awayKit.body == homeKit.body) awayKit = Kit(awayKit.trim, awayKit.body, awayKit.pattern);
    String number(String clubId, String id) => '${g.clubById(clubId).players.indexWhere((p) => p.id == id) + 1}';
    PlayerMarker marker(Lineup l, int i, Kit kit, String clubId) => PlayerMarker(
        label: slotLabel(l.formation, i),
        name: names[l.starters[i]] ?? '',
        position: l.formation.slots[i].position,
        kit: kit,
        number: number(clubId, l.starters[i]));
    return FormationPitch(
      formation: m.homeLineup.formation,
      slotSize: 58,
      depthScale: 0.42,
      slotBuilder: (_, i) => marker(m.homeLineup, i, homeKit, m.fixture.homeId),
      awayFormation: m.awayLineup.formation,
      awaySlotBuilder: (_, i) => marker(m.awayLineup, i, awayKit, m.fixture.awayId),
    );
  }
}

import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/club_kit.dart';
import '../../ui/kit_store_catalog.dart';
import '../../ui/position_badge.dart';
import '../../ui/screen_header.dart';
import '../../ui/star_rating.dart';
import '../squad/lineup_tab.dart' show number;
import 'player_offers_tab.dart';
import 'player_status_tabs.dart';

/// Opens the player card (Overview, Skills, and Offers for the user's own players).
Future<void> showPlayerDetail(BuildContext context, String playerId) =>
    showDialog(context: context, builder: (_) => PlayerDetailDialog(playerId));

class PlayerDetailDialog extends StatefulWidget {
  final String playerId;
  const PlayerDetailDialog(this.playerId, {super.key});

  @override
  State<PlayerDetailDialog> createState() => _PlayerDetailDialogState();
}

class _PlayerDetailDialogState extends State<PlayerDetailDialog> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final p = g.playersById[widget.playerId];
    if (p == null) return const SizedBox.shrink(); // sold or released while the card closes
    final club = g.state.clubs.firstWhere((c) => c.players.any((x) => x.id == p.id));
    final tabs = ['Overview', 'Skills', if (club.id == g.userClubId) 'Offers'];

    return PlayerCardFrame(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
          PlayerCardHeader(p, clubId: club.id, clubName: club.name, number: number(g, p.id)),
          Padding(
            padding: const EdgeInsets.fromLTRB(T.spaceMd, T.spaceSm, T.spaceMd, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: DarkTabs(labels: tabs, selected: tab, onSelect: (i) => setState(() => tab = i)),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(T.spaceMd),
              child: switch (tab) { 0 => PlayerOverview(p), 1 => PlayerSkills(p), _ => PlayerOffers(p) },
            ),
          ),
        ]),
    );
  }
}

/// Dark dialog shell shared by the player card and the auction lot.
class PlayerCardFrame extends StatelessWidget {
  final Widget child;
  const PlayerCardFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: T.stadiumNight,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusLg)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 780), child: child),
      );
}

/// Kit, name, club and age, quality and position, close button.
class PlayerCardHeader extends StatelessWidget {
  final Player p;
  final String clubId, clubName;
  final String? number;
  const PlayerCardHeader(this.p, {super.key, required this.clubId, required this.clubName, this.number});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final ovr = p.attributes.overall(p.primary, g.data.balance);
    Widget field(String k, String v) => Text.rich(TextSpan(children: [
          TextSpan(text: '$k: ', style: AppText.onDarkMuted),
          TextSpan(text: v, style: AppText.onDark),
        ]));
    return Container(
      padding: const EdgeInsets.fromLTRB(T.spaceMd, T.spaceSm, T.spaceSm, T.spaceSm),
      decoration: charcoalDecoration(radius: 0),
      child: Row(children: [
        KitShirt(GameScope.of(context).kitFor(clubId), size: 64, number: number),
        const SizedBox(width: T.spaceMd),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.heading),
            const SizedBox(height: 2),
            Row(children: [field('Club', clubName), const SizedBox(width: T.spaceLg), field('Age', '${p.age}')]),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Row(children: [StarRating(ovr, size: 16), const SizedBox(width: 6), Text('$ovr', style: AppText.onDark)]),
          const SizedBox(height: 4),
          PositionBadge(p.primary),
        ]),
        const SizedBox(width: T.spaceSm),
        Semantics(
          button: true,
          label: 'Close',
          child: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, color: T.inkOnDark, size: 28),
          ),
        ),
      ]),
    );
  }
}

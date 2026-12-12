import 'package:material_ui/material_ui.dart';

import '../../game/game_controller.dart';
import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_card.dart';
import '../../ui/chip_bar.dart' show MoneyTile;
import '../../ui/crest.dart';
import '../../ui/nav_rail.dart';
import '../../ui/primary_button.dart';
import '../../ui/rail_scaffold.dart';
import '../../ui/result_chip.dart';
import '../../ui/game_icon.dart';
import '../../ui/info_pill.dart';
import '../../ui/star_rating.dart';
import '../friends/friends_button.dart';
import '../lineup_issue_text.dart';

String ordinal(int n) {
  final s = (n % 100 >= 11 && n % 100 <= 13) ? 'th' : switch (n % 10) { 1 => 'st', 2 => 'nd', 3 => 'rd', _ => 'th' };
  return '$n$s';
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    return RailScaffold(
      selected: NavItem.home,
      title: g.userClub.name,
      icon: GameIcons.house,
      trailing: [
        const FriendsButton(),
        const MoneyTile(),
        InfoPill('Season ${g.season} · ${g.isOver ? 'Complete' : 'Round ${g.round + 1}/${g.state.fixtures.length}'}'),
        InfoPill(ordinal(g.position), color: T.accentGold, leading: const GameIcon(GameIcons.trophyCup, size: 20, color: T.accentGold)),
      ],
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 11, child: g.isOver ? _SeasonEnd(g) : _NextMatch(g)),
        const SizedBox(width: 12),
        Expanded(flex: 9, child: _Right(g)),
      ]),
    );
  }
}

class _NextMatch extends StatelessWidget {
  final GameController g;
  const _NextMatch(this.g);

  @override
  Widget build(BuildContext context) {
    final me = g.userClub, opp = g.opponent!;
    final home = g.isHome ? me : opp, away = g.isHome ? opp : me;
    int strength(String id) => id == me.id ? g.ownStrength : g.opponentStrength;
    return Panel(
      title: 'Next match',
      expandBody: true,
      trailing: Text('${g.isHome ? 'Home' : 'Away'} · Round ${g.round + 1}'.toUpperCase(), style: AppText.onDarkMuted),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(child: _Side(home.id, home.name, strength(home.id), me.id == home.id)),
          Text('VS', style: barlow(34, 800, color: T.inkMuted)),
          Expanded(child: _Side(away.id, away.name, strength(away.id), me.id == away.id)),
        ]),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  final String id, name;
  final int strength;
  final bool mine;
  const _Side(this.id, this.name, this.strength, this.mine);

  @override
  Widget build(BuildContext context) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Crest(clubId: id, name: name, size: 84),
        const SizedBox(height: 6),
        Text(name.toUpperCase(),
            style: barlow(T.fontBody + 2, 800, color: mine ? T.inkStrong : T.inkMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 4),
        StarRating(strength, size: 22),
        Text('Strength $strength', style: AppText.caption),
      ]);
}

class _SeasonEnd extends StatelessWidget {
  final GameController g;
  const _SeasonEnd(this.g);

  @override
  Widget build(BuildContext context) {
    final champ = g.clubById(g.championId!);
    return Panel(
      title: 'Season result',
      expandBody: true,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          const GameIcon(GameIcons.trophyCup, size: 72, color: T.accentGoldEdge),
          const SizedBox(width: 12),
          Crest(clubId: champ.id, name: champ.name, size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('CHAMPIONS', style: AppText.caption),
              Text(champ.name.toUpperCase(), style: barlow(T.fontHeading + 2, 800), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text('You finished ${ordinal(g.position)}', style: AppText.row),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Right extends StatelessWidget {
  final GameController g;
  const _Right(this.g);

  @override
  Widget build(BuildContext context) {
    final issue = g.issues.isEmpty ? null : issueText(g.issues.first, g.playersById);
    final chips = g.lastFive;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Panel(
        title: 'Form',
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: chips.isEmpty
              ? Text('No matches played yet', style: AppText.row)
              : Row(children: [for (final r in chips) Padding(padding: const EdgeInsets.only(right: 6), child: ResultChip(r))]),
        ),
      ),
      const SizedBox(height: 8),
      Panel(
        title: 'Squad status',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(issue == null ? 'Squad ready' : 'Lineup needs attention',
                    style: barlow(T.fontBody, 800, color: issue == null ? T.inkStrong : T.resultLoss)),
                Text(issue ?? '${g.injuredCount} injured · ${g.suspendedCount} suspended',
                    style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
            AppButton.secondary('Edit', expand: false, height: 40, onPressed: () => Navigator.of(context).pushNamed('/squad')),
          ]),
        ),
      ),
      const Spacer(),
      if (g.isOver)
        AppButton.primary('Start next season', onPressed: g.startNextSeason)
      else
        AppButton.primary('Play round', icon: Icons.play_arrow_rounded, onPressed: g.canPlay
            ? () {
                g.playRound();
                Navigator.of(context).pushNamed('/match');
              }
            : null),
    ]);
  }
}

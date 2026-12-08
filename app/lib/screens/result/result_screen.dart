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
import '../../ui/score_header.dart';
import '../../ui/screen_header.dart';
import '../../ui/stadium_background.dart';
import '../../ui/position_badge.dart';
import '../../ui/primary_button.dart';
import '../../ui/tag_chip.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final m = g.userMatch;
    if (m == null) return Scaffold(body: Center(child: AppButton.primary('Home', expand: false, onPressed: () => Navigator.of(context).pushReplacementNamed('/'))));
    final r = m.result, st = r.stats;
    final home = g.clubById(m.fixture.homeId), away = g.clubById(m.fixture.awayId);
    final mine = m.fixture.homeId == g.userClubId ? r.homeGoals : r.awayGoals;
    final theirs = m.fixture.homeId == g.userClubId ? r.awayGoals : r.homeGoals;
    final outcome = mine > theirs ? 'Win' : (mine == theirs ? 'Draw' : 'Loss');
    final tag = switch (outcome) {
      'Win' => TagChip.win('Win · Round ${g.round}'),
      'Draw' => TagChip('Draw · Round ${g.round}'),
      _ => TagChip.danger('Loss · Round ${g.round}'),
    };
    final hp = st.homePossessionPerMille;
    String xg(SideStats s) => (s.xgMilli / 1000).toStringAsFixed(1);
    final potm = _playerOfTheMatch(g, r);
    return Scaffold(
      body: StadiumBackground(
        child: SafeArea(
          child: Column(children: [
            ScreenHeader(title: 'Full time', icon: GameIcons.whistle, trailing: [tag]),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    flex: 11,
                    child: Column(children: [
                      ScoreHeader(homeId: home.id, homeName: home.name, awayId: away.id, awayName: away.name, home: r.homeGoals, away: r.awayGoals),
                      const SizedBox(height: 6),
                      Panel(
                        title: 'Match stats',
                        child: Column(children: [
                          _Stat('${hp ~/ 10}%', 'Possession', '${(1000 - hp) ~/ 10}%'),
                          _Stat('${st.home.shots}', 'Shots', '${st.away.shots}'),
                          _Stat('${st.home.shotsOnTarget}', 'On target', '${st.away.shotsOnTarget}'),
                          _Stat(xg(st.home), 'xG', xg(st.away)),
                        ]),
                      ),
                      const SizedBox(height: 6),
                      if (potm != null)
                        AppCard(
                          highlight: true,
                          child: Row(children: [
                            KitShirt(g.kitFor(g.userClubId, away: m.fixture.awayId == g.userClubId), size: 30),
                            const SizedBox(width: 8),
                            PositionBadge(potm.$1.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text('Player of the match: ${potm.$1.name}',
                                  style: barlow(T.fontBody, 800), overflow: TextOverflow.ellipsis),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: charcoalDecoration(radius: T.radiusSm),
                              child: Text((potm.$2 / 10).toStringAsFixed(1), style: barlow(T.fontBody + 1, 800, color: T.accentNeon)),
                            ),
                          ]),
                        ),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 9,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                        child: Panel(
                          title: 'Other results',
                          expandBody: true,
                          child: ListView(padding: const EdgeInsets.all(4), children: [
                            for (final o in g.lastRound)
                              if (o != m)
                                Container(
                                  height: 30,
                                  margin: const EdgeInsets.only(bottom: 3),
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  decoration: rowDecoration(),
                                  child: Row(children: [
                                    Expanded(
                                        child: Text(g.clubById(o.fixture.homeId).name,
                                            style: AppText.row, overflow: TextOverflow.ellipsis)),
                                    Container(
                                      width: 52,
                                      alignment: Alignment.center,
                                      decoration: charcoalDecoration(radius: T.radiusSm),
                                      child: Text('${o.result.homeGoals} – ${o.result.awayGoals}',
                                          style: barlow(T.fontBody, 800, color: T.inkOnDark)),
                                    ),
                                    Expanded(
                                        child: Text(g.clubById(o.fixture.awayId).name,
                                            style: AppText.row, textAlign: TextAlign.end, overflow: TextOverflow.ellipsis)),
                                  ]),
                                ),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(
                            child: AppButton.secondary('View table',
                                onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil('/table', (_) => false))),
                        const SizedBox(width: 8),
                        Expanded(
                            child: AppButton.primary('Continue',
                                onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false))),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// Highest rating among the user's club players who appeared (ties: lowest id).
  (Player, int)? _playerOfTheMatch(GameController g, MatchResult r) {
    final mine = {for (final p in g.squad) p.id: p};
    String? best;
    for (final e in r.ratings.entries) {
      if (!mine.containsKey(e.key)) continue;
      if (best == null || e.value > r.ratings[best]! || (e.value == r.ratings[best]! && e.key.compareTo(best) < 0)) best = e.key;
    }
    return best == null ? null : (mine[best]!, r.ratings[best]!);
  }
}

class _Stat extends StatelessWidget {
  final String left, label, right;
  const _Stat(this.left, this.label, this.right);
  @override
  Widget build(BuildContext context) => Container(
        height: 28,
        margin: const EdgeInsets.only(top: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: rowDecoration(),
        child: Row(children: [
          Expanded(child: Text(left, style: AppText.rowStrong)),
          Text(label.toUpperCase(), style: AppText.rowMuted),
          Expanded(child: Text(right, style: AppText.rowStrong, textAlign: TextAlign.end)),
        ]),
      );
}

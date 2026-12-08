import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_controller.dart';
import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/game_icon.dart';
import 'profile_fields.dart';

typedef PlayerLine = (String name, PlayerSeasonStats stats);

/// This season's stats of the players now in the user's squad.
Map<String, PlayerLine> _seasonPlayers(GameController g) => {
      for (final p in g.squad)
        if (g.state.playerStats[p.id] != null) p.id: (p.name, g.state.playerStats[p.id]!)
    };

class SeasonStatsTab extends StatelessWidget {
  const SeasonStatsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    return SingleChildScrollView(
        child: ClubStatsTable(clubSeasonStats(g.state.results, g.userClubId), _seasonPlayers(g)));
  }
}

/// Every finished season plus the current one: totals summed, runs and biggest win the best
/// single-season value, players by career totals at the club (names kept after they leave).
class HistoryStatsTab extends StatelessWidget {
  const HistoryStatsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final h = g.state.history?.clubId == g.userClubId ? g.state.history : null;
    final seasons = h?.seasons ?? const <SeasonSummary>[];
    final now = clubSeasonStats(g.state.results, g.userClubId);
    int sum(int Function(SeasonSummary) f, int current) => seasons.fold(current, (a, s) => a + f(s));
    int most(int Function(SeasonSummary) f, int current) => seasons.fold(current, (a, s) => f(s) > a ? f(s) : a);
    final total = ClubSeasonStats(
      won: sum((s) => s.won, now.won),
      drawn: sum((s) => s.drawn, now.drawn),
      lost: sum((s) => s.lost, now.lost),
      gf: sum((s) => s.gf, now.gf),
      ga: sum((s) => s.ga, now.ga),
      winRun: most((s) => s.winRun, now.winRun),
      unbeatenRun: most((s) => s.unbeatenRun, now.unbeatenRun),
      bigWin: biggerWin(seasons.fold<BigWin?>(null, (a, s) => biggerWin(a, s.bigWin)), now.bigWin),
    );
    final players = <String, PlayerLine>{for (final e in (h?.career ?? const {}).entries) e.key: (e.value.name, e.value.stats)};
    for (final e in _seasonPlayers(g).entries) {
      final old = players[e.key]?.$2 ?? const PlayerSeasonStats();
      players[e.key] = (e.value.$1, old + e.value.$2);
    }
    Widget trophy(String label, String count) => Expanded(
          child: Semantics(
            label: '$label $count',
            child: ExcludeSemantics(
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const GameIcon(GameIcons.trophyCup, size: 40, color: T.accentGold),
                  const SizedBox(width: T.spaceSm),
                  Text(count, style: AppText.display),
                ]),
                Text(label.toUpperCase(), style: AppText.onDarkMuted),
              ]),
            ),
          ),
        );
    return SingleChildScrollView(
      child: Column(children: [
        Row(children: [
          trophy('League titles', '${h?.leagueTitles ?? 0}'),
          for (final cup in const ['Cup', 'Super Cup', 'Champions Cup', 'World Cup']) trophy(cup, orDash(null)),
        ]),
        const SizedBox(height: T.spaceSm),
        ClubStatsTable(total, players),
      ]),
    );
  }
}

/// Won / Drawn / Lost counters over two columns of record rows; `-` where nobody qualifies
/// or the game does not track the value yet.
class ClubStatsTable extends StatelessWidget {
  final ClubSeasonStats st;
  final Map<String, PlayerLine> players;
  const ClubStatsTable(this.st, this.players, {super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    String lead(int Function(PlayerSeasonStats) f) {
      final top = leader({for (final e in players.entries) e.key: f(e.value.$2)});
      return top == null ? '-' : '${players[top.$1]!.$1} (${top.$2})';
    }

    final big = st.bigWin;
    Widget counter(String label, int n, Color color) => Expanded(
          child: Column(children: [
            Text('$n', style: AppText.display),
            Container(height: 3, margin: const EdgeInsets.symmetric(horizontal: T.spaceLg), color: color),
            const SizedBox(height: 2),
            Text(label.toUpperCase(), style: AppText.onDark),
          ]),
        );
    return Column(children: [
      Container(
        padding: const EdgeInsets.symmetric(vertical: T.spaceSm),
        decoration: charcoalDecoration(),
        child: Row(children: [
          const Spacer(),
          counter('Won', st.won, T.resultWin),
          counter('Drawn', st.drawn, T.resultDraw),
          counter('Lost', st.lost, T.resultLoss),
          const Spacer(),
        ]),
      ),
      InfoGrid([
        ('Goals scored', InfoGrid.text('${st.gf}')),
        ('Goals conceded', InfoGrid.text('${st.ga}')),
        ('Average attendance', InfoGrid.text(orDash(null))),
        ('Longest winning run', InfoGrid.text('${st.winRun}')),
        ('Longest unbeaten run', InfoGrid.text('${st.unbeatenRun}')),
        ('Biggest win', InfoGrid.text(big == null ? '-' : '${big.gf}-${big.ga} v ${g.clubById(big.opponentId).name}')),
        ('Most appearances', InfoGrid.text(lead((s) => s.apps))),
        ('Top scorer', InfoGrid.text(lead((s) => s.goals))),
        ('Top assists', InfoGrid.text(lead((s) => s.assists ?? 0))),
        ('Most goals in a match', InfoGrid.text(lead((s) => s.best))),
      ]),
    ]);
  }
}

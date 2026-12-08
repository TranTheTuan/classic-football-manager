import '../match/match_event.dart';
import '../match/match_result.dart';
import 'table.dart';

/// One player's numbers in one season. [assists] stays null until the engine records assists.
class PlayerSeasonStats {
  final int apps, goals, best; // best = most goals in one match
  final int? assists;
  const PlayerSeasonStats({this.apps = 0, this.goals = 0, this.best = 0, this.assists});

  PlayerSeasonStats operator +(PlayerSeasonStats o) => PlayerSeasonStats(
      apps: apps + o.apps,
      goals: goals + o.goals,
      best: best > o.best ? best : o.best,
      assists: assists == null && o.assists == null ? null : (assists ?? 0) + (o.assists ?? 0));

  Map<String, dynamic> toJson() =>
      {'apps': apps, 'goals': goals, 'best': best, if (assists != null) 'assists': assists};
  factory PlayerSeasonStats.fromJson(Map<String, dynamic> j) => PlayerSeasonStats(
      apps: j['apps'] as int, goals: j['goals'] as int, best: j['best'] as int, assists: j['assists'] as int?);

  @override
  bool operator ==(Object other) =>
      other is PlayerSeasonStats && apps == other.apps && goals == other.goals && best == other.best && assists == other.assists;
  @override
  int get hashCode => Object.hash(apps, goals, best, assists);
}

/// Adds one match to [stats]: an appearance for everyone rated, a goal per goal event
/// (scorer = first player id), and the best-match count. Uses no randomness.
Map<String, PlayerSeasonStats> recordMatch(Map<String, PlayerSeasonStats> stats, MatchResult r) {
  final goals = <String, int>{};
  for (final e in r.events) {
    if (e.type == EventType.goal && e.playerIds.isNotEmpty) {
      goals[e.playerIds.first] = (goals[e.playerIds.first] ?? 0) + 1;
    }
  }
  final out = Map.of(stats);
  for (final id in {...r.ratings.keys, ...goals.keys}) {
    final g = goals[id] ?? 0;
    out[id] = (out[id] ?? const PlayerSeasonStats()) +
        PlayerSeasonStats(apps: r.ratings.containsKey(id) ? 1 : 0, goals: g, best: g);
  }
  return out;
}

class BigWin {
  final int gf, ga;
  final String opponentId;
  const BigWin(this.gf, this.ga, this.opponentId);

  Map<String, dynamic> toJson() => {'for': gf, 'against': ga, 'opponent': opponentId};
  factory BigWin.fromJson(Map<String, dynamic> j) =>
      BigWin(j['for'] as int, j['against'] as int, j['opponent'] as String);

  @override
  bool operator ==(Object other) => other is BigWin && gf == other.gf && ga == other.ga && opponentId == other.opponentId;
  @override
  int get hashCode => Object.hash(gf, ga, opponentId);
}

/// A club's results summed over one season (or over several, see `ClubHistory`).
class ClubSeasonStats {
  final int won, drawn, lost, gf, ga, winRun, unbeatenRun;
  final BigWin? bigWin;
  const ClubSeasonStats(
      {this.won = 0, this.drawn = 0, this.lost = 0, this.gf = 0, this.ga = 0, this.winRun = 0,
      this.unbeatenRun = 0, this.bigWin});
}

/// Bigger goal difference wins; on a tie the earlier ([a]) is kept.
BigWin? biggerWin(BigWin? a, BigWin? b) {
  if (a == null) return b;
  if (b == null) return a;
  return b.gf - b.ga > a.gf - a.ga ? b : a;
}

/// Stats for [clubId] from [results] in the order they were played.
ClubSeasonStats clubSeasonStats(List<FixtureResult> results, String clubId) {
  var won = 0, drawn = 0, lost = 0, gf = 0, ga = 0, win = 0, unbeaten = 0, winRun = 0, unbeatenRun = 0;
  BigWin? big;
  for (final r in results) {
    final f = r.fixture;
    if (f.homeId != clubId && f.awayId != clubId) continue;
    final home = f.homeId == clubId;
    final mine = home ? r.homeGoals : r.awayGoals, theirs = home ? r.awayGoals : r.homeGoals;
    gf += mine;
    ga += theirs;
    if (mine > theirs) {
      won++;
      win++;
      unbeaten++;
      big = biggerWin(big, BigWin(mine, theirs, home ? f.awayId : f.homeId));
    } else {
      win = 0;
      if (mine == theirs) {
        drawn++;
        unbeaten++;
      } else {
        lost++;
        unbeaten = 0;
      }
    }
    if (win > winRun) winRun = win;
    if (unbeaten > unbeatenRun) unbeatenRun = unbeaten;
  }
  return ClubSeasonStats(
      won: won, drawn: drawn, lost: lost, gf: gf, ga: ga, winRun: winRun, unbeatenRun: unbeatenRun, bigWin: big);
}

/// The id with the highest value (ties: the lower id); null when every value is 0.
(String, int)? leader(Map<String, int> byId) {
  (String, int)? best;
  for (final e in byId.entries) {
    if (e.value <= 0) continue;
    if (best == null || e.value > best.$2 || (e.value == best.$2 && e.key.compareTo(best.$1) < 0)) {
      best = (e.key, e.value);
    }
  }
  return best;
}

import 'match_event.dart';

class SideStats {
  int shots = 0, shotsOnTarget = 0, xgMilli = 0, possessionMinutes = 0;
}

class MatchStats {
  final SideStats home = SideStats(), away = SideStats();
  /// Home share of possession, per-mille.
  int get homePossessionPerMille {
    final t = home.possessionMinutes + away.possessionMinutes;
    return t == 0 ? 500 : home.possessionMinutes * 1000 ~/ t;
  }
}

class MatchResult {
  final int homeGoals, awayGoals;
  final List<MatchEvent> events;
  final MatchStats stats;
  /// Player id -> rating in tenths (60 = 6.0), for players who appeared.
  final Map<String, int> ratings;
  /// Player id -> condition (0-100) at the end of their time on the pitch.
  final Map<String, int> finalCondition;
  const MatchResult(this.homeGoals, this.awayGoals, this.events, this.stats, this.ratings, this.finalCondition);
}

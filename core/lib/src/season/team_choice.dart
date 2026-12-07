import '../match/match_input.dart';
import '../model/lineup.dart';
import '../model/tactics.dart';

/// A club's own decisions for a round; missing parts fall back to the AI.
class TeamChoice {
  final Lineup? lineup;
  final Tactics? tactics;
  final HalftimeChange? halftime;
  const TeamChoice({this.lineup, this.tactics, this.halftime});
}

import '../model/balance.dart';
import '../model/lineup.dart';
import '../model/player.dart';
import '../model/tactics.dart';

enum Side { home, away }

/// Everything one side brings; [players] is a snapshot (id -> player).
class TeamSheet {
  final Lineup lineup;
  final Tactics tactics;
  final Map<String, Player> players;
  const TeamSheet(this.lineup, this.tactics, this.players);
}

/// Half-time change: optional new tactics and (out, in) substitutions.
class HalftimeChange {
  final Tactics? tactics;
  final List<(String, String)> subs;
  const HalftimeChange({this.tactics, this.subs = const []});
}

class MatchInput {
  final TeamSheet home, away;
  final Balance balance;
  final Map<Side, HalftimeChange> halftimeChanges;
  const MatchInput(this.home, this.away, this.balance, {this.halftimeChanges = const {}});
}

import '../model/balance.dart';
import '../model/club.dart';
import '../model/player.dart';
import '../model/position.dart';
import '../season/season_state.dart';

enum SquadCheck { ok, squadFull, tooFew, lastGoalkeeper, notFound }

Club _club(SeasonState s, String clubId) => s.clubs.firstWhere((c) => c.id == clubId,
    orElse: () => throw ArgumentError('unknown club $clubId'));

SeasonState _withClub(SeasonState s, Club club, {int? cash, List<Player>? pending}) => s.copyWith(
      clubs: [for (final c in s.clubs) c.id == club.id ? club : c],
      cash: cash,
      pendingSignings: pending,
    );

/// A pending signing can join only while the squad is below `squad.maxPlayers`.
SquadCheck canSign(SeasonState s, String clubId, String playerId, Balance b) {
  if (!s.pendingSignings.any((p) => p.id == playerId)) return SquadCheck.notFound;
  return _club(s, clubId).players.length >= b.integer('squad.maxPlayers') ? SquadCheck.squadFull : SquadCheck.ok;
}

SeasonState signPending(SeasonState s, String clubId, String playerId, Balance b) {
  final check = canSign(s, clubId, playerId, b);
  if (check != SquadCheck.ok) throw StateError('cannot sign $playerId: ${check.name}');
  final p = s.pendingSignings.firstWhere((p) => p.id == playerId);
  final c = _club(s, clubId);
  return _withClub(s, Club(id: c.id, name: c.name, players: [...c.players, p]),
      pending: [for (final x in s.pendingSignings) if (x.id != playerId) x]);
}

/// Selling or releasing must leave at least `squad.minPlayers` and one goalkeeper.
SquadCheck canRemove(SeasonState s, String clubId, String playerId, Balance b) {
  final players = _club(s, clubId).players;
  final p = players.where((p) => p.id == playerId).firstOrNull;
  if (p == null) return SquadCheck.notFound;
  if (players.length - 1 < b.integer('squad.minPlayers')) return SquadCheck.tooFew;
  if (p.primary == Position.gk && players.where((x) => x.primary == Position.gk).length == 1) {
    return SquadCheck.lastGoalkeeper;
  }
  return SquadCheck.ok;
}

SeasonState _remove(SeasonState s, String clubId, String playerId, Balance b, bool sell) {
  final check = canRemove(s, clubId, playerId, b);
  if (check != SquadCheck.ok) throw StateError('cannot remove $playerId: ${check.name}');
  final c = _club(s, clubId);
  final p = c.players.firstWhere((p) => p.id == playerId);
  // ponytail: instant sale at value; a buyer market is out of scope.
  return _withClub(s, Club(id: c.id, name: c.name, players: [for (final x in c.players) if (x.id != playerId) x]),
      cash: sell ? s.cash + p.value : null);
}

SeasonState sellPlayer(SeasonState s, String clubId, String playerId, Balance b) => _remove(s, clubId, playerId, b, true);

SeasonState releasePlayer(SeasonState s, String clubId, String playerId, Balance b) =>
    _remove(s, clubId, playerId, b, false);

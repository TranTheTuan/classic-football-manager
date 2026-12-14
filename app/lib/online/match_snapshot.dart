import 'package:cfm_core/cfm_core.dart';

import '../game/game_controller.dart';

/// Bump when a field changes meaning; readers refuse a newer version.
const matchSnapshotVersion = 1;

/// The squad a friend can play against: full players, the XI, the bench and the tactics. It travels
/// inside the profile snapshot under `match`.
Map<String, dynamic> buildMatchSnapshot(GameController g) {
  final l = g.lineup;
  return {
    'matchVersion': matchSnapshotVersion,
    'formation': l.formation.name,
    'xi': l.starters,
    'bench': l.bench,
    'tactics': g.tactics.toJson(),
    'players': [for (final p in g.squad) p.toJson()],
  };
}

/// The friend's side of a friendly from a published profile snapshot, or null when there is none, it is
/// from a newer app, or it is malformed. Player ids are prefixed so they cannot collide with the
/// user's own.
TeamSheet? parseMatchSnapshot(Map<String, dynamic>? profile) {
  try {
    final m = (profile?['match'] as Map?)?.cast<String, dynamic>();
    if (m == null) return null;
    final version = m['matchVersion'] as int;
    if (version < 1 || version > matchSnapshotVersion) return null;
    String id(Object? v) => 'f-${v as String}';
    final players = <String, Player>{};
    for (final raw in m['players'] as List) {
      final j = {...(raw as Map).cast<String, dynamic>()};
      j['id'] = id(j['id']);
      final p = Player.fromJson(j);
      // A friend's data is not trusted: keep every value in the range the game itself produces.
      if (p.attributes.toJson().values.any((v) => v is! int || v < 1 || v > 99)) return null;
      if (p.age < 15 || p.age > 50 || p.morale < 0 || p.morale > 100) return null;
      players[p.id] = p;
    }
    if (players.length < 14 || players.length > 40) return null;
    final lineup = Lineup(Formation.byName(m['formation'] as String), [for (final v in m['xi'] as List) id(v)],
        [for (final v in m['bench'] as List) id(v)]);
    const tolerated = {LineupIssueKind.injured, LineupIssueKind.suspended};
    if (lineup.validate(players.values, 0).any((i) => !tolerated.contains(i.kind))) return null;
    return TeamSheet(lineup, Tactics.fromJson((m['tactics'] as Map).cast<String, dynamic>()), players);
  } on Object {
    return null;
  }
}

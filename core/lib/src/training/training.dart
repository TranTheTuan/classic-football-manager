import '../model/balance.dart';
import '../model/player.dart';
import '../rng/rng.dart';
import '../season/player_care.dart';
import '../season/season_state.dart';
import 'exercise.dart';

enum SkipReason { injured, tooTired }

class PlayerTraining {
  final String playerId;
  final Map<String, int> gains; // attribute name -> points gained
  final int conditionBefore, conditionAfter;
  final SkipReason? skipped;
  const PlayerTraining(this.playerId, this.gains, this.conditionBefore, this.conditionAfter, this.skipped);
}

class TrainingReport {
  final List<PlayerTraining> players;
  const TrainingReport(this.players);
  bool get anyTrained => players.any((p) => p.skipped == null);
}

/// Condition each player pays for a session of [exercises].
int sessionCost(List<Exercise> exercises, Balance b) => exercises.fold(0, (a, e) => a + e.cost(b));

/// Runs one training session for players of [clubId]. Each exercise costs
/// condition by intensity and, with a chance by intensity, gives +1 to one of its
/// skills (capped at `training.skillCap`). Injured or too-tired players are
/// skipped. Pure and deterministic for the same state and [seed].
(SeasonState, TrainingReport) train(SeasonState s, String clubId, List<String> playerIds,
    List<String> exerciseIds, TrainingCatalogue cat, int seed, Balance b) {
  final club = s.clubs.where((c) => c.id == clubId).firstOrNull;
  if (club == null) throw ArgumentError('unknown club: $clubId');
  if (playerIds.isEmpty) throw ArgumentError('no players');
  if (playerIds.toSet().length != playerIds.length) throw ArgumentError('duplicate players');
  final max = b.integer('training.maxExercises');
  if (exerciseIds.isEmpty || exerciseIds.length > max) throw ArgumentError('need 1-$max exercises');
  if (exerciseIds.toSet().length != exerciseIds.length) throw ArgumentError('duplicate exercises');
  final exercises = [
    for (final id in exerciseIds) cat.byId(id) ?? (throw ArgumentError('unknown exercise: $id'))
  ];
  final squad = {for (final p in club.players) p.id: p};
  for (final id in playerIds) {
    if (!squad.containsKey(id)) throw ArgumentError('player $id is not in $clubId');
  }

  final cost = sessionCost(exercises, b), cap = b.integer('training.skillCap');
  final rng = Rng(seed).fork('train-s${s.season}-r${s.round}-n${s.trainingSessions}');
  final updated = <String, Player>{}, report = <PlayerTraining>[];
  for (final id in playerIds) {
    final p = squad[id]!;
    final skip = p.isInjured(s.round) ? SkipReason.injured : (p.condition < cost ? SkipReason.tooTired : null);
    if (skip != null) {
      report.add(PlayerTraining(id, const {}, p.condition, p.condition, skip));
      continue;
    }
    final r = rng.fork(id);
    var attrs = p.attributes;
    final gains = <String, int>{};
    for (final e in exercises) {
      if (!r.chance(e.gainPerMille(b))) continue;
      final skill = r.pick(e.skills);
      final v = attrs.byName(skill);
      if (v >= cap) continue; // ponytail: a capped pick is lost, no re-roll
      attrs = attrs.withValue(skill, v + 1);
      gains[skill] = (gains[skill] ?? 0) + 1;
    }
    final after = p.condition - cost; // >= 0: too-tired players were skipped
    updated[id] = p.copyWith(attributes: attrs, condition: after);
    report.add(PlayerTraining(id, gains, p.condition, after, null));
  }
  if (updated.isEmpty) return (s, TrainingReport(report));
  return (
    s.copyWith(clubs: replacePlayers(s.clubs, updated), trainingSessions: s.trainingSessions + 1),
    TrainingReport(report)
  );
}

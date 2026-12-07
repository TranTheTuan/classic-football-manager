import 'formation.dart';
import 'player.dart';
import 'position.dart';

enum LineupIssueKind {
  wrongCount,
  duplicate,
  unknownPlayer,
  injured,
  suspended,
  noGoalkeeper,
  benchTooLarge,
}

class LineupIssue {
  final LineupIssueKind kind;
  final String? playerId;
  const LineupIssue(this.kind, [this.playerId]);
  @override
  String toString() => '${kind.name}${playerId == null ? '' : ':$playerId'}';
}

class Lineup {
  static const maxBench = 7;
  final Formation formation;
  final List<String> starters; // player id per formation slot
  final List<String> bench;
  const Lineup(this.formation, this.starters, [this.bench = const []]);

  /// Empty list means valid. The goalkeeper slot must hold a goalkeeper.
  List<LineupIssue> validate(Iterable<Player> squad, int round) {
    final byId = {for (final p in squad) p.id: p};
    final issues = <LineupIssue>[];
    if (starters.length != 11) issues.add(const LineupIssue(LineupIssueKind.wrongCount));
    if (bench.length > maxBench) issues.add(const LineupIssue(LineupIssueKind.benchTooLarge));
    final seen = <String>{};
    for (final id in [...starters, ...bench]) {
      if (!seen.add(id)) {
        issues.add(LineupIssue(LineupIssueKind.duplicate, id));
        continue;
      }
      final p = byId[id];
      if (p == null) {
        issues.add(LineupIssue(LineupIssueKind.unknownPlayer, id));
      } else if (p.isInjured(round)) {
        issues.add(LineupIssue(LineupIssueKind.injured, id));
      } else if (p.isSuspended) {
        issues.add(LineupIssue(LineupIssueKind.suspended, id));
      }
    }
    final gk = starters.isEmpty ? null : byId[starters.first];
    if (gk == null || gk.primary != Position.gk && gk.secondary != Position.gk) {
      issues.add(const LineupIssue(LineupIssueKind.noGoalkeeper));
    }
    return issues;
  }
}

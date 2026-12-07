import 'package:cfm_core/cfm_core.dart';

/// The user's lineup before the matchday bench is cut: XI by slot plus every other
/// squad member in the user's order (first 7 available are the matchday bench).
class LineupDraft {
  final Formation formation;
  final List<String> starters;
  final List<String> bench;
  const LineupDraft(this.formation, this.starters, this.bench);

  Lineup toLineup(Iterable<Player> squad, int round) {
    final byId = {for (final p in squad) p.id: p};
    final matchday = <String>[];
    for (final id in bench) {
      if (matchday.length == Lineup.maxBench) break;
      if (byId[id]!.isAvailable(round)) matchday.add(id);
    }
    return Lineup(formation, starters, matchday);
  }

  /// Ids on the matchday bench (for the UI divider).
  Set<String> matchdayBench(Iterable<Player> squad, int round) => toLineup(squad, round).bench.toSet();
}

/// Draft from the core's auto-pick: XI, then bench, then the rest by overall.
LineupDraft draftFromAuto(List<Player> squad, Formation f, int round, Balance b) {
  final l = autoLineup(squad, f, round, b);
  final used = {...l.starters, ...l.bench};
  final rest = [for (final p in squad) if (!used.contains(p.id)) p]
    ..sort((x, y) => y.attributes.overall(y.primary, b) - x.attributes.overall(x.primary, b));
  return LineupDraft(f, l.starters, [...l.bench, for (final p in rest) p.id]);
}

LineupDraft? swapSlots(LineupDraft d, int i, int j) {
  if (i == j) return null;
  final s = [...d.starters];
  final t = s[i];
  s[i] = s[j];
  s[j] = t;
  return LineupDraft(d.formation, s, d.bench);
}

/// Put [benchId] into [slot]; the starter takes the bench player's place in the row.
LineupDraft swapStarterWithBench(LineupDraft d, int slot, String benchId) {
  final s = [...d.starters];
  final b = [...d.bench];
  final at = b.indexOf(benchId);
  final out = s[slot];
  s[slot] = benchId;
  b[at] = out;
  return LineupDraft(d.formation, s, b);
}

/// First problem with the XI itself (injured, suspended, no goalkeeper in slot 0), or null.
LineupIssue? firstIssue(LineupDraft d, List<Player> squad, int round) {
  final issues = d.toLineup(squad, round).validate(squad, round);
  return issues.isEmpty ? null : issues.first;
}

/// After a round or a squad change: replace unavailable or departed starters with the best
/// available player for the slot (keeping the user's other picks) and move available ones to
/// the end of the bench row. Departed players leave the draft; new squad players join the bench.
LineupDraft repairForRound(LineupDraft d, List<Player> squad, int round, Balance b) {
  final byId = {for (final p in squad) p.id: p};
  final starters = [...d.starters];
  var bench = [
    for (final id in d.bench) if (byId.containsKey(id)) id,
    for (final p in squad) if (!d.starters.contains(p.id) && !d.bench.contains(p.id)) p.id,
  ];
  for (var i = 0; i < starters.length; i++) {
    final current = byId[starters[i]];
    if (current != null && current.isAvailable(round)) continue;
    final pos = d.formation.slots[i].position;
    Player? best;
    var bestV = -1;
    for (final id in bench) {
      final p = byId[id]!;
      // A departed starter must be replaced even by an unavailable player; validation flags it.
      final v = p.attributes.overall(pos, b) + (p.primary == pos || p.secondary == pos ? 100 : 0) +
          (p.isAvailable(round) ? 1000 : 0);
      if ((p.isAvailable(round) || current == null) && v > bestV) {
        best = p;
        bestV = v;
      }
    }
    if (best == null) continue; // cannot happen with 16+ players; validation will flag it
    bench = [for (final id in bench) if (id != best.id) id, if (current != null) starters[i]];
    starters[i] = best.id;
  }
  return LineupDraft(d.formation, starters, bench);
}

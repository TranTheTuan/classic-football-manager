import '../model/balance.dart';
import '../model/formation.dart';
import '../model/lineup.dart';
import '../model/player.dart';
import '../model/tactics.dart';

/// Mean overall of the starting XI (whole points).
int lineupStrength(Lineup l, Map<String, Player> squad, Balance b) {
  var sum = 0;
  for (var i = 0; i < l.starters.length; i++) {
    sum += squad[l.starters[i]]!.attributes.overall(l.formation.slots[i].position, b);
  }
  return sum ~/ l.starters.length;
}

/// Stronger sides attack, weaker sides defend, close matches stay balanced.
Tactics aiTactics(int ownStrength, int oppStrength, Balance b) {
  final edge = b.integer('season.aiEdge');
  final d = ownStrength - oppStrength;
  if (d >= edge) return const Tactics(mentality: Mentality.attacking);
  if (d <= -edge) return const Tactics(mentality: Mentality.defensive);
  return const Tactics();
}

const aiFormation = Formation.f442;

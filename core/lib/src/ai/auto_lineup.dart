import '../model/balance.dart';
import '../model/formation.dart';
import '../model/lineup.dart';
import '../model/player.dart';
import '../model/position.dart';

/// Best available XI for [formation] (greedy by slot order) plus a 7-man bench
/// that includes a keeper when one is left. Skips injured and suspended players.
/// Ties resolve by squad order, so the result is deterministic.
Lineup autoLineup(List<Player> squad, Formation formation, int round, Balance b) {
  final pool = [for (final p in squad) if (p.isAvailable(round)) p];
  int ov(Player p, Position pos) => p.attributes.overall(pos, b);

  Player? best(Position pos, Iterable<Player> from) {
    Player? top;
    var topV = -1;
    for (final p in from) {
      final v = ov(p, pos) + (p.primary == pos || p.secondary == pos ? 100 : 0);
      if (v > topV) {
        top = p;
        topV = v;
      }
    }
    return top;
  }

  final starters = <Player>[];
  for (final slot in formation.slots) {
    final p = best(slot.position, pool);
    if (p == null) break;
    starters.add(p);
    pool.remove(p);
  }
  final bench = <Player>[];
  final gk = best(Position.gk, pool.where((p) => p.primary == Position.gk));
  if (gk != null) {
    bench.add(gk);
    pool.remove(gk);
  }
  pool.sort((a, c) => ov(c, c.primary) - ov(a, a.primary));
  bench.addAll(pool.take(Lineup.maxBench - bench.length));
  return Lineup(formation, [for (final p in starters) p.id], [for (final p in bench) p.id]);
}

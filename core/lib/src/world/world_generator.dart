import '../model/attributes.dart';
import '../model/balance.dart';
import '../model/club.dart';
import '../model/player.dart';
import '../model/position.dart';
import '../rng/rng.dart';
import 'name_pools.dart';

class World {
  final int seed;
  final List<Club> clubs;
  const World(this.seed, this.clubs);

  @override
  bool operator ==(Object other) {
    if (other is! World || other.seed != seed || other.clubs.length != clubs.length) return false;
    for (var i = 0; i < clubs.length; i++) {
      if (clubs[i] != other.clubs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(seed, Object.hashAll(clubs));
}

/// 16 clubs x 25 players; deterministic for (seed, balance, names).
World generateWorld(int seed, Balance b, NamePools names, {int clubCount = 16}) {
  final rng = Rng(seed);
  int g(String k) => b.integer('gen.$k');

  // Unique club names.
  final combos = [
    for (final p in names.places)
      for (final s in names.suffixes) '$p $s'
  ];
  rng.fork('clubnames').shuffle(combos);

  // Strength spread: club i (before shuffle) gets base from max down to min.
  final bases = [
    for (var i = 0; i < clubCount; i++)
      g('clubBaseMax') - i * (g('clubBaseMax') - g('clubBaseMin')) ~/ (clubCount - 1)
  ];
  rng.fork('tiers').shuffle(bases);

  final clubs = <Club>[];
  for (var c = 0; c < clubCount; c++) {
    final cid = 'c${(c + 1).toString().padLeft(2, '0')}';
    final r = rng.fork(cid);
    final usedNames = <String>{};
    final players = <Player>[];
    final counts = {
      Position.gk: g('gk'), Position.def: g('def'), Position.mid: g('mid'), Position.fwd: g('fwd'),
    };
    for (final pos in Position.values) {
      for (var i = 0; i < counts[pos]!; i++) {
        final id = '$cid-p${(players.length + 1).toString().padLeft(2, '0')}';
        players.add(generatePlayer(id, pos, bases[c], r, b, names, usedNames));
      }
    }
    clubs.add(Club(id: cid, name: combos[c], players: players));
  }
  return World(seed, clubs);
}

/// Bell-shaped integer in [-spread, spread] (sum of 3 uniforms).
int _bell(Rng r, int spread) {
  final n = 3;
  var s = 0;
  for (var i = 0; i < n; i++) {
    s += r.nextInt(2 * spread + 1);
  }
  return s ~/ n - spread;
}

int _clamp(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

/// One generated player around [clubBase]; adds his name to [used] (names are unique within it).
Player generatePlayer(String id, Position pos, int clubBase, Rng r, Balance b, NamePools names, Set<String> used) {
  int g(String k) => b.integer('gen.$k');
  final ageValue = b.ints('gen.ageValuePerMille');
  final ageMin = g('ageMin'), ageMax = g('ageMax');
  final age = _clamp(g('ageCenter') + _bell(r, 8), ageMin, ageMax);
  final target = _clamp(clubBase + _bell(r, g('playerSpread')), 30, 90);

  final w = b.overallWeights[pos]!;
  final v = <int>[];
  for (var i = 0; i < Balance.attributeNames.length; i++) {
    // Attributes that matter for the position sit near target; others lower.
    final base = w[i] == 0 ? target - 15 : target;
    v.add(_clamp(base + _bell(r, 5), 1, 99));
  }
  final attrs = Attributes(
      pace: v[0], passing: v[1], shooting: v[2], tackling: v[3],
      positioning: v[4], goalkeeping: v[5], stamina: v[6]);

  String name;
  do {
    final cu = r.pick(names.cultures);
    name = '${r.pick(cu.first)} ${r.pick(cu.last)}';
  } while (!used.add(name));

  final overall = attrs.overall(pos, b);
  final d = _clamp(overall - 30, 0, 100);
  final value = d * d * d * g('valueK') * ageValue[age - ageMin] ~/ 1000;
  return Player(
    id: id, name: name, age: age, primary: pos, attributes: attrs,
    wage: value ~/ g('wageDivisor') + 1,
    contractEndSeason: g('startSeason') + r.nextInt(g('contractMaxYears')),
    value: value,
  );
}

import 'dart:convert';
import 'dart:io';

import 'package:cfm_core/cfm_core.dart';

Map<String, dynamic> loadJson(String f) => jsonDecode(File('../data/$f').readAsStringSync());
Balance loadBalance() => Balance.fromJson(loadJson('balance.json'));
NamePools loadNames() => NamePools.fromJson(loadJson('names.json'));

int _c(int v) => v < 1 ? 1 : (v > 99 ? 99 : v);

/// Copy of a squad with ids prefixed and every skill attribute shifted by [d].
List<Player> variant(List<Player> ps, String prefix, [int d = 0]) => [
      for (final p in ps)
        Player(
          id: '$prefix${p.id}', name: p.name, age: p.age, primary: p.primary,
          secondary: p.secondary,
          attributes: Attributes(
            pace: _c(p.attributes.pace + d), passing: _c(p.attributes.passing + d),
            shooting: _c(p.attributes.shooting + d), tackling: _c(p.attributes.tackling + d),
            positioning: _c(p.attributes.positioning + d),
            goalkeeping: _c(p.attributes.goalkeeping + d), stamina: p.attributes.stamina,
          ),
          wage: p.wage, contractEndSeason: p.contractEndSeason, value: p.value,
        )
    ];

TeamSheet sheet(List<Player> squad, Balance b, [Tactics t = const Tactics(), Formation? f]) =>
    TeamSheet(autoLineup(squad, f ?? Formation.f442, 0, b), t, {for (final p in squad) p.id: p});

/// Aggregates over many matches.
class Agg {
  int n = 0, hw = 0, d = 0, aw = 0, goals = 0, homeGoals = 0, awayGoals = 0, yellow = 0, red = 0, injuries = 0, shots = 0;
  void add(MatchResult r) {
    n++;
    if (r.homeGoals > r.awayGoals) {
      hw++;
    } else if (r.homeGoals == r.awayGoals) {
      d++;
    } else {
      aw++;
    }
    goals += r.homeGoals + r.awayGoals;
    homeGoals += r.homeGoals;
    awayGoals += r.awayGoals;
    shots += r.stats.home.shots + r.stats.away.shots;
    for (final e in r.events) {
      if (e.type == EventType.yellow) yellow++;
      if (e.type == EventType.red) red++;
      if (e.type == EventType.injury) injuries++;
    }
  }

  @override
  String toString() =>
      'n=$n goals=${(goals / n).toStringAsFixed(2)} shots=${(shots / n).toStringAsFixed(1)} '
      'H/D/A=${(hw * 100 / n).toStringAsFixed(1)}/${(d * 100 / n).toStringAsFixed(1)}/${(aw * 100 / n).toStringAsFixed(1)} '
      'Y=${(yellow / n).toStringAsFixed(2)} R=${(red / n).toStringAsFixed(3)} inj=${(injuries / n).toStringAsFixed(3)}';
}

/// [n] matches of club squads vs clones shifted by [awayBoost]; tactics per side.
Agg run(int n, Balance b, NamePools names,
    {int awayBoost = 0, Tactics home = const Tactics(), Tactics away = const Tactics(), bool swap = false}) {
  final agg = Agg();
  for (var i = 0; i < n; i++) {
    final w = generateWorld(i % 40 + 1, b, names);
    final sq = w.clubs[(i ~/ 40) % 16].players;
    final a = sheet(sq, b, home), z = sheet(variant(sq, 'x-', awayBoost), b, away);
    agg.add(simulate(swap ? MatchInput(z, a, b) : MatchInput(a, z, b), i));
  }
  return agg;
}

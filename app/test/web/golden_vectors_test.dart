// Proves the engine gives the same matches on the web (JS integers) as on the VM.
// The browser test runner serves no assets, so the data files come in as defines:
//   m(){ python3 -c "import json;print(json.dumps(json.load(open('../data/$1')),separators=(',',':')))"; }
//   flutter test --platform chrome test/web "--dart-define=BALANCE=$(m balance.json)" "--dart-define=NAMES=$(m names.json)"
// Without the defines the test is skipped.
import 'dart:convert';

import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter_test/flutter_test.dart';

// Copied from core/test/match/golden/vectors.json: (seed, home goals, away goals, hash).
const vectors = [
  (1, 3, 1, 1136032742),
  (2, 0, 1, 1180586685),
  (3, 3, 0, 3673987672),
  (4, 5, 2, 3411854862),
  (5, 1, 1, 1210811361),
];

int hash(MatchResult r) {
  var h = 0x811C9DC5;
  for (final c in '${r.homeGoals}-${r.awayGoals}|${r.events.join(';')}'.codeUnits) {
    h = ((h ^ c) * 31 + 7) & 0xFFFFFFFF;
  }
  return h;
}

int _c(int v) => v < 1 ? 1 : (v > 99 ? 99 : v);

List<Player> clone(List<Player> ps) => [
      for (final p in ps)
        Player(
          id: 'x-${p.id}', name: p.name, age: p.age, primary: p.primary, secondary: p.secondary,
          attributes: Attributes(
            pace: _c(p.attributes.pace), passing: _c(p.attributes.passing), shooting: _c(p.attributes.shooting),
            tackling: _c(p.attributes.tackling), positioning: _c(p.attributes.positioning),
            goalkeeping: _c(p.attributes.goalkeeping), stamina: p.attributes.stamina,
          ),
          wage: p.wage, contractEndSeason: p.contractEndSeason, value: p.value,
        )
    ];

const _balance = String.fromEnvironment('BALANCE'), _names = String.fromEnvironment('NAMES');

void main() {
  test('golden match vectors', skip: _balance.isEmpty ? 'run with the BALANCE and NAMES defines' : null, () async {
    final d = GameData.fromJson(jsonDecode(_balance), jsonDecode(_names));
    final b = d.balance;
    final squad = generateWorld(1, b, d.names).clubs[0].players;
    TeamSheet sheet(List<Player> s) =>
        TeamSheet(autoLineup(s, Formation.f442, 0, b), const Tactics(), {for (final p in s) p.id: p});
    final input = MatchInput(sheet(squad), sheet(clone(squad)), b);
    for (final (seed, h, a, hh) in vectors) {
      final r = simulate(input, seed);
      expect([r.homeGoals, r.awayGoals], [h, a], reason: 'seed $seed');
      expect(hash(r), hh, reason: 'seed $seed');
    }
  });
}

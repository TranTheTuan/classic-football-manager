import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/online/profile_snapshot.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));

void main() {
  test('the snapshot carries every field of the comparison popup, in plain JSON', () {
    final g = GameController(data, seed: 3, clock: () => 1700000000000);
    g.updateClub(name: 'Hanam United', country: 'Vietnam', fanClub: 'Hanam Fans', city: 'Phu Ly');
    g.updateCoach(name: 'Tuan', country: 'Vietnam');
    g.setFormation(Formation.f433);
    g.playRound();
    final s = buildProfileSnapshot(g);

    expect(jsonDecode(jsonEncode(s)), s, reason: 'only JSON types');
    expect(s['profileVersion'], 1);
    expect(s['coach'], {'name': 'Tuan', 'country': 'Vietnam'});
    expect(s['club'], containsPair('name', 'Hanam United'));
    expect(s['club'], containsPair('city', 'Phu Ly'));
    expect(s['club'], containsPair('foundedMs', 1700000000000));
    expect(s['club'], containsPair('stadium', 'Hanam United Stadium'));
    expect(s['club'], containsPair('capacity', null));
    expect(s['cash'], g.cash);
    expect(s['squadValue'], g.squad.fold<int>(0, (a, p) => a + p.value));
    expect(s['strength'], g.ownStrength);
    expect(s['form'], g.lastFive);
    expect(s['season'], g.season);
    expect(s['position'], g.position);
    expect(s['lastSeason'], isNull, reason: 'no season finished yet');
    expect(s['titles'], 0);
    expect(s['formation'], '4-3-3');
    final avg = g.squad.fold<int>(0, (a, p) => a + p.age) / g.squad.length;
    expect(s['averageAge'] as double, closeTo(avg, 0.05));
  });

  test('the XI lists the starters in slot order with their slot position and quality', () {
    final g = GameController(data, seed: 3, clock: () => 0);
    final xi = buildProfileSnapshot(g)['xi'] as List;
    expect(xi, hasLength(11));
    for (var i = 0; i < 11; i++) {
      final p = g.playersById[g.starters[i]]!;
      final row = xi[i] as Map;
      expect([row['slot'], row['name'], row['pos'], row['age']], [i, p.name, p.primary.name, p.age]);
      expect([row['x'], row['y']], [g.formation.slots[i].x, g.formation.slots[i].y]);
      expect(row['quality'], p.attributes.overall(p.primary, data.balance));
    }
    expect((xi.first as Map)['pos'], 'gk');
  });

  test('a finished season shows as last season, and a league win counts as a title', () {
    final g = GameController(data, seed: 3, clock: () => 0);
    while (!g.isOver) {
      g.playRound();
    }
    g.startNextSeason();
    final s = buildProfileSnapshot(g);
    final last = s['lastSeason'] as Map;
    expect(last['season'], 1);
    expect(last['position'], inInclusiveRange(1, 16));
    expect(s['titles'], last['position'] == 1 ? 1 : 0);
  });
}

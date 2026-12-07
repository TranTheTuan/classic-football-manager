import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());

void main() {
  test('two full seasons: valid lineup every round, points add up, next season resets', () {
    final c = GameController(GameData.fromJson(j('balance.json'), j('names.json')), seed: 5);
    for (var season = 1; season <= 2; season++) {
      expect(c.season, season);
      var decisive = 0, draws = 0;
      while (!c.isOver) {
        expect(c.issues, isEmpty, reason: 'season $season round ${c.round}');
        c.playRound();
        for (final m in c.lastRound) {
          m.result.homeGoals == m.result.awayGoals ? draws++ : decisive++;
        }
      }
      expect(c.round, 30);
      expect(c.table.fold<int>(0, (s, r) => s + r.points), 3 * decisive + 2 * draws);
      expect(c.championId, isNotNull);
      c.startNextSeason();
      expect(c.round, 0);
    }
  });

  test('training every round with the whole XI; the season still completes and skills only go up', () {
    final c = GameController(GameData.fromJson(j('balance.json'), j('names.json'), j('training.json')), seed: 6);
    for (final id in ['pass-move', 'tackling', 'long-run']) {
      c.addExercise(id);
    }
    final start = {for (final p in c.squad) p.id: p.attributes.values.fold(0, (a, v) => a + v)};
    while (!c.isOver) {
      c.clearPlayers();
      c.selectPlayers(c.starters);
      c.startTraining();
      expect(c.issues, isEmpty, reason: 'round ${c.round}');
      c.playRound();
    }
    expect(c.round, 30);
    expect(c.state.trainingSessions, greaterThan(0));
    for (final p in c.squad) {
      expect(p.attributes.values.fold(0, (a, v) => a + v), greaterThanOrEqualTo(start[p.id]!));
    }
  });

  test('selling starters mid-season and signing a won player: lineup stays valid, prizes add up', () {
    var now = 0;
    final c = GameController(GameData.fromJson(j('balance.json'), j('names.json')), seed: 7, clock: () => now);
    var expected = c.cash;
    while (!c.isOver) {
      if (c.round % 5 == 2 && c.squad.length > 18) {
        final id = c.starters[c.round % 11];
        if (c.canRemove(id) == SquadCheck.ok) {
          expected += c.playersById[id]!.value;
          c.sell(id);
        }
      }
      if (c.round == 10) {
        final lot = List.generate(10, (i) => i).firstWhere((i) => c.canBid(i) == BidCheck.ok);
        c.bid(lot);
        now += 3600 * 1000; // AI may outbid; either way the lot settles
        for (final s in c.settle()) {
          if (s.userWon) expected -= s.price;
        }
        for (final p in [...c.pendingSignings]) {
          c.sign(p.id);
        }
      }
      expect(c.issues, isEmpty, reason: 'round ${c.round}');
      c.playRound();
      final m = c.userMatch!;
      final home = m.fixture.homeId == c.userClubId;
      final mine = home ? m.result.homeGoals : m.result.awayGoals, theirs = home ? m.result.awayGoals : m.result.homeGoals;
      expected += mine > theirs ? 300000 : (mine == theirs ? 150000 : 50000);
      expect(c.cash, expected, reason: 'round ${c.round}');
    }
  });
}

import 'dart:convert';

import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import '../match/helpers.dart';

void main() {
  final b = loadBalance();
  final world = generateWorld(7, b, loadNames());
  final start = SeasonState.start(world.clubs, 7, chips: const Chips.all(10));
  final club = start.clubs.first;
  final p0 = club.players.first;

  SeasonState withPlayer(SeasonState s, Player p) => s.copyWith(clubs: replacePlayer(s.clubs, p));
  Player find(SeasonState s, String id) => s.clubs.expand((c) => c.players).firstWhere((p) => p.id == id);

  group('morale tiers', () {
    test('boundaries 49/50/84/85 and values', () {
      expect(moraleTier(49, b), MoraleTier.bad);
      expect(moraleTier(50, b), MoraleTier.average);
      expect(moraleTier(84, b), MoraleTier.average);
      expect(moraleTier(85, b), MoraleTier.high);
      expect([for (final t in MoraleTier.values) moraleValue(t, b)], [40, 70, 100]);
      expect([moraleDown(100, b), moraleDown(60, b), moraleDown(30, b)], [70, 40, 40]);
    });
  });

  group('chips', () {
    test('add, of and JSON', () {
      const c = Chips(injury: 1, morale: 2, condition: 3);
      expect(c.add(CareAction.morale, 5).of(CareAction.morale), 7);
      expect(Chips.fromJson(jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>), c);
    });
  });

  group('care', () {
    test('injury: 5 chips heal fully, bans untouched; refused when healthy or short', () {
      final hurt = withPlayer(start, p0.copyWith(injuredUntilRound: 4, suspendedRounds: 1));
      final s = applyCare(hurt, p0.id, CareAction.injury, b);
      expect(find(s, p0.id).isInjured(s.round), isFalse);
      expect(find(s, p0.id).suspendedRounds, 1);
      expect(s.chips.injury, 5);
      expect(canApplyCare(start, p0, CareAction.injury, b), isFalse);
      final poor = hurt.copyWith(chips: const Chips(injury: 4));
      expect(canApplyCare(poor, find(poor, p0.id), CareAction.injury, b), isFalse);
      expect(() => applyCare(poor, p0.id, CareAction.injury, b), throwsStateError);
    });

    test('morale: one tier per chip, refused at High', () {
      var s = withPlayer(start, p0.copyWith(morale: 30));
      s = applyCare(s, p0.id, CareAction.morale, b);
      expect(find(s, p0.id).morale, 70);
      s = applyCare(s, p0.id, CareAction.morale, b);
      expect(find(s, p0.id).morale, 100);
      expect(s.chips.morale, 8);
      expect(canApplyCare(s, find(s, p0.id), CareAction.morale, b), isFalse);
    });

    test('condition: +15 capped at 100, refused at 100', () {
      var s = withPlayer(start, p0.copyWith(condition: 50));
      s = applyCare(s, p0.id, CareAction.condition, b);
      expect(find(s, p0.id).condition, 65);
      s = applyCare(withPlayer(s, p0.copyWith(condition: 95)), p0.id, CareAction.condition, b);
      expect(find(s, p0.id).condition, 100);
      expect(canApplyCare(s, find(s, p0.id), CareAction.condition, b), isFalse);
    });

    test('only the target player changes; refill adds 10; unknown id throws', () {
      final s = applyCare(withPlayer(start, p0.copyWith(condition: 50)), p0.id, CareAction.condition, b);
      expect(s.clubs.skip(1).map((c) => c.players), start.clubs.skip(1).map((c) => c.players));
      expect(refillChips(start, CareAction.injury, b).chips.injury, 20);
      expect(() => applyCare(start, 'nobody', CareAction.morale, b), throwsArgumentError);
    });
  });

  group('morale after a round', () {
    test('user players rated below 6.0 drop a tier; others and AI clubs keep morale', () {
      bool mine(PlayedMatch m) => m.fixture.homeId == club.id || m.fixture.awayId == club.id;
      // First seed whose user match has a rating below 6.0 (deterministic search).
      var seed = 0;
      bool low(PlayedMatch m) => club.players.any((p) => (m.result.ratings[p.id] ?? 99) < 60);
      while (!low(playRound(start, seed, b).$2.firstWhere(mine))) {
        seed++;
      }
      final (s, played) = playRound(start, seed, b, choices: {club.id: const TeamChoice()});
      final m = played.firstWhere(mine);
      var checked = 0;
      for (final p in club.players) {
        final r = m.result.ratings[p.id];
        final want = r != null && r < 60 ? moraleDown(p.morale, b) : p.morale;
        expect(find(s, p.id).morale, want, reason: '${p.id} rating $r');
        if (r != null && r < 60) checked++;
      }
      expect(checked, greaterThan(0), reason: 'seed should produce a low rating');
      final ai = start.clubs.where((c) => c.id != club.id).expand((c) => c.players);
      expect(ai.every((p) => find(s, p.id).morale == p.morale), isTrue);
    });

    test('without choices nobody changes morale; chips carry over', () {
      final s = playRound(start, 11, b).$1;
      expect(start.clubs.expand((c) => c.players).every((p) => find(s, p.id).morale == p.morale), isTrue);
      expect(s.chips, start.chips);
    });
  });

  group('schema', () {
    test('round trip keeps chips and sessions; v1 loads with zeros', () {
      final s = start.copyWith(chips: const Chips(injury: 3, morale: 4, condition: 5), trainingSessions: 2);
      final j = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
      expect(j['schemaVersion'], 4);
      final back = SeasonState.fromJson(j);
      expect([back.chips, back.trainingSessions], [s.chips, 2]);
      final v1 = Map.of(j)
        ..['schemaVersion'] = 1
        ..remove('chips')
        ..remove('trainingSessions');
      final old = SeasonState.fromJson(v1);
      expect([old.chips, old.trainingSessions], [const Chips(), 0]);
    });

    test('next season carries chips and resets sessions', () {
      final s = start.copyWith(trainingSessions: 3).nextSeason(1);
      expect([s.chips, s.trainingSessions], [start.chips, 0]);
    });
  });
}

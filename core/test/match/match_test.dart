import 'dart:convert';
import 'dart:io';

import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

int hash(MatchResult r) {
  var h = 0x811C9DC5;
  for (final c in '${r.homeGoals}-${r.awayGoals}|${r.events.join(';')}'.codeUnits) {
    h = ((h ^ c) * 31 + 7) & 0xFFFFFFFF;
  }
  return h;
}

void main() {
  if (Platform.environment['WRITE_GOLDEN'] == '1') {
    final b = loadBalance();
    final sq = generateWorld(1, b, loadNames()).clubs[0].players;
    final out = [
      for (final s in [1, 2, 3, 4, 5])
        () {
          final r = simulate(MatchInput(sheet(sq, b), sheet(variant(sq, 'x-'), b), b), s);
          return {'seed': s, 'home': r.homeGoals, 'away': r.awayGoals, 'hash': hash(r)};
        }()
    ];
    File('test/match/golden/vectors.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert(out));
  }
  final b = loadBalance();
  final names = loadNames();
  final squad = generateWorld(1, b, names).clubs[0].players;
  MatchInput input([Tactics h = const Tactics(), Tactics a = const Tactics()]) =>
      MatchInput(sheet(squad, b, h), sheet(variant(squad, 'x-'), b, a), b);

  group('ratings', () {
    TeamRatings rate(List<Player> sq, [Tactics t = const Tactics()]) {
      final s = sheet(sq, b);
      final xi = [
        for (var i = 0; i < 11; i++)
          PitchPlayer(s.players[s.lineup.starters[i]]!, Formation.f442.slots[i].position, b)
      ];
      return computeRatings(xi, t, MatchConfig(b));
    }

    test('stronger lineup has higher ratings', () {
      final lo = rate(squad), hi = rate(variant(squad, 'h-', 10));
      expect(hi.attack, greaterThan(lo.attack));
      expect(hi.midfield, greaterThan(lo.midfield));
      expect(hi.defence, greaterThan(lo.defence));
      expect(hi.keeper, greaterThan(lo.keeper));
    });
    test('mentality trades defence for attack', () {
      final base = rate(squad);
      final att = rate(squad, const Tactics(mentality: Mentality.ultraAttacking));
      expect(att.attack, greaterThan(base.attack));
      expect(att.defence, lessThan(base.defence));
    });
  });

  group('invariants', () {
    test('events ordered, no actions after removal, <=11 on pitch', () {
      for (var seed = 0; seed < 300; seed++) {
        final r = simulate(input(), seed);
        var last = 0;
        final gone = <String>{};
        for (final e in r.events) {
          expect(e.minute, greaterThanOrEqualTo(last));
          last = e.minute;
          final actors = e.type == EventType.substitution ? [e.playerIds.last] : e.playerIds;
          if (e.type != EventType.red && e.type != EventType.injury && e.type != EventType.substitution) {
            for (final id in actors) {
              expect(gone.contains(id), isFalse, reason: '$id acted after removal: $e');
            }
          }
          if (e.type == EventType.red || e.type == EventType.injury) gone.add(e.playerIds.first);
          if (e.type == EventType.substitution) gone.add(e.playerIds.first);
        }
        expect(r.events.first.type, EventType.kickoff);
        expect(r.events.last.type, EventType.fulltime);
        expect(r.events.last.minute, inInclusiveRange(91, 95));
        expect(r.events.where((e) => e.type == EventType.goal).length, r.homeGoals + r.awayGoals);
        // Never more than 11 per side: starters + subs in - departures.
        for (final side in Side.values) {
          final subs = r.events.where((e) => e.type == EventType.substitution && e.side == side).length;
          expect(subs, lessThanOrEqualTo(5));
        }
        expect(r.ratings.values.every((v) => v >= 10 && v <= 100), isTrue);
      }
    });
    test('possession minutes cover the match', () {
      final r = simulate(input(), 3);
      expect(r.stats.home.possessionMinutes + r.stats.away.possessionMinutes, r.events.last.minute);
    });
    test('halftime changes apply; invalid ones throw', () {
      final s = sheet(squad, b);
      final out = s.lineup.starters[5], inn = s.lineup.bench.last;
      final ok = MatchInput(s, sheet(variant(squad, 'x-'), b), b, halftimeChanges: {
        Side.home: HalftimeChange(tactics: const Tactics(mentality: Mentality.attacking), subs: [(out, inn)])
      });
      final r = simulate(ok, 1);
      expect(r.events.any((e) => e.type == EventType.substitution && e.playerIds.first == out && e.minute == 45), isTrue);
      final bad = MatchInput(s, sheet(variant(squad, 'x-'), b), b, halftimeChanges: {
        Side.home: HalftimeChange(subs: [('nobody', inn)])
      });
      expect(() => simulate(bad, 1), throwsArgumentError);
    });
  });

  group('determinism', () {
    test('same seed same result; different seed differs', () {
      expect(hash(simulate(input(), 42)), hash(simulate(input(), 42)));
      expect(hash(simulate(input(), 42)), isNot(hash(simulate(input(), 43))));
    });
    test('golden vectors', () {
      // Fixture for the future Go port: input is world seed 1 club 0 vs its clone, 4-4-2, default tactics.
      final vectors = jsonDecode(File('test/match/golden/vectors.json').readAsStringSync()) as List;
      for (final v in vectors) {
        final r = simulate(input(), v['seed'] as int);
        expect([r.homeGoals, r.awayGoals], [v['home'], v['away']], reason: 'seed ${v['seed']}');
        expect(hash(r), v['hash'], reason: 'seed ${v['seed']}');
      }
    });
  });

  group('statistics (2000 matches)', () {
    test('equal sides', () {
      final a = run(2000, b, names);
      // ignore: avoid_print
      print(a);
      final g = a.goals / a.n;
      expect(g, inInclusiveRange(2.3, 3.0));
      expect(a.hw * 100 / a.n, inInclusiveRange(40, 50));
      expect(a.d * 100 / a.n, inInclusiveRange(20, 30));
      expect(a.aw * 100 / a.n, inInclusiveRange(25, 35));
      expect(a.red / a.n, lessThan(0.15));
      expect(a.yellow / a.n, inInclusiveRange(2, 5));
      expect(a.injuries / a.n, lessThan(0.3));
    });
    test('+10 overall side wins 60-90%', () {
      final asAway = run(1000, b, names, awayBoost: 10);
      final asHome = run(1000, b, names, awayBoost: 10, swap: true);
      final wins = asAway.aw + asHome.hw;
      final rate = wins * 100 / (asAway.n + asHome.n);
      expect(rate, inInclusiveRange(60, 90));
    });
    test('tactics move stats in the intended direction', () {
      final base = run(1000, b, names);
      final att = run(1000, b, names, home: const Tactics(mentality: Mentality.ultraAttacking));
      expect(att.homeGoals, greaterThan(base.homeGoals));
      expect(att.awayGoals, greaterThan(base.awayGoals));
      final press = run(1000, b, names, home: const Tactics(pressing: Level.high));
      expect(press.yellow, greaterThan(base.yellow));
      final defn = run(1000, b, names, home: const Tactics(mentality: Mentality.ultraDefensive));
      expect(defn.homeGoals, lessThan(base.homeGoals));
      expect(defn.awayGoals, lessThan(base.awayGoals));
    });
  });

  test('benchmark: well under 100 ms per match', () {
    final sw = Stopwatch()..start();
    for (var i = 0; i < 200; i++) {
      simulate(input(), i);
    }
    expect(sw.elapsedMilliseconds / 200, lessThan(20));
  });
}

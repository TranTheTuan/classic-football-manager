import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import '../match/helpers.dart';

void main() {
  final b = loadBalance();
  final names = loadNames();

  group('fixtures', () {
    final ids = [for (var i = 0; i < 16; i++) 'c$i'];
    final rounds = generateFixtures(ids);
    test('30 rounds of 8', () {
      expect(rounds.length, 30);
      expect(rounds.every((r) => r.length == 8), isTrue);
    });
    test('every ordered pair once; no club twice a round', () {
      final pairs = <String>{};
      for (final r in rounds) {
        final seen = <String>{};
        for (final f in r) {
          expect(pairs.add('${f.homeId}>${f.awayId}'), isTrue);
          expect(seen.add(f.homeId) && seen.add(f.awayId), isTrue);
        }
      }
      expect(pairs.length, 240);
    });
    test('at most two consecutive home or away', () {
      for (final id in ids) {
        var run = 0, last = true;
        for (final r in rounds) {
          final home = r.any((f) => f.homeId == id);
          run = (run > 0 && home == last) ? run + 1 : 1;
          last = home;
          expect(run, lessThanOrEqualTo(2), reason: '$id round ${r.first.round}');
        }
      }
    });
    test('home/away balanced', () {
      for (final id in ids) {
        expect(rounds.expand((r) => r).where((f) => f.homeId == id).length, 15);
      }
    });
  });

  test('table sorts by points, GD, GF with hand-computed results', () {
    FixtureResult r(String h, String a, int hg, int ag) => FixtureResult(Fixture(0, h, a), hg, ag);
    final t = buildTable(['a', 'b', 'c', 'd'], [
      r('a', 'b', 2, 0), r('c', 'd', 1, 1), r('b', 'c', 3, 3), r('d', 'a', 0, 1),
    ]);
    // a: 6pts gd+3 | c: 2pts gf4 gd+0 | d: 1pt gd-1 | b: 1pt gd-5
    expect(t.map((x) => x.clubId), ['a', 'c', 'd', 'b']);
    expect(t.first.points, 6);
    expect(t[1].gf, 4);
    // equal points, gd and gf fall back to club id
    expect(buildTable(['y', 'x'], []).map((x) => x.clubId), ['x', 'y']);
  });

  group('autoLineup', () {
    final squad = generateWorld(2, b, names).clubs[3].players;
    test('valid, keeper present, 7 on bench', () {
      for (final f in Formation.presets) {
        final l = autoLineup(squad, f, 0, b);
        expect(l.validate(squad, 0), isEmpty);
        expect(l.bench.length, 7);
      }
    });
    test('excludes injured and suspended', () {
      final starters = autoLineup(squad, Formation.f442, 0, b).starters;
      final hurt = [
        for (final p in squad)
          if (p.id == starters[1]) p.copyWith(injuredUntilRound: 5)
          else if (p.id == starters[2]) p.copyWith(suspendedRounds: 1)
          else if (p.id == starters[0]) p.copyWith(injuredUntilRound: 5) // the keeper
          else p
      ];
      final l = autoLineup(hurt, Formation.f442, 0, b);
      expect(l.validate(hurt, 0), isEmpty);
      expect({...l.starters, ...l.bench}.intersection({starters[0], starters[1], starters[2]}), isEmpty);
    });
  });

  group('season', () {
    SeasonState play(int seed, [int seasons = 1, void Function(SeasonState, List<PlayedMatch>)? check]) {
      var s = SeasonState.start(generateWorld(seed, b, names).clubs, seed);
      for (var k = 1; k <= seasons; k++) {
        while (!s.isOver) {
          final before = s;
          final (next, played) = playRound(s, seed * 100 + k, b);
          check?.call(before, played);
          s = next;
        }
        if (k < seasons) s = s.nextSeason(seed + k);
      }
      return s;
    }

    void invariants(SeasonState before, List<PlayedMatch> played) {
      final all = {for (final c in before.clubs) for (final p in c.players) p.id: p};
      for (final pm in played) {
        for (final l in [pm.homeLineup, pm.awayLineup]) {
          for (final id in [...l.starters, ...l.bench]) {
            final p = all[id]!;
            expect(p.isSuspended, isFalse, reason: 'suspended $id played');
            expect(p.isInjured(before.round), isFalse, reason: 'injured $id played');
          }
        }
      }
    }

    test('season end: points, squads, played counts', () {
      final s = play(1, 1, invariants);
      expect(s.results.length, 240);
      final t = s.table;
      final decisive = s.results.where((r) => r.homeGoals != r.awayGoals).length;
      expect(t.fold<int>(0, (a, r) => a + r.points), 3 * decisive + 2 * (240 - decisive));
      expect(t.every((r) => r.played == 30), isTrue);
      expect(s.clubs.every((c) => c.players.length == 25), isTrue);
    });
    test('10 seasons x 20 seeds without violation; strong club contends', () {
      var top3 = 0, seasons = 0, weakTitles = 0;
      for (var seed = 1; seed <= 20; seed++) {
        var s = SeasonState.start(generateWorld(seed, b, names).clubs, seed);
        for (var k = 1; k <= 10; k++) {
          int str(Club c) => lineupStrength(autoLineup(c.players, aiFormation, 0, b),
              {for (final p in c.players) p.id: p}, b);
          final ranked = [...s.clubs]..sort((x, y) => str(y) - str(x));
          while (!s.isOver) {
            final before = s;
            final (next, played) = playRound(s, seed * 100 + k, b);
            invariants(before, played);
            s = next;
          }
          final t = s.table.map((r) => r.clubId).toList();
          seasons++;
          if (t.indexOf(ranked.first.id) < 3) top3++;
          if (t.first == ranked.last.id) weakTitles++;
          s = s.nextSeason(seed + k);
        }
      }
      expect(top3 / seasons, greaterThan(0.5));
      expect(weakTitles, 0);
    });
    test('deterministic', () {
      String sig(SeasonState s) => s.results.map((r) => '${r.homeGoals}${r.awayGoals}').join(',');
      expect(sig(play(7, 2)), sig(play(7, 2)));
      expect(sig(play(7)), isNot(sig(play(8))));
    });
    test('under 2 s per season', () {
      final sw = Stopwatch()..start();
      play(3);
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });
  });
}

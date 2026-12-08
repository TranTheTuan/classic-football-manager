import 'dart:convert';

import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import '../match/helpers.dart';

/// Results for club 'a' against 'b' in the given scores (a's goals first, a at home).
List<FixtureResult> games(List<(int, int)> scores) =>
    [for (final (x, y) in scores) FixtureResult(Fixture(0, 'a', 'b'), x, y)];

void main() {
  final b = loadBalance();

  group('clubSeasonStats', () {
    test('runs, totals and biggest win', () {
      // W W D W L W W W
      final st = clubSeasonStats(games([(1, 0), (2, 0), (1, 1), (3, 1), (0, 2), (4, 0), (1, 0), (2, 1)]), 'a');
      expect([st.won, st.drawn, st.lost, st.gf, st.ga], [6, 1, 1, 14, 5]);
      expect([st.winRun, st.unbeatenRun], [3, 4]);
      expect(st.bigWin, const BigWin(4, 0, 'b'));
    });

    test('counts the away side and ignores other clubs', () {
      final r = [FixtureResult(Fixture(0, 'b', 'a'), 0, 3), FixtureResult(Fixture(0, 'b', 'c'), 5, 0)];
      final st = clubSeasonStats(r, 'a');
      expect([st.won, st.gf, st.ga, st.bigWin], [1, 3, 0, const BigWin(3, 0, 'b')]);
    });

    test('no win gives no biggest win; equal margins keep the earlier', () {
      expect(clubSeasonStats(games([(0, 1), (1, 1)]), 'a').bigWin, isNull);
      expect(clubSeasonStats(games([(2, 0), (3, 1)]), 'a').bigWin, const BigWin(2, 0, 'b'));
    });
  });

  test('leader breaks ties by lower id and ignores zeros', () {
    expect(leader({'p2': 3, 'p1': 3, 'p3': 1}), ('p1', 3));
    expect(leader({'p1': 0}), isNull);
    expect(leader({}), isNull);
  });

  test('player stats: apps for everyone rated, goals from goal events, best per match', () {
    var s = SeasonState.start(generateWorld(4, b, loadNames()).clubs, 4);
    final (s1, played) = playRound(s, 40, b);
    for (final pm in played) {
      for (final id in pm.result.ratings.keys) {
        expect(s1.playerStats[id]!.apps, 1);
      }
    }
    final goals = <String, int>{};
    for (final pm in played) {
      for (final e in pm.result.events.where((e) => e.type == EventType.goal)) {
        goals[e.playerIds.first] = (goals[e.playerIds.first] ?? 0) + 1;
      }
    }
    expect(goals, isNotEmpty);
    for (final e in goals.entries) {
      expect([s1.playerStats[e.key]!.goals, s1.playerStats[e.key]!.best], [e.value, e.value]);
    }
    s = playRound(s1, 41, b).$1;
    for (final e in s.playerStats.entries) {
      expect(e.value.best, lessThanOrEqualTo(e.value.goals));
      expect(e.value.assists, isNull);
    }
  });

  test('recording stats does not change match results', () {
    final s = SeasonState.start(generateWorld(4, b, loadNames()).clubs, 4);
    final withStats = s.copyWith(playerStats: {'x': const PlayerSeasonStats(apps: 9)});
    String sig(SeasonState st) => [for (final m in playRound(st, 40, b).$2) '${m.result.homeGoals}-${m.result.awayGoals}'].join();
    expect(sig(withStats), sig(s));
  });

  group('history', () {
    SeasonState playSeason(SeasonState s) {
      while (!s.isOver) {
        s = playRound(s, 40 + s.round, b).$1;
      }
      return s;
    }

    final world = generateWorld(4, b, loadNames());
    final club = world.clubs[3];
    final done = playSeason(SeasonState.start(world.clubs, 4));

    test('season end appends a summary with the table position and adds career totals', () {
      final next = done.nextSeason(9, historyClubId: club.id);
      final h = next.history!;
      final st = clubSeasonStats(done.results, club.id);
      final pos = done.table.indexWhere((r) => r.clubId == club.id) + 1;
      expect(h.seasons.single, SeasonSummary(1, pos, st.won, st.drawn, st.lost, st.gf, st.ga, st.winRun, st.unbeatenRun, st.bigWin));
      final p = club.players.firstWhere((p) => done.playerStats.containsKey(p.id));
      expect(h.career[p.id], CareerEntry(p.name, done.playerStats[p.id]!));
      expect(h.career.keys.every((id) => club.players.any((p) => p.id == id)), isTrue);
      expect(next.playerStats, isEmpty);
      expect(h.leagueTitles, pos == 1 ? 1 : 0);
    });

    test('history carries over and grows; without a club id it is untouched', () {
      final s2 = playSeason(done.nextSeason(9, historyClubId: club.id));
      final s3 = s2.nextSeason(10, historyClubId: club.id);
      expect(s3.history!.seasons.map((x) => x.season), [1, 2]);
      final p = s3.history!.career.keys.first;
      expect(s3.history!.career[p]!.stats.apps,
          (done.playerStats[p]?.apps ?? 0) + (s2.playerStats[p]?.apps ?? 0));
      expect(s2.nextSeason(10).history, s2.history);
    });

    test('schema 4 round trip keeps stats and history; schema 3 loads empty', () {
      final s = playRound(done.nextSeason(9, historyClubId: club.id), 50, b).$1;
      final j = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
      final back = SeasonState.fromJson(j);
      expect(back.history, s.history);
      expect(back.playerStats, s.playerStats);
      final old = SeasonState.fromJson(Map.of(j)
        ..['schemaVersion'] = 3
        ..remove('playerStats')
        ..remove('history'));
      expect([old.playerStats, old.history, old.cash], [isEmpty, isNull, s.cash]);
    });
  });

  test('renameClub changes only that club name', () {
    final s = SeasonState.start(generateWorld(4, b, loadNames()).clubs, 4);
    final r = renameClub(s, s.clubs[2].id, 'New Name');
    expect(r.clubs[2].name, 'New Name');
    expect([r.clubs[2].players, r.clubs[1].name], [s.clubs[2].players, s.clubs[1].name]);
  });

  test('profiles, tactics and formation names round-trip', () {
    T rt<T>(Map<String, dynamic> j, T Function(Map<String, dynamic>) f) =>
        f(jsonDecode(jsonEncode(j)) as Map<String, dynamic>);
    const club = ClubProfile(fanClub: 'Fans', city: 'Leeds', country: 'England', awayShirt: 5, crest: 2);
    expect(rt(club.toJson(), ClubProfile.fromJson), club);
    const coach = CoachProfile(name: 'Manager', country: 'Wales');
    expect(rt(coach.toJson(), CoachProfile.fromJson), coach);
    const t = Tactics(mentality: Mentality.attacking, pressing: Level.high, width: Level.low);
    expect(rt(t.toJson(), Tactics.fromJson), t);
    expect(Formation.byName('4-2-3-1'), Formation.f4231);
    expect(() => Formation.byName('5-5-0'), throwsFormatException);
  });
}

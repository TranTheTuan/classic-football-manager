import 'dart:convert';

import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import '../match/helpers.dart';

void main() {
  final b = loadBalance();
  final world = generateWorld(7, b, loadNames());
  final start = SeasonState.start(world.clubs, 7, cash: 1000);
  final club = start.clubs.first;

  SeasonState withSquad(List<Player> players) =>
      start.copyWith(clubs: [Club(id: club.id, name: club.name, players: players), ...start.clubs.skip(1)]);

  test('money format', () {
    expect([5000000, 2500000, 1250000, 1205000, 850999, 1000, 999, 0].map(formatMoney),
        ['5M', '2.5M', '1.25M', '1.2M', '850K', '1K', '999', '0']);
  });

  test('sell adds value, release adds nothing; both remove the player', () {
    final p = club.players.last;
    final sold = sellPlayer(start, club.id, p.id, b);
    expect(sold.cash, 1000 + p.value);
    expect(sold.clubs.first.players.any((x) => x.id == p.id), isFalse);
    final released = releasePlayer(start, club.id, p.id, b);
    expect([released.cash, released.clubs.first.players.length], [1000, club.players.length - 1]);
  });

  test('min squad 16: 17 may drop one, 16 may not', () {
    final keep17 = club.players.take(17).toList();
    expect(canRemove(withSquad(keep17), club.id, keep17.last.id, b), SquadCheck.ok);
    final keep16 = club.players.take(16).toList();
    expect(canRemove(withSquad(keep16), club.id, keep16.last.id, b), SquadCheck.tooFew);
    expect(() => sellPlayer(withSquad(keep16), club.id, keep16.last.id, b), throwsStateError);
  });

  test('the last goalkeeper cannot leave', () {
    final gks = club.players.where((p) => p.primary == Position.gk).toList();
    final oneGk = [gks.first, ...club.players.where((p) => p.primary != Position.gk)];
    expect(canRemove(withSquad(oneGk), club.id, gks.first.id, b), SquadCheck.lastGoalkeeper);
    expect(canRemove(start, club.id, gks.first.id, b), SquadCheck.ok);
  });

  test('sign only below 26', () {
    final extra = world.clubs[1].players;
    final s25 = start.copyWith(pendingSignings: [extra[0], extra[1]]);
    expect(canSign(s25, club.id, extra[0].id, b), SquadCheck.ok);
    final s26 = signPending(s25, club.id, extra[0].id, b);
    expect([s26.clubs.first.players.length, s26.pendingSignings.length], [26, 1]);
    expect(canSign(s26, club.id, extra[1].id, b), SquadCheck.squadFull);
    expect(canSign(s26, club.id, 'nobody', b), SquadCheck.notFound);
  });

  test('round prize: user club only, by result', () {
    final s = SeasonState.start(world.clubs, 7, cash: 0);
    final (after, played) = playRound(s, 1, b, choices: {club.id: const TeamChoice()});
    final pm = played.firstWhere((m) => m.fixture.homeId == club.id || m.fixture.awayId == club.id);
    final home = pm.fixture.homeId == club.id;
    final mine = home ? pm.result.homeGoals : pm.result.awayGoals, theirs = home ? pm.result.awayGoals : pm.result.homeGoals;
    expect(after.cash, mine > theirs ? 300000 : (mine == theirs ? 150000 : 50000));
    final (ai, _) = playRound(s, 1, b);
    expect(ai.cash, 0);
  });

  test('schema 3 round trip; v2 loads with default cash and nothing pending', () {
    final s = start.copyWith(cash: 777, pendingSignings: [world.clubs[1].players.first]);
    final j = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
    final back = SeasonState.fromJson(j);
    expect([back.cash, back.pendingSignings.single.id, back.auction], [777, world.clubs[1].players.first.id, null]);
    final v2 = Map.of(j)
      ..['schemaVersion'] = 2
      ..remove('cash')
      ..remove('pendingSignings');
    final old = SeasonState.fromJson(v2, defaultCash: 5000000);
    expect([old.cash, old.pendingSignings], [5000000, isEmpty]);
    final next = s.nextSeason(2);
    expect([next.cash, next.pendingSignings.length], [777, 1]);
  });
}

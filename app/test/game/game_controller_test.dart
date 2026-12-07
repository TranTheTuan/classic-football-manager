import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/game/lineup_editing.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'));

String sig(GameController c) => c.table.map((r) => '${r.clubId}:${r.points}:${r.gf}').join(',');

void main() {
  test('new game: 16 clubs, median-strength user club, valid lineup', () {
    final c = GameController(data, seed: 3);
    expect(c.state.clubs.length, 16);
    expect(c.issues, isEmpty);
    expect(c.canPlay, isTrue);
    expect(c.starters.length, 11);
    expect(c.benchRow.length, 14);
    expect({...c.starters, ...c.benchRow}.length, 25);
    int strength(Club cl) => lineupStrength(autoLineup(cl.players, aiFormation, 0, data.balance),
        {for (final p in cl.players) p.id: p}, data.balance);
    final ranked = c.state.clubs.map(strength).toList()..sort();
    expect(strength(c.userClub), ranked[8]);
    expect(c.matchdayBench.length, 7);
  });

  test('swap bench into slot; starter goes to the bench row', () {
    final c = GameController(data, seed: 3);
    final out = c.starters[5];
    final inn = c.benchRow.firstWhere((id) => c.playersById[id]!.primary == Position.mid);
    expect(c.swapStarterWithBench(5, inn), isNull);
    expect(c.starters[5], inn);
    expect(c.benchRow, contains(out));
    expect(c.benchRow, isNot(contains(inn)));
    expect(c.issues, isEmpty);
  });

  test('swap two slots', () {
    final c = GameController(data, seed: 3);
    final a = c.starters[1], b = c.starters[2];
    expect(c.swapSlots(1, 2), isNull);
    expect([c.starters[1], c.starters[2]], [b, a]);
  });

  test('moving a non-goalkeeper into slot 0 is rejected, state unchanged', () {
    final c = GameController(data, seed: 3);
    final before = c.starters;
    final issue = c.swapSlots(0, 1);
    expect(issue?.kind, LineupIssueKind.noGoalkeeper);
    expect(c.starters, before);
  });

  test('an injured bench player cannot be moved in', () {
    final c = GameController(data, seed: 3);
    final victim = c.benchRow.first;
    c.state = SeasonState(c.state.season, [
      for (final cl in c.state.clubs)
        cl.id != c.userClubId
            ? cl
            : Club(id: cl.id, name: cl.name, players: [
                for (final p in cl.players) p.id == victim ? p.copyWith(injuredUntilRound: 9) : p
              ])
    ], c.state.fixtures, c.state.round, c.state.results, c.state.yellows);
    final before = c.starters;
    final issue = c.swapStarterWithBench(3, victim);
    expect(issue?.kind, LineupIssueKind.injured);
    expect(c.starters, before);
  });

  test('same seed and edits give the same table; tactics reach the match', () {
    GameController play() {
      final c = GameController(data, seed: 5);
      c.setTactics(const Tactics(mentality: Mentality.ultraAttacking));
      for (var i = 0; i < 5; i++) {
        c.playRound();
      }
      return c;
    }

    final a = play(), b = play();
    expect(sig(a), sig(b));
    final m = a.userMatch!;
    final t = m.fixture.homeId == a.userClubId ? m.homeTactics : m.awayTactics;
    expect(t.mentality, Mentality.ultraAttacking);
    expect(a.lastFive.length, 5);
  });

  test('repairForRound replaces an unavailable starter', () {
    final c = GameController(data, seed: 3);
    final draft = LineupDraft(c.formation, c.starters, c.benchRow);
    final victim = c.starters[7];
    final hurt = [for (final p in c.squad) p.id == victim ? p.copyWith(injuredUntilRound: 5) : p];
    final fixed = repairForRound(draft, hurt, 1, data.balance);
    expect(fixed.starters[7], isNot(victim));
    expect(fixed.bench.last, victim);
    expect(firstIssue(fixed, hurt, 1), isNull);
  });

  test('five seeds play a full season; lineup valid every round; season end and next season', () {
    for (var seed = 1; seed <= 5; seed++) {
      final c = GameController(data, seed: seed);
      while (!c.isOver) {
        expect(c.issues, isEmpty, reason: 'seed $seed round ${c.round}');
        c.playRound();
      }
      expect(c.round, 30);
      expect(c.canPlay, isFalse);
      expect(c.championId, c.table.first.clubId);
      expect(() => c.playRound(), throwsStateError);
      c.startNextSeason();
      expect(c.round, 0);
      expect(c.season, 2);
      expect(c.canPlay, isTrue);
      expect(c.lastFive, isEmpty);
    }
  });

  test('home and away views are consistent', () {
    final c = GameController(data, seed: 2);
    final f = c.nextFixture!;
    expect(c.isHome, f.homeId == c.userClubId);
    expect(c.opponent!.id, c.isHome ? f.awayId : f.homeId);
    expect(c.position, inInclusiveRange(1, 16));
  });

  test('chips: start at 10, care spends them, refill adds 10', () {
    final c = GameController(data, seed: 3);
    expect(c.chips, const Chips.all(10));
    final p = c.squad.first;
    expect(c.canCare(p.id, CareAction.condition), isFalse, reason: 'starts at 100');
    expect(c.canCare(p.id, CareAction.injury), isFalse, reason: 'not injured');
    c.care(p.id, CareAction.morale);
    expect(c.playersById[p.id]!.morale, 100);
    expect(c.chips.morale, 9);
    expect(c.canCare(p.id, CareAction.morale), isFalse);
    c.refill(CareAction.injury);
    expect(c.chips.injury, 20);
  });
}

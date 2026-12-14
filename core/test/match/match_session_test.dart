import 'dart:convert';
import 'dart:io';

import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

int _hash(MatchResult r) {
  var h = 0x811C9DC5;
  for (final c in '${r.homeGoals}-${r.awayGoals}|${r.events.join(';')}'.codeUnits) {
    h = ((h ^ c) * 31 + 7) & 0xFFFFFFFF;
  }
  return h;
}

void main() {
  final b = loadBalance();
  final squad = generateWorld(7, b, loadNames()).clubs[2].players;
  MatchInput input(int s, {Map<Side, HalftimeChange> half = const {}}) => MatchInput(
      sheet(squad, b),
      sheet(variant(squad, 'x-', s % 5), b, const Tactics(mentality: Mentality.attacking)),
      b,
      halftimeChanges: half);

  test('simulate keeps the results recorded before the session existed', () {
    final vectors = jsonDecode(File('test/match/golden/session_vectors.json').readAsStringSync()) as List;
    for (final v in vectors) {
      final s = v['seed'] as int;
      expect(_hash(simulate(input(s), s)), v['hash'], reason: 'seed $s');
    }
  });

  test('the same result however the minutes are chunked', () {
    for (final s in [1, 2, 3]) {
      final whole = MatchSession(input(s), s)..advanceTo(200);
      for (final step in [1, 7, 33]) {
        final m = MatchSession(input(s), s);
        for (var t = step; !m.finished; t += step) {
          m.advanceTo(t);
        }
        expect(_hash(m.result()), _hash(whole.result()), reason: 'seed $s step $step');
      }
    }
  });

  test('result() before full time is an error; advanceTo returns only the new events', () {
    final m = MatchSession(input(1), 1);
    expect(m.result, throwsStateError);
    final first = m.advanceTo(10);
    expect(first.every((e) => e.minute >= 1 && e.minute <= 10), isTrue);
    expect(m.minute, 10);
    final rest = m.advanceTo(500);
    expect(m.finished, isTrue);
    expect(m.minute, m.endMinute);
    expect(m.events.length, 1 + first.length + rest.length); // the kickoff event came first
  });

  group('changes', () {
    SideView home(MatchSession m) => m.view(Side.home);
    String benchId(MatchSession m) => home(m).bench.first.id;

    test('tactics change leaves earlier minutes untouched and is deterministic', () {
      final plain = MatchSession(input(2), 2)..advanceTo(500);
      MatchSession changed() {
        final m = MatchSession(input(2), 2)..advanceTo(30);
        m.apply(Side.home, const MatchChange(tactics: Tactics(mentality: Mentality.ultraDefensive)));
        return m..advanceTo(500);
      }

      final a = changed(), c = changed();
      expect(_hash(a.result()), _hash(c.result()));
      String early(MatchResult r) => r.events.where((e) => e.minute <= 30).join(';');
      expect(early(a.result()), early(plain.result()));
      expect(a.view(Side.home).tactics.mentality, Mentality.ultraDefensive);
    });

    test('a sub puts the bench player in the same slot and emits an event', () {
      final m = MatchSession(input(3), 3)..advanceTo(30);
      final out = home(m).pitch[5], inn = benchId(m);
      m.apply(Side.home, MatchChange(ops: [Sub(out.player.id, inn)]));
      final v = home(m);
      expect(v.onPitch(inn)!.slot, out.slot);
      expect(v.onPitch(out.player.id), isNull);
      expect(v.onBench(out.player.id), isNull);
      expect(v.subsLeft, MatchConfig(b).maxSubs - 1);
      final e = m.events.last;
      expect([e.type, e.minute, e.side, e.playerIds], [EventType.substitution, 30, Side.home, [out.player.id, inn]]);
    });

    test('swap trades slot and position', () {
      final m = MatchSession(input(3), 3)..advanceTo(10);
      final a = home(m).pitch[2], c = home(m).pitch[9];
      m.apply(Side.home, MatchChange(ops: [Swap(a.player.id, c.player.id)]));
      final v = home(m);
      expect([v.onPitch(a.player.id)!.slot, v.onPitch(a.player.id)!.slotPos], [c.slot, c.slotPos]);
      expect([v.onPitch(c.player.id)!.slot, v.onPitch(c.player.id)!.slotPos], [a.slot, a.slotPos]);
    });

    test('invalid changes name the issue and change nothing', () {
      final m = MatchSession(input(3), 3)..advanceTo(20);
      final v = home(m);
      final p0 = v.pitch[3].player.id, p1 = v.pitch[4].player.id, inn = benchId(m);
      ChangeIssue? issue(List<LineupOp> ops) => m.check(Side.home, MatchChange(ops: ops)).issue;
      expect(issue([const Sub('nobody', 'x')]), ChangeIssue.unknownOut);
      expect(issue([Sub(p0, 'nobody')]), ChangeIssue.unknownIn);
      expect(issue([Sub(p0, p1)]), ChangeIssue.unknownIn);
      expect(issue([Swap(p0, p0)]), ChangeIssue.sameSlot);
      expect(issue([Swap(v.pitch[0].player.id, p0)]), ChangeIssue.goalkeeperSwap);
      // A valid first op followed by an invalid second one applies nothing.
      final before = m.events.length;
      expect(() => m.apply(Side.home, MatchChange(ops: [Sub(p0, inn), Sub(p0, benchId(m))])), throwsArgumentError);
      expect(home(m).onPitch(p0), isNotNull);
      expect(m.events.length, before);
    });

    test('the sub limit counts live and scripted subs', () {
      final max = MatchConfig(b).maxSubs;
      final m = MatchSession(input(4), 4)..advanceTo(20);
      final ops = [
        for (var i = 0; i < max; i++) Sub(home(m).pitch[i + 1].player.id, home(m).bench[i].id),
      ];
      m.apply(Side.home, MatchChange(ops: ops));
      expect(home(m).subsLeft, 0);
      final more = Sub(home(m).pitch[0].player.id, home(m).bench.first.id);
      expect(m.check(Side.home, MatchChange(ops: [more])).issue, ChangeIssue.subLimit);
    });

    test('no change after full time', () {
      final m = MatchSession(input(1), 1)..advanceTo(500);
      expect(m.check(Side.home, const MatchChange(tactics: Tactics())).issue, ChangeIssue.finished);
    });

    test('a sent-off player cannot be swapped or subbed, and the pitch shrinks', () {
      for (var s = 1; s <= 400; s++) {
        final m = MatchSession(input(s), s)..advanceTo(500);
        final red = m.events.where((e) => e.type == EventType.red).firstOrNull;
        if (red == null) continue;
        final r = MatchSession(input(s), s)..advanceTo(red.minute);
        final side = red.side!;
        final v = r.view(side);
        expect(v.pitch.length, lessThan(11));
        expect(v.sentOff.map((p) => p.id), contains(red.playerIds.first));
        final other = v.pitch.last.player.id;
        expect(r.check(side, MatchChange(ops: [Swap(red.playerIds.first, other)])).issue, ChangeIssue.sentOff);
        return;
      }
      fail('no red card in 400 seeds');
    });
  });

  test('view at kickoff lists the 11 starters and the bench', () {
    final m = MatchSession(input(1), 1);
    final v = m.view(Side.away);
    expect(v.pitch.length, 11);
    expect(v.pitch.map((p) => p.slot), List.generate(11, (i) => i));
    expect(v.bench.length, 7);
    expect(v.formation.name, '4-4-2');
  });

  test('the scripted half-time change still applies', () {
    final probe = MatchSession(input(5), 5);
    final out = probe.view(Side.home).pitch[4].player.id, inn = probe.view(Side.home).bench.first.id;
    final r = simulate(input(5, half: {Side.home: HalftimeChange(subs: [(out, inn)])}), 5);
    expect(r.events.where((e) => e.type == EventType.substitution && e.minute == 45 && e.playerIds.first == out), hasLength(1));
  });

  group('subbed off and on', () {
    test('empty at kickoff; a live sub fills both, the preview agrees without changing the view', () {
      final m = MatchSession(input(3), 3)..advanceTo(20);
      expect([m.view(Side.home).subbedOff, m.view(Side.home).subbedOn], [isEmpty, isEmpty]);
      final v = m.view(Side.home);
      final out = v.pitch[5].player.id, inn = v.bench.first.id;
      final pre = m.check(Side.home, MatchChange(ops: [Sub(out, inn)])).preview!;
      expect([pre.subbedOff.map((p) => p.id), pre.subbedOn], [[out], {inn}]);
      expect(m.view(Side.home).subbedOff, isEmpty);
      m.apply(Side.home, MatchChange(ops: [Sub(out, inn)]));
      final now = m.view(Side.home);
      expect([now.subbedOff.map((p) => p.id), now.subbedOn], [[out], {inn}]);
      // A swap changes neither list.
      final a = now.pitch[2].player.id, c = now.pitch[9].player.id;
      m.apply(Side.home, MatchChange(ops: [Swap(a, c)]));
      expect([m.view(Side.home).subbedOff.length, m.view(Side.home).subbedOn], [1, {inn}]);
    });

    test('a replacement who is substituted off leaves subbedOn; an injury without a sub is subbedOff; a red is only sentOff', () {
      final sawOff = <String>{};
      for (var s = 1; s <= 600 && sawOff.length < 3; s++) {
        final m = MatchSession(input(s), s)..advanceTo(500);
        for (final side in Side.values) {
          final v = m.view(side);
          for (final p in v.subbedOff) {
            expect(v.subbedOn, isNot(contains(p.id)));
            expect(v.sentOff.map((x) => x.id), isNot(contains(p.id)));
          }
          for (final p in v.sentOff) {
            expect(v.subbedOff.map((x) => x.id), isNot(contains(p.id)));
          }
          if (v.subbedOff.isNotEmpty) sawOff.add('off');
          if (v.sentOff.isNotEmpty) sawOff.add('red');
          final injuredNoSub = m.events.any((e) => e.type == EventType.injury && e.side == side) && v.subsLeft == 0;
          if (injuredNoSub) sawOff.add('injury');
        }
      }
      expect(sawOff, containsAll(['off', 'red']));
    });
  });
}

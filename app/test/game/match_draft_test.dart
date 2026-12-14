import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/game/live_match_controller.dart';
import 'package:cfm_app/game/match_draft.dart';
import 'package:cfm_app/game/match_draft_ops.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));

LiveMatchController liveAt(int minute, {int seed = 5}) {
  final g = GameController(data, seed: seed, clock: () => 0)..startMatch(tick: const Duration(days: 1));
  g.live!.live.advanceTo(minute);
  return g.live!;
}

String idAt(MatchDraft d, int slot) => d.slots[slot]!;

void main() {
  group('opsFor', () {
    List<String> show(List<LineupOp>? ops) => [
          for (final o in ops!)
            switch (o) {
              Sub(:final out, :final inn) => 'sub $out>$inn',
              Swap(:final a, :final b) => 'swap $a,$b',
            }
        ];
    test('a live pitch that moved behind the target is stale, not a crash', () {
      // a was injured and left the pitch with no replacement; the target still has him on it
      expect(opsFor([null, 'b'], ['b', 'a']), isNull);
    });
    test('identity gives nothing; a sub in the same slot gives one Sub', () {
      expect(opsFor(['a', 'b', 'c'], ['a', 'b', 'c']), isEmpty);
      expect(show(opsFor(['a', 'b', 'c'], ['a', 'x', 'c'])), ['sub b>x']);
    });
    test('the incoming player lands in another slot: Sub then Swap', () {
      // x comes on and plays where c was; c takes b's slot; b goes off.
      expect(show(opsFor(['a', 'b', 'c'], ['a', 'c', 'x'])), ['sub b>x', 'swap x,c']);
    });
    test('a pure position swap gives one Swap; sent-off slots stay empty', () {
      expect(show(opsFor(['a', 'b', null, 'c'], ['c', 'b', null, 'a'])), ['swap a,c']);
    });
    test('applying the ops to the live arrangement always gives the target', () {
      final r = Random(7);
      for (var n = 0; n < 300; n++) {
        final live = List<String?>.generate(11, (i) => 'p$i');
        final bench = List.generate(7, (i) => 'b$i');
        final target = List<String?>.of(live)..shuffle(r);
        // bring in some bench players
        for (var k = 0; k < r.nextInt(4); k++) {
          target[r.nextInt(11)] = bench[k];
        }
        if (target.toSet().length != 11) continue; // duplicate: not a valid arrangement
        final pitch = List<String?>.of(live);
        for (final op in opsFor(live, target)!) {
          switch (op) {
            case Sub(:final out, :final inn):
              pitch[pitch.indexOf(out)] = inn;
            case Swap(:final a, :final b):
              final x = pitch.indexOf(a), y = pitch.indexOf(b);
              pitch[x] = b;
              pitch[y] = a;
          }
        }
        expect(pitch, target);
      }
    });
  });

  group('draft arrangement', () {
    test('a bench player onto a starter changes the draft only, with one incoming and one outgoing', () {
      final c = liveAt(20);
      final d = c.draft, v = c.live.session.view(c.userSide);
      final inn = d.bench.first, out = idAt(d, 5);
      final events = c.live.session.events.length;
      expect(d.swap(const DraftBench('x'), const DraftSlot(5)), isNotNull); // not a bench player
      expect(d.swap(DraftBench(inn), const DraftSlot(5)), isNull);
      expect([idAt(d, 5), d.bench.contains(out), d.incoming, d.outgoing, d.dirty, d.subsLeft], [inn, true, {inn}, {out}, true, v.subsLeft - 1]);
      expect(c.live.session.view(c.userSide).onPitch(out), isNotNull);
      expect(c.live.session.events.length, events);
      d.cancel();
      expect([d.dirty, idAt(d, 5)], [false, out]);
      c.dispose();
    });

    test('dragging the taken-off player back onto his replacement restores everything', () {
      final c = liveAt(20);
      final d = c.draft;
      final inn = d.bench.first, out = idAt(d, 5);
      d.swap(DraftBench(inn), const DraftSlot(5));
      expect(d.swap(DraftBench(out), const DraftSlot(5)), isNull);
      expect([idAt(d, 5), d.dirty, d.incoming, d.outgoing, d.subsLeft], [out, false, isEmpty, isEmpty, c.live.session.view(c.userSide).subsLeft]);
      c.dispose();
    });

    test('dragging him onto another starter keeps the replacement on the pitch: one substitution', () {
      final c = liveAt(20);
      final d = c.draft;
      final inn = d.bench.first, out = idAt(d, 5), other = idAt(d, 7);
      d.swap(DraftBench(inn), const DraftSlot(5));
      expect(d.swap(DraftBench(out), const DraftSlot(7)), isNull);
      expect([idAt(d, 5), idAt(d, 7), d.incoming, d.outgoing, d.bench.contains(other)], [inn, out, {inn}, {other}, true]);
      expect(d.subsLeft, c.live.session.view(c.userSide).subsLeft - 1);
      expect(c.confirm(), isNull);
      final now = c.live.session.view(c.userSide);
      expect([now.onPitch(inn)!.slot, now.onPitch(out)!.slot], [5, 7]);
      c.dispose();
    });

    test('refusals leave the arrangement alone: goalkeeper swap, no subs left, frozen player', () {
      final c = liveAt(20);
      final d = c.draft;
      expect(d.swap(const DraftSlot(0), const DraftSlot(3)), ChangeIssue.goalkeeperSwap);
      expect([idAt(d, 0), d.dirty], [c.live.session.view(c.userSide).pitch[0].player.id, false]);
      // Use every substitution, confirm, then a further one is refused.
      final max = c.live.session.view(c.userSide).subsLeft;
      for (var k = 0; k < max; k++) {
        expect(d.swap(DraftBench(d.bench[k]), DraftSlot(k + 1)), isNull);
      }
      expect(c.confirm(), isNull);
      expect(c.draft.subsLeft, 0);
      expect(c.draft.swap(DraftBench(c.draft.bench.first), const DraftSlot(2)), ChangeIssue.subLimit);
      expect(c.draft.dirty, isFalse);
      // A confirmed taken-off player is frozen: not on the bench list any more.
      final off = c.draft.frozenOff.first.id;
      expect(c.draft.bench.contains(off), isFalse);
      expect(c.draft.row.contains(off), isTrue);
      expect(c.draft.swap(DraftBench(off), const DraftSlot(2)), isNotNull);
      c.dispose();
    });

    test('confirm shows markers from the engine afterwards', () {
      final c = liveAt(20);
      final d = c.draft;
      final inn = d.bench.first, out = idAt(d, 5);
      d.swap(DraftBench(inn), const DraftSlot(5));
      expect(c.confirm(), isNull);
      expect([d.subbedOn, d.frozenOff.map((p) => p.id).toList(), d.dirty], [{inn}, [out], false]);
      c.dispose();
    });

    test('a stale draft (the match moved on behind it) applies nothing and rebuilds', () {
      final c = liveAt(20);
      final d = c.draft;
      final inn = d.bench.first, out = idAt(d, 5);
      d.swap(DraftBench(inn), const DraftSlot(5));
      // Behind the draft's back the other subs are used on other slots.
      final v = c.live.session.view(c.userSide);
      final others = [for (final b in v.bench) if (b.id != inn) b.id];
      c.live.session.apply(c.userSide, MatchChange(ops: [for (var k = 0; k < 3; k++) Sub(v.pitch[6 + k].player.id, others[k])]));
      final events = c.live.session.events.length;
      expect(d.confirm(), ChangeIssue.unknownIn);
      expect([d.dirty, c.live.session.events.length, c.live.session.view(c.userSide).onPitch(out) != null], [false, events, true]);
      c.dispose();
    });

    test('tactics are part of the draft', () {
      final c = liveAt(20);
      c.draft.setTactics(const Tactics(mentality: Mentality.ultraAttacking));
      expect(c.draft.dirty, isTrue);
      expect(c.live.session.view(c.userSide).tactics.mentality, isNot(Mentality.ultraAttacking));
      expect(c.confirm(), isNull);
      expect(c.live.session.view(c.userSide).tactics.mentality, Mentality.ultraAttacking);
      c.dispose();
    });
  });
}

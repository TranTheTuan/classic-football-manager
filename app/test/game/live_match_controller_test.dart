import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/game/live_match_controller.dart';
import 'package:cfm_app/game/match_draft.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));

GameController game([int seed = 5]) => GameController(data, seed: seed, clock: () => 1700000000000);

void main() {
  test('startMatch leaves the season alone; finishMatch gives the same other fixtures as playRound', () {
    final a = game(), b = game();
    final before = jsonEncode(a.toSave());
    a.startMatch(tick: const Duration(days: 1));
    expect(jsonEncode(a.toSave()), before);
    a.live!.playOut();
    a.finishMatch();
    expect(a.live, isNull);
    expect(a.round, 1);
    b.playRound();
    List<String> other(GameController g) => [
          for (final m in g.lastRound)
            if (m.fixture.homeId != g.userClubId && m.fixture.awayId != g.userClubId) m.result.events.join()
        ];
    expect(other(a), other(b));
  });

  test('finishMatch before full time throws', () {
    final g = game()..startMatch(tick: const Duration(days: 1));
    expect(g.finishMatch, throwsStateError);
    g.live!.dispose();
  });

  group('clock', () {
    LiveMatchController make([int seed = 5]) => (game(seed)..startMatch(tick: const Duration(days: 1))).live!;

    test('has no pause, speed or skip: steps run through half time, goals and cards to full time', () {
      for (final seed in [1, 2, 3]) {
        final c = make(seed);
        var steps = 0;
        while (!c.finished) {
          c.step();
          steps++;
        }
        expect([c.minute, steps], [c.endMinute, c.endMinute]);
        expect(c.live.session.events.any((e) => e.type == EventType.halftime), isTrue);
        c.step(); // after full time nothing happens
        expect(c.minute, c.endMinute);
        c.dispose();
      }
    });

    test('feed lines per side and commentary follow the engine events', () {
      final c = make();
      c.playOut();
      final goals = c.live.session.events.where((e) => e.type == EventType.goal);
      for (final side in Side.values) {
        expect(c.feedFor(side).where((f) => f.event?.type == EventType.goal).length, goals.where((e) => e.side == side).length);
      }
      expect(c.commentary!.event!.type, EventType.fulltime);
      c.dispose();
    });

    test('confirming tactics and positions leaves notes for the feed', () {
      final c = make();
      c.live.advanceTo(30);
      final d = c.draft;
      d.swap(const DraftSlot(2), const DraftSlot(3));
      d.setTactics(const Tactics(mentality: Mentality.attacking));
      expect(c.confirm(), isNull);
      final texts = c.feedFor(c.userSide).map((f) => f.note).whereType<String>().toList();
      expect(texts, containsAll(['Tactics changed', 'Positions changed']));
      c.dispose();
    });
  });

  testWidgets('the timer plays one minute every 2.5 s and never stops at half time', (tester) async {
    final c = (game()..startMatch()).live!;
    await tester.pump(const Duration(milliseconds: 2500));
    expect(c.minute, 1);
    await tester.pump(const Duration(milliseconds: 2500 * 49));
    expect(c.minute, 50); // through minute 45
    c.dispose();
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/screens/match/event_text.dart';
import 'package:cfm_app/screens/match/match_playback.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';

import '../test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'));

GameController played() => GameController(data, seed: 3)..playRound();

void main() {
  setUpAll(loadAppFonts);

  group('playback', () {
    test('eventsUpTo is monotonic and complete at the end', () {
      final ev = played().userMatch!.result.events;
      expect(eventsUpTo(ev, 0).every((e) => e.minute == 0), isTrue);
      expect(eventsUpTo(ev, 45).any((e) => e.type == EventType.halftime), isTrue);
      expect(eventsUpTo(ev, ev.last.minute), ev);
      var prev = 0;
      for (var m = 0; m <= ev.last.minute; m += 5) {
        final n = eventsUpTo(ev, m).length;
        expect(n, greaterThanOrEqualTo(prev));
        prev = n;
      }
    });

    test('score at the end equals the match result', () {
      final r = played().userMatch!.result;
      final pb = MatchPlayback(r.events)..skipToEnd();
      expect(pb.score, (r.homeGoals, r.awayGoals));
      expect(pb.finished, isTrue);
      pb.dispose();
    });

    test('every event type and an unknown key describe without throwing', () {
      final c = played();
      final names = {for (final p in c.playersById.values) p.id: p.name};
      final ev = [
        for (final t in EventType.values) MatchEvent(10, t, const ['a', 'b'], Side.home, const {'xg': 310}, 'x.$t'),
        const MatchEvent(1, EventType.goal, [], null, {}, 'weird'),
      ];
      for (final e in ev) {
        final l = describeEvent(e, names, {Side.home: 'H', Side.away: 'A'});
        expect(l.title, isNotEmpty);
      }
      expect(describeEvent(ev[EventType.goal.index], names, {Side.home: 'H'}).subtitle, contains('xG 0.31'));
    });
  });

  testWidgets('match feed grows over time, skip finishes, See result opens the result', (t) async {
    final c = GameController(data, seed: 3);
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(CfmApp(controller: c));
    await t.pump();
    await t.tap(ft('Play round'));
    await t.pump();
    expect(ft('See result'), findsNothing);
    await t.pump(const Duration(seconds: 5));
    expect(ft('See result'), findsNothing);
    await t.tap(ft('Skip to end'));
    await t.pump();
    final r = c.userMatch!.result;
    expect(ft('Full time'), findsOneWidget);
    expect(find.bySemanticsLabel('${r.homeGoals} – ${r.awayGoals}'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(ft('See result'));
    await t.pumpAndSettle();
    final m = c.userMatch!;
    final home = c.clubById(m.fixture.homeId).name, away = c.clubById(m.fixture.awayId).name;
    expect(find.bySemanticsLabel('${r.homeGoals} – ${r.awayGoals}'), findsOneWidget);
    expect(ft(home), findsOneWidget);
    expect(ft(away), findsOneWidget);
    final st = r.stats;
    expect(ft((st.home.xgMilli / 1000).toStringAsFixed(1)), findsWidgets);
    expect(ft('${st.home.shots}'), findsWidgets);
    expect(ft('Other results'), findsOneWidget);
    expect(find.textContaining('Player of the match'), findsOneWidget);
    expect(c.lastRound.length, 8);
    await t.tap(ft('Continue'));
    await t.pumpAndSettle();
    expect(ft('Play round'), findsOneWidget);
  });
}

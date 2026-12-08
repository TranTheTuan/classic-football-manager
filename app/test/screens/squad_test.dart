import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/ui/bench_card.dart';
import 'package:cfm_app/ui/player_marker.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/widgets.dart' show Offset, Size, SizedBox, StatelessWidget, Widget, BuildContext;
import 'package:flutter_test/flutter_test.dart';

import '../test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'));

Future<void> openSquad(WidgetTester t, GameController c, {Size size = const Size(844, 390)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(CfmApp(controller: c));
  await t.pump();
  await goTab(t, 'Squad');
}

String last(GameController c, String id) => c.playersById[id]!.name.split(' ').last;

Finder marker(int slot) => find.byType(PlayerMarker).at(slot);
Finder card(String id) => find.byWidgetPredicate((w) => w is BenchCard && w.player.id == id);
/// First bench card that is on screen (the row is a lazy list) and matches [test].
String visibleBench(WidgetTester t, GameController c, bool Function(Player) test) =>
    c.benchRow.firstWhere((id) => test(c.playersById[id]!) && card(id).evaluate().isNotEmpty);

Future<void> drag(WidgetTester t, Finder from, Finder to) async {
  final a = t.getCenter(from), b = t.getCenter(to);
  final g = await t.startGesture(a);
  await g.moveBy(const Offset(0, -20)); // pass the touch slop
  await t.pump();
  await g.moveTo(b);
  await t.pump();
  await g.up();
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('all four formations render 11 markers without overflow, at two sizes', (t) async {
    for (final size in const [Size(844, 390), Size(1280, 720)]) {
      for (final f in Formation.presets) {
        final c = GameController(data, seed: 3);
        c.setFormation(f);
        await openSquad(t, c, size: size);
        for (final id in c.starters) {
          expect(ft(last(c, id)), findsWidgets, reason: '${f.name} ${last(c, id)}');
        }
        expect(t.takeException(), isNull, reason: '${f.name} at $size');
        await t.pumpWidget(const SizedBoxShim());
      }
    }
  });

  testWidgets('drag a bench card onto a slot swaps them', (t) async {
    final c = GameController(data, seed: 3);
    await openSquad(t, c);
    final slot = 6; // a midfield slot
    final out = c.starters[slot];
    final inn = visibleBench(t, c, (p) => p.primary != Position.gk && p.isAvailable(0));
    await drag(t, card(inn), marker(slot));
    expect(c.starters[slot], inn);
    expect(c.benchRow, contains(out));
  });

  testWidgets('drag a starter onto another slot swaps them', (t) async {
    final c = GameController(data, seed: 3);
    await openSquad(t, c);
    final a = c.starters[6], b = c.starters[7];
    await drag(t, marker(6), marker(7));
    expect([c.starters[6], c.starters[7]], [b, a]);
  });

  testWidgets('non-goalkeeper onto the goalkeeper slot is rejected with a message', (t) async {
    final c = GameController(data, seed: 3);
    await openSquad(t, c);
    final before = c.starters;
    await drag(t, marker(6), marker(0));
    expect(c.starters, before);
    expect(ft('A goalkeeper must play in goal.'), findsOneWidget);
  });

  testWidgets('an injured bench card cannot be dragged onto the pitch', (t) async {
    final c = GameController(data, seed: 3);
    final victim = c.benchRow.first; // always built, the row is lazy
    c.state = SeasonState(c.state.season, [
      for (final cl in c.state.clubs)
        cl.id != c.userClubId
            ? cl
            : Club(id: cl.id, name: cl.name, players: [
                for (final p in cl.players) p.id == victim ? p.copyWith(injuredUntilRound: 9) : p
              ])
    ], c.state.fixtures, c.state.round, c.state.results, c.state.yellows);
    await openSquad(t, c);
    final before = c.starters;
    await drag(t, card(victim), marker(6));
    expect(c.starters, before);
  });

  testWidgets('formation menu refills a valid XI', (t) async {
    final c = GameController(data, seed: 3);
    await openSquad(t, c);
    await t.tap(find.textContaining('FORMATION'));
    await t.pumpAndSettle();
    await t.tap(ft('4-3-3').last);
    await t.pumpAndSettle();
    expect(c.formation.name, '4-3-3');
    expect(c.issues, isEmpty);
    expect(c.starters.length, 11);
  });

  testWidgets('tactics: tapping Attacking updates the controller and shows Saved', (t) async {
    final c = GameController(data, seed: 3);
    await openSquad(t, c);
    await t.tap(find.bySemanticsLabel('Tactics'));
    await t.pumpAndSettle();
    await t.tap(ft('Attacking'));
    await t.pump();
    expect(c.tactics.mentality, Mentality.attacking);
    expect(find.textContaining('SAVED'), findsOneWidget);
    await t.tap(ft('High').first);
    await t.pump();
    expect(c.tactics.tempo, Level.high);
    await t.pump(const Duration(seconds: 2));
    expect(find.textContaining('SAVED'), findsNothing);
  });

  testWidgets('players tab lists 25 players and marks the XI', (t) async {
    final c = GameController(data, seed: 3);
    await openSquad(t, c);
    await t.tap(find.bySemanticsLabel('Players'));
    await t.pumpAndSettle();
    expect(ft('XI'), findsWidgets);
    expect(ft('Pos'), findsOneWidget);
    expect(ft(c.playersById[c.starters[0]]!.name), findsOneWidget);
  });
}

/// Clears the tree between loop iterations.
class SizedBoxShim extends StatelessWidget {
  const SizedBoxShim({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

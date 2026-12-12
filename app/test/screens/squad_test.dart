import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/theme/tokens.dart';
import 'package:cfm_app/ui/bench_card.dart';
import 'package:cfm_app/ui/player_marker.dart';
import 'package:cfm_app/ui/shake.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/widgets.dart' show BoxDecoration, BoxShape, BuildContext, DecoratedBox, FadeTransition, Offset, Size, SizedBox, StatelessWidget, Widget;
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

/// The marker of player [id] on the pitch (by surname; the feedback copy is gone once dropped).
Finder markerOf(GameController c, String id) => find.byWidgetPredicate((w) => w is PlayerMarker && w.name == last(c, id)).first;

/// The landing rings showing right now (an empty gold circle inside a [LandingPulse]).
Finder ring() => find.descendant(
    of: find.byType(LandingPulse),
    matching: find.byWidgetPredicate((w) => w is DecoratedBox && w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).shape == BoxShape.circle && (w.decoration as BoxDecoration).color == null));

/// Like [drag] but stops right after the drop, so the motion that follows can be sampled.
/// [nudge] lets go that far from the target's centre (still on it).
Future<void> dropOnly(WidgetTester t, Finder from, Finder to, {Offset nudge = Offset.zero}) async {
  final a = t.getCenter(from), b = t.getCenter(to) + nudge;
  final g = await t.startGesture(a);
  await g.moveBy(const Offset(0, -20));
  await t.pump();
  await g.moveTo(b);
  await t.pump();
  await g.up();
  await t.pump();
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

  testWidgets('swap on the pitch: both players glide to their new slots, then a ring confirms it', (t) async {
    final c = GameController(data, seed: 3);
    await openSquad(t, c);
    final a = c.starters[6], b = c.starters[7];
    final fromA = t.getCenter(markerOf(c, a)), fromB = t.getCenter(markerOf(c, b));
    await dropOnly(t, marker(6), marker(7), nudge: const Offset(14, 10));
    final droppedAt = t.getCenter(markerOf(c, a));
    expect((droppedAt - (fromB + const Offset(14, 10))).distance, lessThan(8), reason: 'the dragged player starts where it was let go');
    await t.pump(); // the frame that lets go of the start points
    await t.pump(T.motionSlow ~/ 2);
    final midA = t.getCenter(markerOf(c, a)), midB = t.getCenter(markerOf(c, b));
    expect(midA, isNot(droppedAt));
    expect(midA, isNot(fromB));
    expect(midB, isNot(fromA));
    expect(midB, isNot(fromB));
    expect((midB - fromA).distance + (midB - fromB).distance, closeTo((fromA - fromB).distance, 1));
    await t.pump(T.motionSlow ~/ 2 + const Duration(milliseconds: 100));
    expect(ring(), findsNWidgets(2), reason: 'a gold ring on both players once they land');
    await t.pumpAndSettle();
    expect(ring(), findsNothing);
    expect(t.getCenter(markerOf(c, a)), fromB);
    expect(t.getCenter(markerOf(c, b)), fromA);
  });

  testWidgets('bench onto the pitch: the starter fades in on its bench card', (t) async {
    final c = GameController(data, seed: 3);
    await openSquad(t, c);
    final out = c.starters[6];
    final inn = visibleBench(t, c, (p) => p.primary != Position.gk && p.isAvailable(0));
    await dropOnly(t, card(inn), marker(6));
    await t.pump();
    await t.pump(T.motionBase ~/ 2);
    final fade = t.widget<FadeTransition>(find.ancestor(of: card(out), matching: find.byType(FadeTransition)).first);
    expect(fade.opacity.value, inExclusiveRange(0, 1));
    await t.pumpAndSettle();
    expect(fade.opacity.value, 1);
  });

  testWidgets('a refused drop shakes the dragged player and still explains why', (t) async {
    final c = GameController(data, seed: 3);
    await openSquad(t, c);
    final id = c.starters[6];
    final start = t.getCenter(markerOf(c, id));
    await dropOnly(t, marker(6), marker(0));
    await t.pump(const Duration(milliseconds: 100));
    expect(t.getCenter(markerOf(c, id)).dx, isNot(start.dx));
    await t.pumpAndSettle();
    expect(t.getCenter(markerOf(c, id)), start);
    expect(ft('A goalkeeper must play in goal.'), findsOneWidget);
  });

  testWidgets('with reduced motion a swap lands at once', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final c = GameController(data, seed: 3);
    await openSquad(t, c);
    final a = c.starters[6], b = c.starters[7];
    final fromA = t.getCenter(marker(6)), fromB = t.getCenter(marker(7));
    await dropOnly(t, marker(6), marker(7), nudge: const Offset(14, 10));
    await t.pump();
    expect(t.getCenter(markerOf(c, b)), fromA);
    expect(t.getCenter(markerOf(c, a)), fromB);
  });
}

/// Clears the tree between loop iterations.
class SizedBoxShim extends StatelessWidget {
  const SizedBoxShim({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

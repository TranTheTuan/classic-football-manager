import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/game/live_match_controller.dart';
import 'package:cfm_app/theme/tokens.dart';
import 'package:cfm_app/ui/bench_card.dart';
import 'package:cfm_app/ui/event_tile.dart';
import 'package:cfm_app/ui/player_marker.dart';
import 'package:cfm_app/ui/swap_markers.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/widgets.dart' show Key, Offset, Opacity, Size;
import 'package:flutter_test/flutter_test.dart';

import '../test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'));

Future<(GameController, LiveMatchController)> open(WidgetTester t, {int seed = 3}) async {
  t.view.physicalSize = const Size(844, 390);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final g = GameController(data, seed: seed);
  await t.pumpWidget(CfmApp(controller: g));
  await t.pump();
  await t.tap(ft('Play round'));
  await t.pump();
  final c = g.live!;
  addTearDown(c.dispose);
  return (g, c);
}

Finder tilesIn(String half) => find.descendant(of: find.byKey(Key('half-$half')), matching: find.byType(EventTile));
Finder benchCard(String id) => find.byWidgetPredicate((w) => w is BenchCard && w.player.id == id);
/// The marker standing in kickoff slot [slot] (no one is sent off in these tests, so slots are in order).
Finder markerAt(int slot) => find.byType(PlayerMarker).at(slot);

Future<void> drag(WidgetTester t, Finder from, Finder to) async {
  final a = t.getCenter(from), b = t.getCenter(to);
  final g = await t.startGesture(a);
  await g.moveBy(const Offset(0, -20)); // pass the touch slop
  await t.pump();
  await g.moveTo(b);
  await t.pump();
  await g.up();
  await t.pump();
}

Future<void> goLineup(WidgetTester t) async {
  await t.tap(find.bySemanticsLabel('Lineup'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('opens on the live page; the clock runs on its own; there is no pause, speed or skip', (t) async {
    final (_, c) = await open(t);
    expect(c.minute, 0);
    expect(ft('Live'), findsWidgets);
    for (final label in ['Pause', 'Resume', 'Skip to end', 'Speed 2x', 'Speed 1x']) {
      expect(find.bySemanticsLabel(label), findsNothing, reason: label);
    }
    await t.pump(const Duration(milliseconds: 2500));
    expect(c.minute, 1);
    await t.pump(const Duration(milliseconds: 2500 * 50));
    expect(c.minute, 51, reason: 'half time does not stop the clock');
    // Events show only in their own half.
    expect(tilesIn('home'), findsNWidgets(c.feedFor(Side.home).length));
    expect(tilesIn('away'), findsNWidgets(c.feedFor(Side.away).length));
    c.playOut();
    await t.pump();
    expect(ft('See result'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the opponent page lists their XI and bench', (t) async {
    final (_, c) = await open(t);
    await t.tap(find.bySemanticsLabel('Opponent'));
    await t.pumpAndSettle();
    final opp = c.userSide == Side.home ? Side.away : Side.home;
    expect(ft('Roles'), findsOneWidget);
    expect(ft(c.live.session.view(opp).pitch.first.player.name), findsOneWidget);
    expect(ft('SUB'), findsWidgets);
  });

  group('lineup page', () {
    testWidgets('a draft substitution shows arrows and glow, changes nothing until Confirm, and Cancel clears it', (t) async {
      final (_, c) = await open(t);
      await goLineup(t);
      final d = c.draft;
      final inn = d.bench.first, out = d.slots[5]!;
      final before = c.live.session.events.length;
      expect(find.byType(SwapBadge), findsNothing);
      await drag(t, benchCard(inn), markerAt(5));
      await t.pumpAndSettle();
      expect(d.dirty, isTrue);
      expect(find.bySemanticsLabel('Substituted on'), findsOneWidget);
      expect(find.bySemanticsLabel('Substituted off'), findsOneWidget);
      expect(find.byType(SwapGlow), findsOneWidget);
      expect(benchCard(out), findsOneWidget, reason: 'the player taken off sits on the bench');
      expect(c.live.session.view(c.userSide).onPitch(out), isNotNull);
      expect(c.live.session.events.where((e) => e.type == EventType.substitution).length, 0);
      expect(c.live.session.events.length, greaterThanOrEqualTo(before));
      await t.tap(ft('Cancel'));
      await t.pumpAndSettle();
      expect([d.dirty, find.byType(SwapBadge).evaluate().length], [false, 0]);
    });

    testWidgets('the player taken off can be dragged back onto his replacement: nothing is left', (t) async {
      final (_, c) = await open(t);
      await goLineup(t);
      final d = c.draft;
      final inn = d.bench.first, out = d.slots[5]!;
      await drag(t, benchCard(inn), markerAt(5));
      await t.pumpAndSettle();
      await drag(t, benchCard(out), markerAt(5));
      await t.pumpAndSettle();
      expect([d.dirty, d.slots[5], find.byType(SwapBadge).evaluate().length], [false, out, 0]);
    });

    testWidgets('after Confirm the arrows stay and the player taken off is dimmed and cannot be dragged', (t) async {
      final (_, c) = await open(t);
      await goLineup(t);
      final d = c.draft;
      final inn = d.bench.first, out = d.slots[5]!;
      await drag(t, benchCard(inn), markerAt(5));
      await t.pumpAndSettle();
      await t.tap(ft('Confirm'));
      await t.pumpAndSettle();
      expect(c.live.session.view(c.userSide).onPitch(inn), isNotNull);
      expect(d.dirty, isFalse);
      expect(find.bySemanticsLabel('Substituted on'), findsOneWidget);
      expect(find.bySemanticsLabel('Substituted off'), findsOneWidget);
      expect(find.byType(SwapGlow), findsNothing);
      final dimmed = find.ancestor(of: benchCard(out), matching: find.byWidgetPredicate((w) => w is Opacity && w.opacity == 0.45));
      expect(dimmed, findsOneWidget);
      // Dragging the dimmed card onto a starter does nothing.
      final target = d.slots[7]!;
      await drag(t, benchCard(out), markerAt(7));
      await t.pumpAndSettle();
      expect([d.dirty, d.slots[7]], [false, target]);
      expect(ft('Subs left ${c.live.session.view(c.userSide).subsLeft}'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('a refused drop shakes and says why: no substitutions left', (t) async {
      final (_, c) = await open(t);
      c.live.advanceTo(20);
      final v = c.live.session.view(c.userSide);
      c.live.session.apply(c.userSide, MatchChange(ops: [for (var k = 0; k < v.subsLeft; k++) Sub(v.pitch[k + 1].player.id, v.bench[k].id)]));
      await t.pump();
      await goLineup(t);
      final d = c.draft;
      await drag(t, benchCard(d.bench.first), markerAt(2));
      await t.pumpAndSettle();
      expect(ft('No substitutions left.'), findsOneWidget);
      expect(d.dirty, isFalse);
    });

    testWidgets('tactics are a draft too: Confirm applies them', (t) async {
      final (_, c) = await open(t);
      await t.tap(find.bySemanticsLabel('Tactics'));
      await t.pumpAndSettle();
      await t.tap(ft('Ultra att'));
      await t.pumpAndSettle();
      expect(c.draft.dirty, isTrue);
      expect(c.live.session.view(c.userSide).tactics.mentality, isNot(Mentality.ultraAttacking));
      await t.tap(ft('Confirm'));
      await t.pumpAndSettle();
      expect(c.live.session.view(c.userSide).tactics.mentality, Mentality.ultraAttacking);
      expect(c.draft.dirty, isFalse);
    });
  });

  testWidgets('back is blocked during a league match; after full time it applies the round', (t) async {
    final (g, c) = await open(t);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(g.live, isNotNull);
    expect(find.byKey(const Key('half-home')), findsOneWidget);
    c.playOut();
    await t.pump();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect([g.live, g.round], [isNull, 1]);
    expect(T.resultWin, isNotNull);
  });
}

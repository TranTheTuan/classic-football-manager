import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/screens/home/last_result_card.dart';
import 'package:cfm_app/ui/app_card.dart' show AppCard, Panel;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';

import '../test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'));

Future<void> boot(WidgetTester t, GameController c) async {
  t.view.physicalSize = const Size(844, 390);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(CfmApp(controller: c));
  await t.pump();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('no match yet: the card says so, is not tappable', (t) async {
    final c = GameController(data, seed: 3);
    await boot(t, c);
    expect(c.lastUserResult, isNull);
    expect(find.descendant(of: find.byType(LastResultCard), matching: ft('No matches played yet')), findsOneWidget);
  });

  testWidgets('after a round: next match above the card, 2:1 split, card shows the score', (t) async {
    final c = GameController(data, seed: 3);
    c.playRound();
    await boot(t, c);
    final next = t.getRect(find.ancestor(of: ft('Next match'), matching: find.byType(Panel)).first);
    final card = t.getRect(find.byType(LastResultCard));
    final form = t.getRect(find.ancestor(of: ft('Form'), matching: find.byType(AppCard)).first);
    expect(next.bottom <= card.top + 1, isTrue);
    expect(next.width, greaterThan(800)); // full width
    expect(form.top >= next.bottom - 1 && card.top >= next.bottom - 1, isTrue);
    expect(card.width / form.width, closeTo(2, 0.35));
    final r = c.lastUserResult!;
    expect(find.descendant(of: find.byType(LastResultCard), matching: find.text('${r.homeGoals} – ${r.awayGoals}')), findsOneWidget);
    expect(find.descendant(of: find.byType(LastResultCard), matching: ft('Round ${r.fixture.round + 1}')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('tapping the card opens the result screen; without match detail it does nothing', (t) async {
    final c = GameController(data, seed: 3);
    c.playRound();
    await boot(t, c);
    await t.ensureVisible(find.byType(LastResultCard));
    await t.tap(find.byType(LastResultCard));
    await t.pumpAndSettle();
    expect(ft('Full time'), findsOneWidget);
    await t.tap(ft('Continue'));
    await t.pumpAndSettle();
    c.lastRound = const [];
    c.notifyListeners();
    await t.pump();
    await t.ensureVisible(find.byType(LastResultCard));
    await t.tap(find.byType(LastResultCard));
    await t.pumpAndSettle();
    expect(ft('Full time'), findsNothing);
  });

  testWidgets('the match hero fills the screen: Play round is in it, the rest is below the fold', (t) async {
    final c = GameController(data, seed: 3);
    await boot(t, c);
    final hero = t.getRect(find.ancestor(of: ft('Next match'), matching: find.byType(Panel)).first);
    final form = t.getRect(find.ancestor(of: ft('Form'), matching: find.byType(AppCard)).first);
    expect(hero.height, greaterThan(250));
    expect(form.top >= hero.bottom - 1, isTrue);
    expect(form.top, greaterThan(360)); // needs a scroll
    expect(ft('Squad status'), findsOneWidget);
    final play = t.getRect(ft('Play round'));
    expect(hero.contains(play.center), isTrue);
    await t.tap(ft('Play round'));
    await t.pump();
    expect(c.live, isNotNull);
    c.live!.dispose();
  });
}

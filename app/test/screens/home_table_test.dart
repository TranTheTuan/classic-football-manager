import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/widgets.dart' show Size;
import '../test_fonts.dart';
import 'package:flutter_test/flutter_test.dart';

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
  testWidgets('home shows club, next opponent, play enabled', (t) async {
    final c = GameController(data, seed: 3);
    await boot(t, c);
    expect(ft(c.userClub.name), findsWidgets);
    expect(ft(c.opponent!.name), findsWidgets);
    expect(ft('Squad ready'), findsOneWidget);
    expect(ft('No matches played yet'), findsNWidgets(2)); // Form and Last result
    expect(ft('Play round'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('home shows five result chips after five rounds', (t) async {
    final c = GameController(data, seed: 3);
    for (var i = 0; i < 5; i++) {
      c.playRound();
    }
    await boot(t, c);
    expect(ft('No matches played yet'), findsNothing);
    final chips = [for (final s in ['W', 'D', 'L']) ...ft(s).evaluate()];
    expect(chips.length, 5);
  });

  testWidgets('invalid lineup disables play and shows the reason', (t) async {
    final c = GameController(data, seed: 3);
    final victim = c.starters[4];
    c.state = SeasonState(c.state.season, [
      for (final cl in c.state.clubs)
        cl.id != c.userClubId
            ? cl
            : Club(id: cl.id, name: cl.name, players: [
                for (final p in cl.players) p.id == victim ? p.copyWith(injuredUntilRound: 9) : p
              ])
    ], c.state.fixtures, c.state.round, c.state.results, c.state.yellows);
    await boot(t, c);
    expect(ft('Lineup needs attention'), findsOneWidget);
    expect(find.textContaining('is injured'), findsOneWidget);
    final before = c.round;
    await t.tap(ft('Play round'));
    await t.pump();
    expect(c.round, before);
  });

  testWidgets('rail moves between Home and Table; table lists clubs with user highlighted', (t) async {
    final c = GameController(data, seed: 3);
    await boot(t, c);
    await goTab(t, 'Table');
    expect(ft('League table'), findsOneWidget);
    expect(ft(c.table.first.clubId == c.userClubId ? c.userClub.name : c.clubById(c.table.first.clubId).name), findsWidgets);
    await goTab(t, 'Home');
    expect(ft('Next match'.toUpperCase()), findsOneWidget);
  });

  testWidgets('squad opens a full-screen route and back returns', (t) async {
    final c = GameController(data, seed: 3);
    await boot(t, c);
    await goTab(t, 'Squad');
    expect(ft('Lineup'), findsOneWidget);
    expect(find.bySemanticsLabel('Tactics'), findsOneWidget);
    await goTab(t, 'Home');
    expect(ft(c.userClub.name), findsWidgets);
  });

  testWidgets('end of season shows champion and next season button', (t) async {
    final c = GameController(data, seed: 3);
    while (!c.isOver) {
      c.playRound();
    }
    await boot(t, c);
    expect(ft('Champions'), findsOneWidget);
    expect(ft('Start next season'), findsOneWidget);
    await t.tap(ft('Start next season'));
    await t.pump();
    expect(c.round, 0);
    expect(c.season, 2);
  });

  testWidgets('play round opens the live match; the round counts once the match is over', (t) async {
    final c = GameController(data, seed: 3);
    await boot(t, c);
    await t.tap(ft('Play round'));
    await t.pump();
    expect(c.round, 0);
    expect(c.live, isNotNull);
    expect(ft('Live'), findsWidgets);
    c.live!.playOut();
    await t.pump();
    await t.tap(ft('See result'));
    await t.pumpAndSettle();
    expect(c.round, 1);
    expect(c.live, isNull);
  });
}

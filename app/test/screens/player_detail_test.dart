import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/screens/player/player_detail_dialog.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';

import '../test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));

Future<GameController> openPlayers(WidgetTester t) async {
  t.view.physicalSize = const Size(844, 390);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final c = GameController(data, seed: 3);
  await t.pumpWidget(CfmApp(controller: c));
  await t.pump();
  await goTab(t, 'Squad');
  await t.tap(find.bySemanticsLabel('Players'));
  await t.pumpAndSettle();
  return c;
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('tapping a player row opens his card; tabs switch', (t) async {
    final c = await openPlayers(t);
    final p = c.playersById[c.starters.first]!;
    await t.tap(find.text(p.name));
    await t.pumpAndSettle();
    expect(find.byType(PlayerDetailDialog), findsOneWidget);
    expect(ft('Injury'), findsWidgets);
    expect(ft('Fit'), findsOneWidget);
    await t.tap(ft('Skills'));
    await t.pumpAndSettle();
    for (final g in ['Defence', 'Attack', 'Physical']) {
      expect(ft(g), findsOneWidget);
    }
    expect(ft('Average'), findsNWidgets(3));
    expect(find.text('${p.attributes.passing}'), findsWidgets);
    await t.tap(find.bySemanticsLabel('Close'));
    await t.pumpAndSettle();
    expect(find.byType(PlayerDetailDialog), findsNothing);
  });

  testWidgets('condition chip raises condition and spends a chip; injury + disabled when fit', (t) async {
    final c = await openPlayers(t);
    final id = c.starters.first;
    c.state = c.state.copyWith(clubs: replacePlayer(c.state.clubs, c.playersById[id]!.copyWith(condition: 40)));
    await t.tap(find.text(c.playersById[id]!.name));
    await t.pumpAndSettle();
    expect(find.text('40%'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Use Condition chip'));
    await t.pumpAndSettle();
    expect(find.text('55%'), findsOneWidget);
    expect(c.chips.condition, 9);
    await t.tap(find.bySemanticsLabel('Use Injury chip'));
    await t.pumpAndSettle();
    expect(c.chips.injury, 10);
  });

  testWidgets('chip bar shows counts and + refills', (t) async {
    final c = await openPlayers(t);
    expect(find.bySemanticsLabel(RegExp('^Injury chips 10')), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Add Morale chips'));
    await t.pump();
    expect(c.chips.morale, 20);
    expect(find.bySemanticsLabel(RegExp('^Morale chips 20')), findsOneWidget);
  });
}

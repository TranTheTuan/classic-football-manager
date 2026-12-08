import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/screens/club/club_store_tab.dart';
import 'package:cfm_app/ui/kit_store_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size, EditableText, Scrollable, PageView;

import '../test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));

Future<GameController> open(WidgetTester t, String tab, {GameController? game, double height = 390}) async {
  final g = game ?? GameController(data, seed: 3, clock: () => 1765152000000);
  t.view.physicalSize = Size(844, height);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(CfmApp(controller: g));
  await t.pump();
  await goTab(t, tab);
  return g;
}

Future<void> tapTab(WidgetTester t, String label) async {
  await t.tap(find.bySemanticsLabel(label));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('menu lists 7 items and fits a 360 px tall screen', (t) async {
    await open(t, 'Club', height: 360);
    await t.tap(find.bySemanticsLabel('Menu'));
    await t.pumpAndSettle();
    for (final l in ['Home', 'Squad', 'Training', 'Transfers', 'Table', 'Club', 'Coach']) {
      expect(ft(l), findsWidgets, reason: l);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('club details: values, `-` for untracked rows, edit validation and rename', (t) async {
    final g = await open(t, 'Club');
    expect(ft('${g.userClub.name} Stadium'), findsOneWidget);
    expect(ft('08/12/2025'), findsOneWidget);
    expect(ft('-'), findsNWidgets(3)); // club level, capacity, city
    await t.tap(find.bySemanticsLabel('Edit club'));
    await t.pump();
    final nameField = find.byType(EditableText).first;
    await t.enterText(nameField, 'ab');
    await t.pump();
    expect(ft('3 to 24 characters'), findsOneWidget);
    final other = g.state.clubs.firstWhere((c) => c.id != g.userClubId).name;
    await t.enterText(nameField, other.toUpperCase());
    await t.pump();
    expect(ft('Another club has this name'), findsOneWidget);
    await t.tap(ft('Confirm'));
    await t.pump();
    expect(g.userClub.name, isNot(other.toUpperCase()));
    await t.enterText(nameField, '  Hanam United ');
    await t.pumpAndSettle(); // the focused field scrolls into view first
    await t.tap(ft('Confirm'));
    await t.pump();
    expect(g.userClub.name, 'Hanam United');
    expect(ft('Hanam United Stadium'), findsOneWidget);
    await goTab(t, 'Table');
    await t.scrollUntilVisible(ft('Hanam United'), 100);
    expect(ft('Hanam United'), findsOneWidget);
  });

  testWidgets('store: shirt asks home or away and the check moves', (t) async {
    final g = await open(t, 'Club');
    await tapTab(t, 'Store');
    await t.tap(find.bySemanticsLabel('Shirt 6'));
    await t.pumpAndSettle();
    await t.tap(ft('Use as away'));
    await t.pumpAndSettle();
    expect(g.clubProfile.awayShirt, 5);
    expect(g.kitFor(g.userClubId, away: true).body, shirtsFor(g.userClubId)[5].body);
    expect(ft('Away'), findsNWidgets(2)); // shirt 6 and the default away GK shirt
    await t.tap(find.bySemanticsLabel('Crest 3'));
    await t.pumpAndSettle();
    await t.tap(ft('Cancel'));
    await t.pumpAndSettle();
    expect(g.clubProfile.crest, 0);
    await t.tap(find.bySemanticsLabel('Crest 3'));
    await t.pumpAndSettle();
    await t.tap(ft('Use this crest'));
    await t.pumpAndSettle();
    expect(g.clubProfile.crest, 2);
    await t.scrollUntilVisible(find.bySemanticsLabel('GK shirt 4'), 100, scrollable: find.descendant(of: find.byType(ClubStoreTab), matching: find.byType(Scrollable)));
    await t.tap(find.bySemanticsLabel('GK shirt 4'));
    await t.pumpAndSettle();
    await t.tap(ft('Use as home GK'));
    await t.pumpAndSettle();
    expect(g.clubProfile.homeGk, 3);
  });

  testWidgets('swiping sideways changes the tab and the name under the title', (t) async {
    await open(t, 'Club');
    expect(ft('Overview'), findsOneWidget);
    await t.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await t.pumpAndSettle();
    expect(ft('Store'), findsOneWidget);
    expect(ft('Overview'), findsNothing);
    await t.fling(find.byType(PageView), const Offset(400, 0), 1000);
    await t.pumpAndSettle();
    expect(ft('Overview'), findsOneWidget);
  });

  testWidgets('season tab after a round; history counts titles', (t) async {
    final g = GameController(data, seed: 3, clock: () => 0)..playRound();
    await open(t, 'Club', game: g);
    await tapTab(t, 'Season');
    expect(ft('Won'), findsOneWidget);
    expect(ft('${g.lastFive.where((r) => r == 'W').length}'), findsWidgets);
    expect(find.textContaining(RegExp(r'\(1\)$')), findsWidgets); // most appearances: 1 match
    expect(ft('Average attendance:'), findsOneWidget);
    while (!g.isOver) {
      g.playRound();
    }
    g.startNextSeason();
    await tapTab(t, 'History');
    expect(find.bySemanticsLabel('League titles ${g.state.history!.leagueTitles}'), findsOneWidget);
    expect(find.bySemanticsLabel('World Cup -'), findsOneWidget);
  });

  testWidgets('coach: rows and edit validation, no New game', (t) async {
    final g = await open(t, 'Coach');
    expect(ft('Manager'), findsOneWidget);
    expect(ft('Balanced'), findsOneWidget);
    expect(ft('4-4-2'), findsOneWidget);
    expect(ft('-'), findsNWidgets(6)); // association and 5 empty form slots (coach level is rich text)
    await t.tap(find.bySemanticsLabel('Edit coach'));
    await t.pump();
    await t.enterText(find.byType(EditableText).first, 'T');
    await t.pump();
    expect(ft('2 to 24 characters'), findsOneWidget);
    await t.enterText(find.byType(EditableText).first, 'Tuan');
    await t.pump();
    await t.tap(ft('Save'));
    await t.pump();
    expect(g.coachProfile.name, 'Tuan');
    expect(ft('New game'), findsNothing);
  });
}

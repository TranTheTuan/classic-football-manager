import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/theme/tokens.dart';
import 'package:cfm_app/ui/nav_rail.dart';
import 'package:flutter/widgets.dart' show FadeTransition, GestureDetector, Size;
import 'package:flutter_test/flutter_test.dart';

import '../test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));

Future<void> openMenu(WidgetTester t) async {
  t.view.physicalSize = const Size(844, 390);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(CfmApp(controller: GameController(data, seed: 3, clock: () => 0)));
  await t.pump();
  await t.tap(find.bySemanticsLabel('Menu'));
  await t.pump();
}

double railLeft(WidgetTester t) => t.getTopLeft(find.byType(NavRail)).dx;

/// Opacity of the fade wrapping menu item [i] (0 = Home).
double itemOpacity(WidgetTester t, int i) =>
    t.widgetList<FadeTransition>(find.descendant(of: find.byType(NavRail), matching: find.byType(FadeTransition))).elementAt(i).opacity.value;

void main() {
  setUpAll(loadAppFonts);

  testWidgets('the menu slides in from the left and its items enter one after another', (t) async {
    await openMenu(t);
    await t.pump(T.motionBase ~/ 2);
    expect(railLeft(t), lessThan(0));
    expect(itemOpacity(t, 0), greaterThan(itemOpacity(t, NavItem.values.length - 1)));
    await t.pumpAndSettle();
    expect(railLeft(t), 0);
    expect(itemOpacity(t, NavItem.values.length - 1), 1);
  });

  testWidgets('closing slides the menu out', (t) async {
    await openMenu(t);
    await t.pumpAndSettle();
    await t.tapAt(const Offset(600, 200)); // the barrier
    await t.pump();
    await t.pump(T.motionBase ~/ 2);
    expect(railLeft(t), lessThan(0));
    await t.pumpAndSettle();
    expect(find.byType(NavRail), findsNothing);
  });

  testWidgets('the selected item highlight spans the whole rail', (t) async {
    await openMenu(t);
    await t.pumpAndSettle();
    final rail = t.getSize(find.byType(NavRail)).width;
    final items = find.descendant(of: find.byType(NavRail), matching: find.byType(GestureDetector));
    expect(items, findsNWidgets(NavItem.values.length));
    for (var i = 0; i < NavItem.values.length; i++) {
      expect(t.getSize(items.at(i)).width, closeTo(rail, 1), reason: NavItem.values[i].name); // less the 1 px rim
    }
  });

  testWidgets('with reduced motion the menu is in place at once', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await openMenu(t);
    await t.pump();
    expect(railLeft(t), 0);
  });
}

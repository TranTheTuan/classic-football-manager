import 'package:cfm_app/theme/app_theme.dart';
import 'package:cfm_app/ui/app_card.dart';
import 'package:cfm_app/ui/condition_bar.dart';
import 'package:cfm_app/ui/nav_rail.dart';
import 'package:cfm_app/ui/position_badge.dart';
import 'package:cfm_app/ui/primary_button.dart';
import 'package:cfm_app/ui/result_chip.dart';
import 'package:cfm_app/ui/segmented_choice.dart';
import 'package:cfm_app/ui/tag_chip.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import '../test_fonts.dart';

Widget host(Widget child) =>
    MaterialApp(theme: buildTheme(), home: Scaffold(body: Center(child: SizedBox(width: 400, child: child))));

void main() {
  testWidgets('buttons call back and disabled one does not', (t) async {
    var taps = 0;
    await t.pumpWidget(host(Column(children: [
      AppButton.primary('Go', onPressed: () => taps++),
      const AppButton.secondary('Off'),
    ])));
    await t.tap(ft('Go'));
    await t.tap(ft('Off'));
    expect(taps, 1);
  });

  testWidgets('position badge shows letters', (t) async {
    await t.pumpWidget(host(const PositionBadge(Position.fwd)));
    expect(ft('FWD'), findsOneWidget);
    await t.pumpWidget(host(const PositionBadge(Position.mid, label: 'CM')));
    expect(ft('CM'), findsOneWidget);
  });

  testWidgets('condition bar clamps', (t) async {
    await t.pumpWidget(host(const Column(children: [ConditionBar(150), ConditionBar(-5)])));
    final fracs = t.widgetList<FractionallySizedBox>(find.byType(FractionallySizedBox)).map((w) => w.widthFactor).toList();
    expect(fracs, [1.0, 0.0]);
  });

  testWidgets('segmented choice reports index', (t) async {
    var picked = -1;
    await t.pumpWidget(host(SegmentedChoice(options: const ['A', 'B', 'C'], selected: 0, onChanged: (i) => picked = i)));
    await t.tap(ft('C'));
    expect(picked, 2);
  });

  testWidgets('nav rail selects', (t) async {
    NavItem? got;
    await t.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Scaffold(body: Row(children: [NavRail(selected: NavItem.home, onSelect: (i) => got = i)]))));
    await t.tap(ft('Table'));
    expect(got, NavItem.table);
  });

  testWidgets('chips, card build at design size without overflow', (t) async {
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(const AppCard(child: Row(children: [ResultChip('W'), TagChip('Inj 2'), TagChip.danger('x')]))));
    expect(t.takeException(), isNull);
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/screens/training/training_result_dialog.dart';
import 'package:cfm_app/ui/position_badge.dart';
import 'package:cfm_app/ui/segmented_choice.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';

import '../test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));

Future<GameController> openTraining(WidgetTester t) async {
  t.view.physicalSize = const Size(844, 390);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final c = GameController(data, seed: 3);
  await t.pumpWidget(CfmApp(controller: c));
  await t.pump();
  await goTab(t, 'Training');
  return c;
}

Future<void> go(WidgetTester t, String label) async {
  await t.tap(ft(label));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  test('controller: max 6 distinct exercises, cost, training keeps selection', () {
    final c = GameController(data, seed: 3);
    expect(c.canTrain, isFalse);
    for (final e in data.training.exercises) {
      c.addExercise(e.id);
    }
    c.addExercise(data.training.exercises.first.id);
    expect(c.trainingExercises.length, 6);
    expect(c.sessionCostPerPlayer, sessionCost(c.trainingExercises, data.balance));
    c.removeExerciseAt(0);
    expect(c.trainingExercises.length, 5);
    final id = c.starters[3];
    c.togglePlayer(id);
    expect(c.canTrain, isTrue);
    final before = c.playersById[id]!;
    final rep = c.startTraining();
    final after = c.playersById[id]!;
    expect(after.condition, before.condition - c.sessionCostPerPlayer);
    final gained = rep.players.single.gains.values.fold(0, (a, v) => a + v);
    expect(after.attributes.values.fold(0, (a, v) => a + v) - before.attributes.values.fold(0, (a, v) => a + v), gained);
    expect(c.trainingPlayers, [id]);
    expect(c.state.trainingSessions, 1);
  });

  testWidgets('Start is disabled until a player and an exercise are chosen', (t) async {
    final c = await openTraining(t);
    expect(ft('0 selected'), findsOneWidget);
    await t.tap(ft('Start training'));
    await t.pumpAndSettle();
    expect(find.byType(TrainingResultDialog), findsNothing);

    await go(t, 'Choose players');
    await t.tap(find.bySemanticsLabel('Select ${c.playersById[c.starters[2]]!.name}'));
    await t.pump();
    await go(t, 'Done');
    expect(ft('1 selected'), findsOneWidget);

    await go(t, 'Choose exercises');
    await t.tap(find.bySemanticsLabel('Add Counter attack'));
    await t.pump();
    expect(ft('CONDITION\n-4%'), findsOneWidget);
    await go(t, 'Done');
    await go(t, 'Start training');
    expect(find.byType(TrainingResultDialog), findsOneWidget);
    expect(ft('Training complete'), findsOneWidget);
    expect(c.playersById[c.starters[2]]!.condition, 96);
  });

  testWidgets('choose players: area filter, starters/bench, select all and clear', (t) async {
    final c = await openTraining(t);
    await go(t, 'Choose players');
    Future<void> seg(String label) async {
      await t.tap(find.descendant(of: find.byType(SegmentedChoice), matching: ft(label)));
      await t.pumpAndSettle();
    }

    await seg('GK');
    final badges = t.widgetList<PositionBadge>(find.byType(PositionBadge));
    expect(badges.every((b) => b.position == Position.gk), isTrue);
    expect(badges.length, 1, reason: 'one goalkeeper in the XI');
    await seg('Bench');
    expect(t.widgetList<PositionBadge>(find.byType(PositionBadge)).every((b) => b.position == Position.gk), isTrue);
    await go(t, 'Select all');
    final benchGks = c.benchRow.where((id) => c.playersById[id]!.primary == Position.gk);
    expect(c.trainingPlayers.toSet(), benchGks.toSet());
    await go(t, 'Clear');
    expect(c.trainingPlayers, isEmpty);
  });

  testWidgets('choose exercises: 7th is ignored, tapping a slot removes it', (t) async {
    final c = await openTraining(t);
    await go(t, 'Choose exercises');
    for (final tab in ['Attack', 'Defence']) {
      await go(t, tab);
      for (final e in c.data.training.inCategory(ExerciseCategory.values[tab == 'Attack' ? 0 : 1])) {
        await t.tap(find.bySemanticsLabel('Add ${e.name}'));
        await t.pump();
      }
    }
    expect(c.trainingExercises.length, 6);
    expect(find.bySemanticsLabel('Empty slot'), findsNothing);
    await t.tap(find.bySemanticsLabel('Remove Pass and move'));
    await t.pump();
    expect(c.trainingExercises.map((e) => e.id), isNot(contains('pass-move')));
    expect(find.bySemanticsLabel('Empty slot'), findsOneWidget);
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/online/account_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());

Future<void> openCoach(WidgetTester t, AccountLink? account) async {
  final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));
  t.view.physicalSize = const Size(844, 390);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(CfmApp(controller: GameController(data, seed: 3, clock: () => 1765152000000), account: account));
  await t.pump();
  await goTab(t, 'Coach');
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('without online features the Coach screen has no account panel', (t) async {
    await openCoach(t, null);
    expect(ft('Link Google'), findsNothing);
  });

  testWidgets('an unlinked account offers link and sign in, and warns about losing the code', (t) async {
    var linked = 0, restored = 0;
    await openCoach(t, AccountLink(isLinked: () => false, link: () async => linked++, restore: () async => restored++));
    expect(ft('Link Google'), findsOneWidget);
    expect(find.textContaining('loses your friend code'), findsOneWidget);
    await t.tap(ft('Link Google'));
    await t.pump();
    await t.tap(ft('Sign in with Google'));
    await t.pump();
    expect((linked, restored), (1, 1));
  });

  testWidgets('a Google account that belongs to another player shows a message and keeps the account', (t) async {
    await openCoach(
        t, AccountLink(isLinked: () => false, link: () async => throw const AuthException('x', code: 'identity_already_exists'), restore: () async {}));
    await t.tap(ft('Link Google'));
    await t.pump();
    expect(find.textContaining('already belongs to another player'), findsOneWidget);
    expect(ft('Link Google'), findsOneWidget); // still unlinked, can try again
  });

  testWidgets('a linked account hides the buttons', (t) async {
    await openCoach(t, AccountLink(isLinked: () => true, link: () async {}, restore: () async {}));
    expect(ft('Google account linked'), findsOneWidget);
    expect(ft('Link Google'), findsNothing);
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/online/friends_api.dart';
import 'package:cfm_app/online/friends_controller.dart';
import 'package:cfm_app/online/online_session.dart';
import 'package:cfm_app/online/profile_snapshot.dart';
import 'package:cfm_app/screens/friends/add_friend_dialog.dart';
import 'package:material_ui/material_ui.dart' show Size, TextField;
import 'package:flutter_test/flutter_test.dart';

import '../online/fake_friends_api.dart';
import '../test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));

/// A published snapshot of another player's club.
Map<String, dynamic> snapshotOf(int seed, String coach) {
  final g = GameController(data, seed: seed, clock: () => 0)..updateCoach(name: coach, country: 'Portugal');
  return buildProfileSnapshot(g);
}

class Rig {
  final FakeFriendsApi api = FakeFriendsApi();
  late final OnlineSession session = OnlineSession(() async => api);
  late final FriendsController friends = FriendsController(session);
  final GameController game = GameController(data, seed: 3, clock: () => 0);
}

Future<void> openApp(WidgetTester t, Rig r, {OnlineSession? session, bool withFriends = true}) async {
  t.view.physicalSize = const Size(844, 390);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(CfmApp(controller: r.game, friends: withFriends ? (session == null ? r.friends : FriendsController(session)) : null));
  await t.pump();
  await t.pump();
}

Future<void> openFriends(WidgetTester t, Rig r) async {
  await openApp(t, r);
  await t.tap(find.bySemanticsLabel(RegExp('^Friends')));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('Home has a friends button with the number of requests; without the feature there is none', (t) async {
    final r = Rig();
    r.api.add('AAAAAAAAAA', 'u1', snapshotOf(11, 'Ana'), relation: Relation.received);
    r.api.add('BBBBBBBBBB', 'u2', snapshotOf(12, 'Bo'), relation: Relation.received);
    await openApp(t, r);
    await t.pumpAndSettle(); // the requests load in the background
    expect(find.bySemanticsLabel('Friends, 2 requests'), findsOneWidget);
    expect(ft('2'), findsOneWidget);

    await openApp(t, Rig(), withFriends: false);
    expect(find.bySemanticsLabel(RegExp('^Friends')), findsNothing);
  });

  testWidgets('the friends screen shows my code, numbers friends by coach name and filters them', (t) async {
    final r = Rig();
    r.api.add('AAAAAAAAAA', 'u1', snapshotOf(11, 'Zed'), relation: Relation.friend);
    r.api.add('BBBBBBBBBB', 'u2', snapshotOf(12, 'Ana'), relation: Relation.friend);
    await openFriends(t, r);

    expect(ft('N7TQ-V6KR-SH'), findsOneWidget);
    final ana = t.getTopLeft(ft('Ana')).dy, zed = t.getTopLeft(ft('Zed')).dy;
    expect(ana, lessThan(zed));
    expect(ft('1.'), findsOneWidget);
    expect(ft('2.'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'zE');
    await t.pump();
    expect(ft('Ana'), findsNothing);
    expect(ft('Zed'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'nobody');
    await t.pump();
    expect(ft('No friend matches.'), findsOneWidget);
  });

  testWidgets('with no friends it explains how to add one', (t) async {
    await openFriends(t, Rig());
    expect(ft('No friends yet. Share your code, or add a friend with theirs.'), findsOneWidget);
  });

  testWidgets('accepting a request moves the player to the friends and clears the badge', (t) async {
    final r = Rig();
    r.api.add('AAAAAAAAAA', 'u1', snapshotOf(11, 'Ana'), relation: Relation.received);
    await openFriends(t, r);
    expect(ft('Friend requests'), findsOneWidget);
    await t.tap(ft('Accept'));
    await t.pumpAndSettle();
    expect(r.api.relationOf('u1'), Relation.friend);
    expect(ft('Friend requests'), findsNothing);
    expect(ft('1.'), findsOneWidget);
  });

  testWidgets('declining a request removes it without making a friend', (t) async {
    final r = Rig();
    r.api.add('AAAAAAAAAA', 'u1', snapshotOf(11, 'Ana'), relation: Relation.received);
    await openFriends(t, r);
    await t.tap(ft('Decline'));
    await t.pumpAndSettle();
    expect(r.api.relationOf('u1'), Relation.none);
    expect(ft('Friend requests'), findsNothing);
    expect(ft('1.'), findsNothing);
  });

  group('add friend', () {
    Future<void> sendCode(WidgetTester t, String code) async {
      await t.tap(ft('Add friend').first);
      await t.pumpAndSettle();
      await t.enterText(find.descendant(of: find.byType(AddFriendDialog), matching: find.byType(TextField)), code);
      await t.tap(ft('Send'));
      await t.pumpAndSettle();
    }

    testWidgets('each refusal is explained in the dialog', (t) async {
      final r = Rig();
      r.api.add('FFFFFFFFFF', 'u1', snapshotOf(11, 'Ana'), relation: Relation.friend);
      r.api.add('SSSSSSSSSS', 'u2', snapshotOf(12, 'Bo'), relation: Relation.sent);
      await openFriends(t, r);
      await t.tap(ft('Add friend').first);
      await t.pumpAndSettle();
      final field = find.descendant(of: find.byType(AddFriendDialog), matching: find.byType(TextField));
      for (final (code, message) in [
        ('', 'Enter a friend code.'),
        ('zzzz-zzzz-zz', 'No player has this code.'),
        ('n7tq v6kr sh', 'This is your own code.'),
        ('FFFFFFFFFF', 'You are already friends.'),
        ('SSSSSSSSSS', 'You already sent a request to this player.'),
      ]) {
        await t.enterText(field, code);
        await t.tap(ft('Send'));
        await t.pumpAndSettle();
        expect(ft(message), findsOneWidget, reason: code);
        expect(find.byType(AddFriendDialog), findsOneWidget, reason: 'the dialog stays open');
      }
    });

    testWidgets('a new player opens the comparison; confirming sends the request', (t) async {
      final r = Rig();
      r.api.add('NNNNNNNNNN', 'u1', snapshotOf(11, 'Ana'));
      await openFriends(t, r);
      await sendCode(t, 'nnnn-nnnn-nn');
      expect(find.byType(AddFriendDialog), findsNothing);
      await t.tap(ft('Add friend').last);
      await t.pumpAndSettle();
      expect(ft('Send a friend request to Ana?'), findsOneWidget);
      await t.tap(ft('Send'));
      await t.pumpAndSettle();
      expect(r.api.relationOf('u1'), Relation.sent);
      expect(ft('Request sent'), findsOneWidget);

      // tapping it offers to cancel
      await t.tap(ft('Request sent'));
      await t.pumpAndSettle();
      await t.tap(ft('Cancel it'));
      await t.pumpAndSettle();
      expect(r.api.relationOf('u1'), Relation.none);
      expect(ft('Add friend').last, findsOneWidget);
    });

    testWidgets('a player who already asked me can be accepted from the popup', (t) async {
      final r = Rig();
      r.api.add('RRRRRRRRRR', 'u1', snapshotOf(11, 'Ana'), relation: Relation.received);
      await openFriends(t, r);
      await sendCode(t, 'RRRRRRRRRR');
      await t.tap(ft('Accept').last);
      await t.pumpAndSettle();
      expect(r.api.relationOf('u1'), Relation.friend);
      expect(ft('Remove friend'), findsOneWidget);
    });

    testWidgets('a server refusal while sending shows a notice and keeps the popup', (t) async {
      final r = Rig();
      r.api.add('NNNNNNNNNN', 'u1', snapshotOf(11, 'Ana'));
      await openFriends(t, r);
      await sendCode(t, 'NNNNNNNNNN');
      r.api.failWith = FriendsError.theirListFull;
      await t.tap(ft('Add friend').last);
      await t.pumpAndSettle();
      await t.tap(ft('Send'));
      await t.pumpAndSettle();
      expect(ft('Their friend list is full.'), findsOneWidget);
      expect(ft('Add friend').last, findsOneWidget);
    });
  });

  group('comparison popup', () {
    testWidgets('overview puts my club left and theirs right under the same labels', (t) async {
      final r = Rig();
      final snap = snapshotOf(11, 'Ana');
      r.api.add('AAAAAAAAAA', 'u1', snap, relation: Relation.friend);
      await openFriends(t, r);
      await t.tap(ft('Ana'));
      await t.pumpAndSettle();

      for (final label in ['Nationality', 'City', 'Current club', 'Stars', 'Strength', 'Form', 'Average age', 'League position', 'Founded', 'Cash', 'Stadium', 'Capacity', 'Fan club', 'Squad value', 'Last season']) {
        expect(ft(label), findsOneWidget, reason: label);
      }
      final mine = r.game.userClub.name, theirs = (snap['club'] as Map)['name'] as String;
      final label = t.getCenter(ft('Current club'));
      expect(t.getCenter(ft(mine)).dx, lessThan(label.dx));
      expect(t.getCenter(ft(theirs).last).dx, greaterThan(label.dx));
      expect(ft('Manager'), findsOneWidget, reason: 'my coach name on my card');
      expect(ft('Capacity'), findsOneWidget);
      expect(ft('-'), findsWidgets, reason: 'untracked values show a dash');
    });

    testWidgets('the squad tab lists their starting XI', (t) async {
      final r = Rig();
      final snap = snapshotOf(11, 'Ana');
      r.api.add('AAAAAAAAAA', 'u1', snap, relation: Relation.friend);
      await openFriends(t, r);
      await t.tap(ft('Ana'));
      await t.pumpAndSettle();
      await t.tap(ft('Squad'));
      await t.pumpAndSettle();
      final xi = snap['xi'] as List;
      expect(ft('Roles'), findsOneWidget);
      for (final p in xi.take(5)) {
        expect(ft((p as Map)['name'] as String), findsOneWidget, reason: p['name'] as String);
      }
      expect(t.takeException(), isNull);
    });

    testWidgets('a friend can be removed after a confirm', (t) async {
      final r = Rig();
      r.api.add('AAAAAAAAAA', 'u1', snapshotOf(11, 'Ana'), relation: Relation.friend);
      await openFriends(t, r);
      await t.tap(ft('Ana'));
      await t.pumpAndSettle();
      await t.tap(ft('Remove friend'));
      await t.pumpAndSettle();
      expect(ft('Remove Ana from your friends?'), findsOneWidget);
      await t.tap(ft('Cancel'));
      await t.pumpAndSettle();
      expect(r.api.relationOf('u1'), Relation.friend);

      await t.tap(ft('Remove friend'));
      await t.pumpAndSettle();
      await t.tap(ft('Remove'));
      await t.pumpAndSettle();
      expect(r.api.relationOf('u1'), Relation.none);
      expect(ft('Invite to friendly'), findsNothing, reason: 'the popup closed');
      expect(ft('No friends yet. Share your code, or add a friend with theirs.'), findsOneWidget);
    });

    testWidgets('a friendly against a friend plays the match screen and leaves the career alone', (t) async {
      final r = Rig();
      r.api.add('AAAAAAAAAA', 'u1', snapshotOf(11, 'Ana'), relation: Relation.friend);
      await openFriends(t, r);
      await t.tap(ft('Ana'));
      await t.pumpAndSettle();
      final before = jsonEncode(r.game.toSave());
      await t.tap(ft('Invite to friendly'));
      await t.pump();
      await t.pump();
      final c = r.game.live!;
      expect(c.friendly, isTrue);
      expect(ft('Live'), findsWidgets);
      c.playOut();
      await t.pump();
      expect(ft('Back to friends'), findsOneWidget);
      await t.tap(ft('Back to friends'));
      await t.pumpAndSettle();
      expect(r.game.live, isNull);
      expect(jsonEncode(r.game.toSave()), before);
      expect(ft('Friends'), findsWidgets);
    });

    testWidgets('a friend without a playable squad cannot be invited, and the reason is shown', (t) async {
      final r = Rig();
      final old = snapshotOf(11, 'Ana')..remove('match');
      r.api.add('AAAAAAAAAA', 'u1', old, relation: Relation.friend);
      await openFriends(t, r);
      await t.tap(ft('Ana'));
      await t.pumpAndSettle();
      expect(ft('This friend has not published a squad you can play yet.'), findsOneWidget);
      await t.tap(ft('Invite to friendly'));
      await t.pump();
      expect(r.game.live, isNull);
    });

    testWidgets('a player who has not published shows their name and dashes; an old snapshot says how old', (t) async {
      final r = Rig();
      r.api.add('AAAAAAAAAA', 'u1', null, relation: Relation.friend);
      r.api.add('BBBBBBBBBB', 'u2', snapshotOf(12, 'Bo'), relation: Relation.friend, updatedAt: DateTime.now().subtract(const Duration(days: 3, hours: 2)));
      await openFriends(t, r);
      await t.tap(ft('New player'));
      await t.pumpAndSettle();
      expect(ft('Current club'), findsOneWidget);
      expect(ft('Updated 3 days ago'), findsNothing);
      await t.tap(find.bySemanticsLabel('Close'));
      await t.pumpAndSettle();
      await t.tap(ft('Bo'));
      await t.pumpAndSettle();
      expect(ft('Updated 3 days ago'), findsOneWidget);
    });
  });

  testWidgets('offline: the screen says so and Retry loads it once the server is back', (t) async {
    final r = Rig();
    r.api.add('AAAAAAAAAA', 'u1', snapshotOf(11, 'Ana'), relation: Relation.friend);
    r.api.failWith = FriendsError.offline;
    await openFriends(t, r);
    expect(ft('Needs an internet connection.'), findsOneWidget);
    r.api.failWith = null;
    await t.tap(ft('Retry'));
    await t.pumpAndSettle();
    expect(ft('Ana'), findsOneWidget);
  });

  testWidgets('a build without server settings says online play is not set up', (t) async {
    final r = Rig();
    await openApp(t, r, session: OnlineSession.disabled());
    await t.tap(find.bySemanticsLabel(RegExp('^Friends')));
    await t.pumpAndSettle();
    expect(ft('Online play is not set up in this build.'), findsOneWidget);
  });
}

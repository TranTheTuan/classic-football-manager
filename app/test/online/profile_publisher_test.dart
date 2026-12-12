import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/online/friends_api.dart';
import 'package:cfm_app/online/online_session.dart';
import 'package:cfm_app/online/profile_publisher.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_friends_api.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));

void main() {
  late GameController game;
  late FakeFriendsApi api;
  late OnlineSession session;
  late ProfilePublisher publisher;
  var now = 0;

  setUp(() async {
    now = 1000000;
    game = GameController(data, seed: 3, clock: () => now);
    api = FakeFriendsApi();
    session = OnlineSession(() async => api);
    await session.start();
    publisher = ProfilePublisher(game, session, clock: () => now);
  });

  test('publishes at most once per interval and only when the snapshot changed', () async {
    await publisher.publish();
    expect(api.uploads, hasLength(1));

    game.setCrest(4);
    now += 59999;
    await publisher.publish();
    expect(api.uploads, hasLength(1), reason: 'still inside the interval');

    now += 1;
    await publisher.publish();
    expect(api.uploads, hasLength(2));
    expect((api.uploads.last['club'] as Map)['crest'], 4);

    now += 120000;
    await publisher.publish();
    expect(api.uploads, hasLength(2), reason: 'nothing changed');
  });

  test('a failed upload is swallowed and retried at the next save, with no wait', () async {
    api.failWith = FriendsError.offline;
    await publisher.publish();
    expect(api.uploads, isEmpty);

    api.failWith = null;
    await publisher.publish();
    expect(api.uploads, hasLength(1));
  });

  test('offline: reconnects before publishing and does nothing while the server is unreachable', () async {
    var reachable = false;
    final s = OnlineSession(() async {
      if (!reachable) throw const FriendsFailure(FriendsError.offline);
      return api;
    });
    await s.start();
    expect(s.status, OnlineStatus.offline);
    final p = ProfilePublisher(game, s, clock: () => now);

    await p.publish();
    expect(api.uploads, isEmpty);

    reachable = true;
    await p.publish();
    expect(s.status, OnlineStatus.ready);
    expect(api.uploads, hasLength(1));
  });

  test('overlapping starts share one connection attempt', () async {
    var connects = 0;
    final s = OnlineSession(() async {
      connects++;
      await Future<void>.delayed(Duration.zero);
      return api;
    });
    await Future.wait([s.start(), s.start(), s.start()]);
    expect(connects, 1);
    expect(s.status, OnlineStatus.ready);
  });

  test('a build without server settings never connects or publishes', () async {
    final s = OnlineSession.disabled();
    await s.start();
    expect(s.status, OnlineStatus.disabled);
    expect(s.api, isNull);
    await ProfilePublisher(game, s, clock: () => now).publish();
    expect(api.uploads, isEmpty);
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/game/live_match_controller.dart';
import 'package:cfm_app/ui/club_kit.dart';
import 'package:cfm_app/online/match_snapshot.dart';
import 'package:cfm_app/online/profile_snapshot.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));

void main() {
  final g = GameController(data, seed: 3, clock: () => 0)
    ..setFormation(Formation.f433)
    ..setTactics(const Tactics(mentality: Mentality.attacking, pressing: Level.high));

  test('the profile snapshot carries the match snapshot and stays under the 64 KB column limit', () {
    final s = buildProfileSnapshot(g);
    expect(s['match'], isA<Map>());
    expect(utf8.encode(jsonEncode(s)).length, lessThan(65536));
    expect(jsonDecode(jsonEncode(s)), s);
  });

  test('a published squad parses back into the same lineup, tactics and players', () {
    final sheet = parseMatchSnapshot(jsonDecode(jsonEncode(buildProfileSnapshot(g))) as Map<String, dynamic>)!;
    expect(sheet.lineup.formation.name, '4-3-3');
    expect(sheet.tactics, g.tactics);
    expect(sheet.players.length, g.squad.length);
    // Ids are prefixed so they cannot collide with the other club's.
    expect(sheet.lineup.starters, [for (final id in g.lineup.starters) 'f-$id']);
    expect(sheet.lineup.bench, [for (final id in g.lineup.bench) 'f-$id']);
    final p = g.squad.first;
    expect(sheet.players['f-${p.id}']!.attributes.toJson(), p.attributes.toJson());
    // And it can be played.
    final live = startFriendly(
        TeamSheet(g.lineup, g.tactics, {for (final p in g.squad) p.id: p}), sheet, Side.home, 1, data.balance)
      ..advanceTo(500);
    expect(live.finished, isTrue);
  });

  test('missing, malformed or newer snapshots parse to null', () {
    Map<String, dynamic> good() => jsonDecode(jsonEncode(buildProfileSnapshot(g))) as Map<String, dynamic>;
    expect(parseMatchSnapshot(null), isNull);
    expect(parseMatchSnapshot({}), isNull);
    expect(parseMatchSnapshot({'match': 'x'}), isNull);
    var s = good();
    (s['match'] as Map)['matchVersion'] = 2;
    expect(parseMatchSnapshot(s), isNull);
    s = good();
    (s['match'] as Map)['formation'] = '9-9-9';
    expect(parseMatchSnapshot(s), isNull);
    s = good();
    ((s['match'] as Map)['xi'] as List)[3] = 'ghost';
    expect(parseMatchSnapshot(s), isNull);
    s = good();
    ((s['match'] as Map)['xi'] as List).removeLast();
    expect(parseMatchSnapshot(s), isNull);
    s = good();
    ((s['match'] as Map)['players'] as List)[0] = {'id': 1};
    expect(parseMatchSnapshot(s), isNull);
    s = good(); // an attribute outside the game's range
    (((s['match'] as Map)['players'] as List)[0]['attributes'] as Map)['pace'] = 250;
    expect(parseMatchSnapshot(s), isNull);
    s = good();
    ((s['match'] as Map)['players'] as List).removeRange(12, 25);
    expect(parseMatchSnapshot(s), isNull);
  });

  test('a friendly leaves the season untouched', () {
    final a = GameController(data, seed: 3, clock: () => 0);
    final friend = parseMatchSnapshot(buildProfileSnapshot(GameController(data, seed: 9, clock: () => 0)))!;
    final before = jsonEncode(a.toSave());
    a.startFriendly(friend, SideInfo('friend', 'Friend FC', Kit.of('friend')), tick: const Duration(days: 1));
    a.live!.playOut();
    expect(a.live!.friendly, isTrue);
    a.finishFriendly();
    expect(jsonEncode(a.toSave()), before);
    expect(a.live, isNull);
  });
}

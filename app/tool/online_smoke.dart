// Checks the real Supabase project end to end with two anonymous accounts, through the same
// SupabaseFriendsApi the app uses. Run from app/ (values come from your shell, never the repo):
//
//   flutter test tool/online_smoke.dart \
//     --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
//     --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable key>
//
// Each run leaves two throwaway anonymous users in the project (deleting users needs the service key).
import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/online/friend_code.dart';
import 'package:cfm_app/online/friends_api.dart';
import 'package:cfm_app/online/online_session.dart';
import 'package:cfm_app/online/profile_snapshot.dart';
import 'package:cfm_app/online/supabase_friends_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());

Future<(SupabaseFriendsApi, SupabaseClient)> player() async {
  final db = SupabaseClient(supabaseUrl, supabasePublishableKey);
  await db.auth.signInAnonymously();
  return (SupabaseFriendsApi(db), db);
}

Matcher fails(FriendsError e) => throwsA(isA<FriendsFailure>().having((f) => f.error, 'error', e));

void main() {
  test('two anonymous players: codes, lookup, request, accept, friends, remove', () async {
    expect(supabaseUrl, isNotEmpty, reason: 'pass --dart-define=SUPABASE_URL');
    expect(supabasePublishableKey, isNotEmpty, reason: 'pass --dart-define=SUPABASE_PUBLISHABLE_KEY');
    final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));
    final gameA = GameController(data, seed: 1, clock: () => 0)..updateCoach(name: 'Smoke A', country: 'Vietnam');
    final gameB = GameController(data, seed: 2, clock: () => 0)..updateCoach(name: 'Smoke B', country: 'Vietnam');

    final (a, _) = await player();
    final (b, dbB) = await player();

    // identity: the trigger gave both a code of the right shape
    final codeA = await a.myCode(), codeB = await b.myCode();
    expect(codeA, matches(RegExp(r'^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{10}$')));
    expect(codeA, isNot(codeB));

    // before they are friends: lookup works by code, shows no snapshot yet, B cannot read A's row directly
    final typed = formatFriendCode(codeB).toLowerCase(); // as a person would type it
    var found = await a.lookup(typed);
    expect(found.relation, Relation.none);
    expect(found.player.snapshot, isNull);

    // publishing a snapshot (jsonb round trip) and reading it back through lookup
    await b.uploadSnapshot(buildProfileSnapshot(gameB));
    await a.uploadSnapshot(buildProfileSnapshot(gameA));
    found = await a.lookup(codeB);
    expect((found.player.snapshot!['coach'] as Map)['name'], 'Smoke B');
    expect((found.player.snapshot!['xi'] as List), hasLength(11));
    expect(found.player.updatedAt, isNotNull);

    // refused lookups and requests
    await expectLater(a.lookup(codeA), fails(FriendsError.ownCode));
    await expectLater(a.lookup('ZZZZZZZZZZ'), fails(FriendsError.unknownCode));
    await expectLater(a.sendRequest(codeA), fails(FriendsError.ownCode));

    // request -> B sees it with A's profile -> accept
    expect(await a.sendRequest(codeB), Relation.sent);
    await expectLater(a.sendRequest(codeB), fails(FriendsError.alreadyPending));
    expect((await a.lookup(codeB)).relation, Relation.sent);
    expect((await b.lookup(codeA)).relation, Relation.received);
    final incoming = await b.incomingRequests();
    expect(incoming, hasLength(1));
    expect((incoming.single.from.snapshot!['coach'] as Map)['name'], 'Smoke A');
    await b.respond(incoming.single.id, accept: true);

    // friends see each other, with the published club
    final friendsOfA = await a.friends();
    expect(friendsOfA, hasLength(1));
    expect((friendsOfA.single.snapshot!['coach'] as Map)['name'], 'Smoke B');
    expect((await b.friends()).single.snapshot!['club'], isNotNull);
    expect(await b.incomingRequests(), isEmpty);
    await expectLater(a.sendRequest(codeB), fails(FriendsError.alreadyFriends));

    // the client cannot change another profile, or its own friend code
    final hacked = await dbB.from('profiles').update({'friend_code': 'AAAAAAAAAA'}).eq('user_id', dbB.auth.currentUser!.id).then((_) => 'ok', onError: (_) => 'denied');
    expect(hacked, 'denied');
    expect(await b.myCode(), codeB);

    // removing is mutual
    await a.removeFriend(friendsOfA.single.userId);
    expect(await a.friends(), isEmpty);
    expect(await b.friends(), isEmpty);
    await expectLater(a.removeFriend(friendsOfA.single.userId), fails(FriendsError.notFound));
  }, timeout: const Timeout(Duration(minutes: 2)));
}

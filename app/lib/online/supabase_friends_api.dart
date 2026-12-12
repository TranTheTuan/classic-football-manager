import 'package:supabase_flutter/supabase_flutter.dart';

import 'friends_api.dart';

/// [FriendsApi] over Supabase: reads through row level security, writes through the RPC functions
/// in `supabase/migrations`.
class SupabaseFriendsApi implements FriendsApi {
  final SupabaseClient _db;
  SupabaseFriendsApi(this._db);

  String get _me => _db.auth.currentUser!.id;

  /// Runs [body]; anything that is not already a [FriendsFailure] (no network, expired session,
  /// server error) becomes [FriendsError.offline].
  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on FriendsFailure {
      rethrow;
    } catch (_) {
      throw const FriendsFailure(FriendsError.offline);
    }
  }

  /// Calls an RPC; `{error: code}` becomes a [FriendsFailure].
  Future<Map<String, dynamic>> _rpc(String fn, Map<String, dynamic> params) async {
    final res = Map<String, dynamic>.from(await _db.rpc(fn, params: params) as Map);
    final err = res['error'];
    if (err is String) throw FriendsFailure(FriendsError.fromServer(err) ?? FriendsError.offline);
    return res;
  }

  PlayerCard _card(Map<String, dynamic> row) => PlayerCard(
        (row['user_id'] ?? row['id']) as String,
        row['snapshot'] == null ? null : Map<String, dynamic>.from(row['snapshot'] as Map),
        row['updated_at'] == null ? null : DateTime.parse(row['updated_at'] as String),
      );

  Future<Map<String, PlayerCard>> _profiles(Iterable<String> ids) async {
    if (ids.isEmpty) return {};
    final rows = await _db.from('profiles').select('user_id, snapshot, updated_at').inFilter('user_id', ids.toList());
    return {for (final r in rows) r['user_id'] as String: _card(r)};
  }

  @override
  Future<String> myCode() => _guard(() async {
        final row = await _db.from('profiles').select('friend_code').eq('user_id', _me).single();
        return row['friend_code'] as String;
      });

  @override
  Future<LookupResult> lookup(String code) => _guard(() async {
        final res = await _rpc('lookup_code', {'code': code});
        return LookupResult(
          _card({'user_id': res['user_id'], 'snapshot': res['snapshot'], 'updated_at': res['updated_at']}),
          Relation.values.byName(res['relation'] as String),
        );
      });

  @override
  Future<Relation> sendRequest(String code) => _guard(() async {
        final res = await _rpc('send_request', {'code': code});
        return Relation.values.byName(res['relation'] as String);
      });

  @override
  Future<void> respond(String requestId, {required bool accept}) =>
      _guard(() => _rpc('respond_request', {'request_id': requestId, 'accept': accept}));

  @override
  Future<void> cancel(String requestId) => _guard(() => _rpc('cancel_request', {'request_id': requestId}));

  @override
  Future<String?> sentRequestId(String userId) => _guard(() async {
        final row = await _db.from('friend_requests').select('id').eq('from_user', _me).eq('to_user', userId).maybeSingle();
        return row?['id'] as String?;
      });

  @override
  Future<void> removeFriend(String userId) => _guard(() => _rpc('remove_friend', {'friend_id': userId}));

  @override
  Future<List<PlayerCard>> friends() => _guard(() async {
        final rows = await _db.from('friendships').select('user_a, user_b');
        final ids = [for (final r in rows) r['user_a'] == _me ? r['user_b'] as String : r['user_a'] as String];
        final cards = await _profiles(ids);
        return [for (final id in ids) cards[id] ?? PlayerCard(id, null, null)];
      });

  @override
  Future<List<FriendRequest>> incomingRequests() => _guard(() async {
        final rows = await _db.from('friend_requests').select('id, from_user').eq('to_user', _me);
        final cards = await _profiles([for (final r in rows) r['from_user'] as String]);
        return [
          for (final r in rows)
            FriendRequest(r['id'] as String, cards[r['from_user']] ?? PlayerCard(r['from_user'] as String, null, null)),
        ];
      });

  @override
  Future<void> uploadSnapshot(Map<String, dynamic> snapshot) =>
      _guard(() => _db.from('profiles').update({'snapshot': snapshot}).eq('user_id', _me));
}

import 'package:cfm_app/online/friend_code.dart';
import 'package:cfm_app/online/friends_api.dart';

/// In-memory [FriendsApi] for tests: a few players by code with their relation to me. Set [failWith]
/// to make every call fail.
class FakeFriendsApi implements FriendsApi {
  final uploads = <Map<String, dynamic>>[];
  final calls = <String>[];
  FriendsError? failWith;
  String code = 'N7TQV6KRSH';
  final _cards = <String, PlayerCard>{}; // by code
  final _relation = <String, Relation>{}; // by user id

  /// Adds a player known by [code], standing in [relation] to me.
  void add(String code, String userId, Map<String, dynamic>? snapshot, {Relation relation = Relation.none, DateTime? updatedAt}) {
    _cards[normaliseFriendCode(code)] = PlayerCard(userId, snapshot, updatedAt ?? DateTime.now());
    _relation[userId] = relation;
  }

  Relation relationOf(String userId) => _relation[userId] ?? Relation.none;

  T _ok<T>(T v) {
    final f = failWith;
    if (f != null) throw FriendsFailure(f);
    return v;
  }

  PlayerCard _byCode(String raw) {
    final c = normaliseFriendCode(raw);
    if (c == normaliseFriendCode(code)) throw const FriendsFailure(FriendsError.ownCode);
    return _cards[c] ?? (throw const FriendsFailure(FriendsError.unknownCode));
  }

  Iterable<PlayerCard> _with(Relation r) => _cards.values.where((c) => _relation[c.userId] == r);

  @override
  Future<String> myCode() async => _ok(code);

  @override
  Future<LookupResult> lookup(String code) async {
    _ok(null);
    final c = _byCode(code);
    return LookupResult(c, relationOf(c.userId));
  }

  @override
  Future<Relation> sendRequest(String code) async {
    _ok(null);
    final c = _byCode(code);
    calls.add('send ${c.userId}');
    switch (relationOf(c.userId)) {
      case Relation.friend:
        throw const FriendsFailure(FriendsError.alreadyFriends);
      case Relation.sent:
        throw const FriendsFailure(FriendsError.alreadyPending);
      case Relation.received:
        return _relation[c.userId] = Relation.friend;
      case Relation.none:
        return _relation[c.userId] = Relation.sent;
    }
  }

  @override
  Future<void> respond(String requestId, {required bool accept}) async {
    _ok(null);
    final id = requestId.substring('req-'.length);
    calls.add('${accept ? 'accept' : 'decline'} $id');
    _relation[id] = accept ? Relation.friend : Relation.none;
  }

  @override
  Future<void> cancel(String requestId) async {
    _ok(null);
    calls.add('cancel $requestId');
    _relation[requestId.substring('sent-'.length)] = Relation.none;
  }

  @override
  Future<String?> sentRequestId(String userId) async => _ok(relationOf(userId) == Relation.sent ? 'sent-$userId' : null);

  @override
  Future<void> removeFriend(String userId) async {
    _ok(null);
    calls.add('remove $userId');
    _relation[userId] = Relation.none;
  }

  @override
  Future<List<PlayerCard>> friends() async => _ok([..._with(Relation.friend)]);

  @override
  Future<List<FriendRequest>> incomingRequests() async =>
      _ok([for (final c in _with(Relation.received)) FriendRequest('req-${c.userId}', c)]);

  @override
  Future<void> uploadSnapshot(Map<String, dynamic> snapshot) async {
    _ok(null);
    uploads.add(snapshot);
  }
}

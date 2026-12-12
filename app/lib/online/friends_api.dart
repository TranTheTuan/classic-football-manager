/// How I stand with another player.
enum Relation { none, friend, sent, received }

/// What the server (or the connection) refused. [offline] means the server could not be reached.
enum FriendsError {
  unknownCode,
  ownCode,
  alreadyFriends,
  alreadyPending,
  theirListFull,
  myListFull,
  tooManyRequests,
  notFound,
  offline;

  /// The code the server sends in `{error: ...}`; null for [offline].
  static FriendsError? fromServer(String code) => switch (code) {
        'unknown_code' => unknownCode,
        'own_code' => ownCode,
        'already_friends' => alreadyFriends,
        'already_pending' => alreadyPending,
        'their_list_full' => theirListFull,
        'my_list_full' => myListFull,
        'too_many_requests' => tooManyRequests,
        'not_found' => notFound,
        _ => null,
      };
}

class FriendsFailure implements Exception {
  final FriendsError error;
  const FriendsFailure(this.error);
  @override
  String toString() => 'FriendsFailure($error)';
}

/// A player's published club: [snapshot] is the JSON of `buildProfileSnapshot` (null until they publish).
class PlayerCard {
  final String userId;
  final Map<String, dynamic>? snapshot;
  final DateTime? updatedAt;
  const PlayerCard(this.userId, this.snapshot, this.updatedAt);
}

class LookupResult {
  final PlayerCard player;
  final Relation relation;
  const LookupResult(this.player, this.relation);
}

class FriendRequest {
  final String id;
  final PlayerCard from;
  const FriendRequest(this.id, this.from);
}

/// Everything the friends screens need from the server. Every method throws [FriendsFailure].
abstract class FriendsApi {
  /// My own friend code, as stored (no dashes).
  Future<String> myCode();

  Future<LookupResult> lookup(String code);

  /// Sends a request; answers [Relation.friend] when they had already asked me, else [Relation.sent].
  Future<Relation> sendRequest(String code);

  Future<void> respond(String requestId, {required bool accept});
  Future<void> cancel(String requestId);

  /// The id of my pending request to [userId], or null when there is none.
  Future<String?> sentRequestId(String userId);
  Future<void> removeFriend(String userId);

  Future<List<PlayerCard>> friends();
  Future<List<FriendRequest>> incomingRequests();

  /// Replaces my published snapshot.
  Future<void> uploadSnapshot(Map<String, dynamic> snapshot);
}

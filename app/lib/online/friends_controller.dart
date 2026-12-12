import 'package:flutter/foundation.dart';

import 'friends_api.dart';
import 'online_session.dart';

enum FriendsView { loading, ready, offline, disabled }

/// What the friends screens show and do. Actions throw [FriendsFailure] for the screen to explain,
/// and reload the lists when they succeed.
class FriendsController extends ChangeNotifier {
  final OnlineSession session;
  FriendsView view = FriendsView.loading;
  String? myCode;
  List<PlayerCard> friends = const [];
  List<FriendRequest> requests = const [];

  FriendsController(this.session);

  /// Pending incoming requests: the badge on the Home button.
  int get pending => requests.length;

  FriendsApi get _api => session.api ?? (throw const FriendsFailure(FriendsError.offline));

  /// Loads code, friends and requests; reconnects first when the session is offline. Never throws.
  Future<void> refresh() async {
    if (session.status == OnlineStatus.disabled) {
      view = FriendsView.disabled;
      notifyListeners();
      return;
    }
    if (friends.isEmpty && requests.isEmpty) {
      view = FriendsView.loading;
      notifyListeners();
    }
    try {
      if (session.status != OnlineStatus.ready) await session.start();
      final api = _api;
      final results = await (api.myCode(), api.friends(), api.incomingRequests()).wait;
      myCode = results.$1;
      friends = [...results.$2]..sort((a, b) => _name(a).compareTo(_name(b)));
      requests = results.$3;
      view = FriendsView.ready;
    } on FriendsFailure {
      view = FriendsView.offline;
    } catch (_) {
      view = FriendsView.offline;
    }
    notifyListeners();
  }

  static String _name(PlayerCard c) => ((c.snapshot?['coach'] as Map?)?['name'] as String? ?? '').toLowerCase();

  Future<LookupResult> lookup(String code) => _api.lookup(code);

  /// Sends a request; answers [Relation.friend] when they had asked me first.
  Future<Relation> send(String code) async {
    final r = await _api.sendRequest(code);
    await refresh();
    return r;
  }

  Future<void> respond(String requestId, {required bool accept}) async {
    await _api.respond(requestId, accept: accept);
    await refresh();
  }

  /// Accepts the request [userId] sent me.
  Future<void> acceptFrom(String userId) async {
    await refresh();
    final req = requests.where((r) => r.from.userId == userId).firstOrNull;
    if (req == null) throw const FriendsFailure(FriendsError.notFound);
    await respond(req.id, accept: true);
  }

  Future<void> cancelTo(String userId) async {
    final id = await _api.sentRequestId(userId);
    if (id == null) throw const FriendsFailure(FriendsError.notFound);
    await _api.cancel(id);
    await refresh();
  }

  Future<void> remove(String userId) async {
    await _api.removeFriend(userId);
    await refresh();
  }
}

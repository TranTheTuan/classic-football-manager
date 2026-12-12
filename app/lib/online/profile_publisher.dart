import 'dart:convert';

import '../game/game_controller.dart';
import 'online_session.dart';
import 'profile_snapshot.dart';

/// Publishes the club snapshot after saves: at most once per [interval], only when it changed,
/// and never an error into the game (a failed upload is simply retried at the next save).
class ProfilePublisher {
  final GameController game;
  final OnlineSession session;
  final int Function() clock;
  final Duration interval;
  int? _lastAt;
  String? _lastJson;
  bool _busy = false;

  ProfilePublisher(this.game, this.session, {required this.clock, this.interval = const Duration(seconds: 60)});

  /// Call after a save (and once on launch). Reconnects first when the session is offline.
  Future<void> publish() async {
    if (_busy) return;
    final at = _lastAt;
    if (at != null && clock() - at < interval.inMilliseconds) return;
    _busy = true;
    try {
      if (session.status == OnlineStatus.offline) await session.start();
      final api = session.api;
      if (api == null) return;
      final snapshot = buildProfileSnapshot(game);
      final json = jsonEncode(snapshot);
      if (json == _lastJson) return;
      await api.uploadSnapshot(snapshot);
      _lastJson = json;
      _lastAt = clock();
    } catch (_) {
      // retried at the next save
    } finally {
      _busy = false;
    }
  }
}

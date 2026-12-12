import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'friends_api.dart';
import 'supabase_friends_api.dart';

/// Only these two values ship in the app (`--dart-define`); row level security protects the data.
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

enum OnlineStatus {
  /// No server configured in this build: the career game is all there is.
  disabled,
  connecting,
  ready,

  /// The server could not be reached; [OnlineSession.start] tries again.
  offline,
}

/// The player's account on the server. It never throws into the game: when it cannot connect it
/// says [OnlineStatus.offline].
class OnlineSession extends ChangeNotifier {
  final Future<FriendsApi> Function()? _connect;
  OnlineStatus status;
  FriendsApi? _api;

  OnlineSession(Future<FriendsApi> Function() connect)
      : _connect = connect,
        status = OnlineStatus.connecting;

  /// A session for a build without server settings (and for tests of the offline game).
  OnlineSession.disabled()
      : _connect = null,
        status = OnlineStatus.disabled;

  /// The server API while [status] is [OnlineStatus.ready].
  FriendsApi? get api => status == OnlineStatus.ready ? _api : null;

  Future<void>? _starting;

  /// Signs in (or reconnects) and moves to ready, or offline when that fails. Calls that overlap
  /// share one attempt, so two screens asking at once never create two accounts.
  Future<void> start() => _starting ??= _start().whenComplete(() => _starting = null);

  Future<void> _start() async {
    final connect = _connect;
    if (connect == null || status == OnlineStatus.ready) return;
    status = OnlineStatus.connecting;
    notifyListeners();
    try {
      _api = await connect();
      status = OnlineStatus.ready;
    } catch (_) {
      status = OnlineStatus.offline;
    }
    notifyListeners();
  }
}

/// The session for this build: disabled without `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`.
OnlineSession openOnlineSession() => supabaseUrl.isEmpty || supabasePublishableKey.isEmpty
    ? OnlineSession.disabled()
    : OnlineSession(() async {
        await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
        final auth = Supabase.instance.client.auth;
        // the session is stored on the device, so a returning player keeps their account and code
        if (auth.currentSession == null) await auth.signInAnonymously();
        return SupabaseFriendsApi(Supabase.instance.client);
      });

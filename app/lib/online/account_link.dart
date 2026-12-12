import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'online_session.dart';

/// Whether the account is tied to a Google account, and the two ways to use one: link this
/// anonymous account to Google, or sign in with Google on a new device to get an old account back.
/// On the web both leave the page for Google and come back, so the result arrives as a new page
/// load: [linked] is read from the stored session and [message] from the error the redirect carries.
class AccountLink extends ChangeNotifier {
  final bool Function() isLinked;
  final Future<void> Function() link;
  final Future<void> Function() restore;
  String? message;
  bool working = false;

  AccountLink({required this.isLinked, required this.link, required this.restore});

  bool get linked => isLinked();

  Future<void> linkGoogle() => _run(link);
  Future<void> signInWithGoogle() => _run(restore);

  void refresh() => notifyListeners();

  /// Shows [error] from the redirect back from Google.
  void report(Object error) {
    message = accountErrorText(error);
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() action) async {
    working = true;
    message = null;
    notifyListeners();
    try {
      await action();
    } catch (e) {
      message = accountErrorText(e);
    }
    working = false;
    notifyListeners();
  }
}

/// Plain words for an auth error; an identity that belongs to another player changes nothing.
String accountErrorText(Object error) {
  if (error is AuthException && error.code == 'identity_already_exists') {
    return 'That Google account already belongs to another player. Nothing changed.';
  }
  return 'Could not reach Google, try again.';
}

const androidRedirect = 'io.cfm.app://login-callback';

/// Where Google sends the player back: the app's own address on the web (for development), the
/// deep link on Android, nowhere on other platforms (null, and then there is no account link).
/// The address must be in the project's Redirect URLs, or Supabase falls back to its Site URL.
String? authRedirect({required bool web, required String origin, required TargetPlatform platform}) =>
    web ? origin : (platform == TargetPlatform.android ? androidRedirect : null);

/// The Supabase-backed link for [online]; it follows the session, since Supabase starts after launch.
AccountLink? openAccountLink(OnlineSession online) {
  final redirect = authRedirect(web: kIsWeb, origin: kIsWeb ? Uri.base.origin : '', platform: defaultTargetPlatform);
  if (redirect == null || online.status == OnlineStatus.disabled) return null;
  GoTrueClient? auth() => online.status == OnlineStatus.ready ? Supabase.instance.client.auth : null;
  final account = AccountLink(
    isLinked: () => !(auth()?.currentUser?.isAnonymous ?? true),
    link: () async => auth()?.linkIdentity(OAuthProvider.google, redirectTo: redirect),
    restore: () async => auth()?.signInWithOAuth(OAuthProvider.google, redirectTo: redirect),
  );
  var subscribed = false;
  online.addListener(() {
    final a = auth();
    if (a == null) return;
    account.refresh();
    if (subscribed) return;
    subscribed = true;
    // ponytail: assumes the redirect's error reaches this stream; confirm on the real project
    a.onAuthStateChange.listen((_) => account.refresh(), onError: account.report);
  });
  return account;
}

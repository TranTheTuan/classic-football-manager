import '../../app.dart' show showNotice;
import '../../online/friends_api.dart';

String friendsErrorText(FriendsError e) => switch (e) {
      FriendsError.unknownCode => 'No player has this code.',
      FriendsError.ownCode => 'This is your own code.',
      FriendsError.alreadyFriends => 'You are already friends.',
      FriendsError.alreadyPending => 'You already sent a request.',
      FriendsError.theirListFull => 'Their friend list is full.',
      FriendsError.myListFull => 'Your friend list is full.',
      FriendsError.tooManyRequests => 'Too many pending requests. Wait for answers first.',
      FriendsError.notFound => 'That request no longer exists.',
      FriendsError.offline => 'Could not reach the server, try again.',
    };

void showFriendsError(FriendsError e) => showNotice(friendsErrorText(e));

/// Runs [body]; a refusal becomes a notice and the answer is false.
Future<bool> runFriends(Future<void> Function() body) async {
  try {
    await body();
    return true;
  } on FriendsFailure catch (e) {
    showFriendsError(e.error);
    return false;
  }
}

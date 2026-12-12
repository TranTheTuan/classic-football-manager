import 'dart:async';
import 'dart:convert';

import 'game_controller.dart';
import 'game_data.dart';
import 'save_store.dart';

const unreadableSaveNotice = 'Your saved game could not be read. A new game was started.';
const saveFailedNotice = 'Could not save the game.';

/// Opens the saved game, or starts a new one. An unreadable save is moved aside, never
/// overwritten; the notice to show (if any) comes back with the controller.
Future<(GameController, String?)> openGame(GameData data, SaveStore store,
    {required int Function() clock}) async {
  String? json;
  try {
    json = await store.read();
  } catch (_) {
    json = null;
  }
  if (json != null) {
    try {
      return (GameController.fromSave(data, jsonDecode(json) as Map<String, dynamic>, clock: clock), null);
    } catch (_) {
      await store.quarantine();
      return (GameController(data, seed: clock() % 1000000, clock: clock), unreadableSaveNotice);
    }
  }
  return (GameController(data, seed: clock() % 1000000, clock: clock), null);
}

/// Writes the game after changes: at most once per [delay], only when the save would change.
/// A failed write shows [saveFailedNotice] once; the next change tries again.
class AutoSave {
  final GameController game;
  final SaveStore store;
  final void Function(String notice) notify;
  /// Called after each successful write (the online profile is published from here).
  final void Function()? onSaved;
  final Duration delay;
  Timer? _timer;
  String? _last;
  bool _failShown = false;

  AutoSave(this.game, this.store, this.notify, {this.delay = const Duration(milliseconds: 500), this.onSaved}) {
    game.addListener(_changed);
  }

  void _changed() => _timer ??= Timer(delay, flush);

  /// Writes now if anything changed since the last write.
  Future<void> flush() async {
    _timer?.cancel();
    _timer = null;
    final json = jsonEncode(game.toSave());
    if (json == _last) return;
    try {
      await store.write(json);
      _last = json;
      _failShown = false;
      onSaved?.call();
    } catch (_) {
      if (!_failShown) notify(saveFailedNotice);
      _failShown = true;
    }
  }

  void dispose() {
    _timer?.cancel();
    game.removeListener(_changed);
  }
}

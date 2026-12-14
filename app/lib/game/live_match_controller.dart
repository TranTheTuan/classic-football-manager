import 'dart:async';

import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/foundation.dart';

import '../screens/match/match_playback.dart' show isNotable;
import '../ui/club_kit.dart' show Kit;
import 'match_draft.dart';

/// One line of the live feed: an engine event or a note the app adds after a confirmed change.
class FeedItem {
  final int minute;
  final Side? side;
  final MatchEvent? event;
  final String? note;
  const FeedItem(this.minute, this.side, {this.event, this.note});
}

/// How one side of the match is shown: its club, name and shirt.
class SideInfo {
  final String clubId, name;
  final Kit kit;
  const SideInfo(this.clubId, this.name, this.kit);
}

/// Virtual match clock plus the user's unconfirmed edits. One tick plays one virtual minute.
class LiveMatchController extends ChangeNotifier {
  final LiveMatch live;
  final Map<Side, SideInfo> info;
  final bool friendly;
  final Duration baseTick;
  late final MatchDraft draft = MatchDraft(live.session, live.userSide)..addListener(notifyListeners);
  final List<FeedItem> _notes = [];
  Timer? _timer;

  /// The clock starts at once and plays one virtual minute per [baseTick] until full time: no pause,
  /// no speed change, no skip.
  LiveMatchController(this.live, {required this.info, this.friendly = false, this.baseTick = const Duration(milliseconds: 2500), bool autoStart = true}) {
    if (autoStart) _timer = Timer.periodic(baseTick, (_) => step());
  }

  Side get userSide => live.userSide;
  int get minute => live.minute;
  int get endMinute => live.session.endMinute;
  bool get finished => live.finished;
  int get homeGoals => live.session.homeGoals;
  int get awayGoals => live.session.awayGoals;

  /// Plays one virtual minute (the timer calls this); does nothing after full time.
  void step() {
    if (finished) return;
    live.advanceTo(minute + 1);
    if (finished) {
      draft.cancel();
      _stop();
    }
    notifyListeners();
  }

  /// Tests only: plays the rest of the match at once.
  @visibleForTesting
  void playOut() {
    live.advanceTo(endMinute);
    draft.cancel();
    _stop();
    notifyListeners();
  }

  /// Confirms the draft; returns why it could not be applied, or null.
  ChangeIssue? confirm() {
    if (!draft.dirty) return null;
    final tacticsChanged = draft.tactics != live.session.view(userSide).tactics;
    final swapped = (draft.ops ?? const []).any((o) => o is Swap);
    final issue = draft.confirm();
    if (issue == null) {
      if (tacticsChanged) _notes.add(FeedItem(minute, userSide, note: 'Tactics changed'));
      if (swapped) _notes.add(FeedItem(minute, userSide, note: 'Positions changed'));
      notifyListeners();
    }
    return issue;
  }

  /// Notable lines of one side, newest first.
  List<FeedItem> feedFor(Side s) {
    final items = [
      for (final e in live.session.events)
        if (e.side == s && isNotable(e)) FeedItem(e.minute, s, event: e),
      for (final n in _notes)
        if (n.side == s) n,
    ];
    // Stable sort: notes follow the events of their minute.
    final indexed = items.asMap().entries.toList()
      ..sort((a, b) => a.value.minute != b.value.minute ? b.value.minute - a.value.minute : b.key - a.key);
    return [for (final e in indexed) e.value];
  }

  /// The latest notable line of the match (either side, or half time / full time).
  FeedItem? get commentary {
    for (final e in live.session.events.reversed) {
      if (isNotable(e)) return FeedItem(e.minute, e.side, event: e);
    }
    return null;
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  bool _disposed = false;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _stop();
    draft.dispose();
    super.dispose();
  }
}

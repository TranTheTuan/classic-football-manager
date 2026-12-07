import 'dart:async';

import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/foundation.dart';

/// Events that happened up to and including [minute].
List<MatchEvent> eventsUpTo(List<MatchEvent> events, int minute) =>
    [for (final e in events) if (e.minute <= minute) e];

/// Events worth a line in the feed (shots, saves and fouls would flood it).
bool isNotable(MatchEvent e) => switch (e.type) {
      EventType.goal ||
      EventType.yellow ||
      EventType.red ||
      EventType.injury ||
      EventType.substitution ||
      EventType.halftime ||
      EventType.fulltime =>
        true,
      EventType.chance => e.textKey == 'chance.big',
      _ => false,
    };

/// Virtual match clock that reveals the events over about [duration].
class MatchPlayback extends ChangeNotifier {
  final List<MatchEvent> events;
  final int endMinute;
  final Duration tick;
  int minute = 0;
  Timer? _timer;

  MatchPlayback(this.events, {this.tick = const Duration(milliseconds: 215)})
      : endMinute = events.isEmpty ? 0 : events.last.minute {
    _timer = Timer.periodic(tick, (_) => _advance());
  }

  bool get finished => minute >= endMinute;
  List<MatchEvent> get visible => eventsUpTo(events, minute);

  /// Feed lines, newest first.
  List<MatchEvent> get feed => visible.where(isNotable).toList().reversed.toList();

  /// Score from the goals shown so far.
  (int, int) get score {
    var h = 0, a = 0;
    for (final e in visible) {
      if (e.type != EventType.goal) continue;
      e.side == Side.home ? h++ : a++;
    }
    return (h, a);
  }

  void _advance() {
    if (finished) return _stop();
    minute++;
    if (finished) _stop();
    notifyListeners();
  }

  void skipToEnd() {
    minute = endMinute;
    _stop();
    notifyListeners();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }
}

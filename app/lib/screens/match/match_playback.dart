import 'package:cfm_core/cfm_core.dart';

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

import 'match_input.dart';

enum EventType {
  kickoff, chance, shot, save, goal, foul, yellow, red, injury, substitution, halftime, fulltime,
}

/// Stable event interface; narrative text is rendered UI-side from [textKey].
class MatchEvent {
  final int minute;
  final EventType type;
  final List<String> playerIds;
  final Side? side;
  final Map<String, int> data;
  final String textKey;
  const MatchEvent(this.minute, this.type, this.playerIds, this.side, this.data, this.textKey);

  @override
  String toString() => '$minute $type ${side?.name} $playerIds $data';
}

import 'match_input.dart';
import 'match_result.dart';
import 'match_session.dart';

/// Pure, deterministic: same input and seed give the same result.
MatchResult simulate(MatchInput input, int seed) {
  final s = MatchSession(input, seed);
  s.advanceTo(s.endMinute);
  return s.result();
}

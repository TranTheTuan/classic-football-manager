import '../ai/ai_tactics.dart';
import '../model/balance.dart';
import 'match_change.dart';
import 'match_event.dart';
import 'match_input.dart';
import 'match_session.dart';

/// Minutes at which the AI side reconsiders its tactics.
const aiReactionMinutes = [60, 75];

/// A [MatchSession] with a human side; the other side is the AI and reacts to the score.
class LiveMatch {
  final MatchSession session;
  final Side userSide;
  LiveMatch(this.session, this.userSide);

  Side get aiSide => userSide == Side.home ? Side.away : Side.home;
  int get minute => session.minute;
  bool get finished => session.finished;

  /// Plays up to [target]; the AI changes tactics when the clock passes a reaction minute, so the
  /// result does not depend on how the minutes are chunked.
  List<MatchEvent> advanceTo(int target) {
    final out = <MatchEvent>[];
    for (final r in aiReactionMinutes) {
      if (session.minute < r && r <= target && r <= session.endMinute) {
        out.addAll(session.advanceTo(r));
        _react();
      }
    }
    out.addAll(session.advanceTo(target));
    return out;
  }

  void _react() {
    final own = aiSide == Side.home ? session.homeGoals : session.awayGoals;
    final opp = aiSide == Side.home ? session.awayGoals : session.homeGoals;
    final now = session.view(aiSide).tactics;
    final next = aiReact(now, own, opp);
    if (next != now) session.apply(aiSide, MatchChange(tactics: next));
  }
}

/// A friendly: no season, both squads fielded fresh, the other side played by the AI.
LiveMatch startFriendly(TeamSheet user, TeamSheet friend, Side userSide, int seed, Balance b) {
  TeamSheet fresh(TeamSheet s) =>
      TeamSheet(s.lineup, s.tactics, {for (final e in s.players.entries) e.key: e.value.copyWith(condition: 100)});
  final home = userSide == Side.home ? fresh(user) : fresh(friend);
  final away = userSide == Side.home ? fresh(friend) : fresh(user);
  return LiveMatch(MatchSession(MatchInput(home, away, b), seed), userSide);
}

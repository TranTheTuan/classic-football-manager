import '../model/tactics.dart';
import 'side_view.dart';

/// One lineup operation of a live change, applied in order.
sealed class LineupOp {
  const LineupOp();
}

/// A bench player replaces a player on the pitch, in the same slot.
class Sub extends LineupOp {
  final String out, inn;
  const Sub(this.out, this.inn);
}

/// Two pitch players trade slots (and so positions).
class Swap extends LineupOp {
  final String a, b;
  const Swap(this.a, this.b);
}

enum ChangeIssue { finished, unknownOut, unknownIn, subLimit, sentOff, sameSlot, goalkeeperSwap }

/// New tactics and/or ordered lineup operations for one side.
class MatchChange {
  final Tactics? tactics;
  final List<LineupOp> ops;
  const MatchChange({this.tactics, this.ops = const []});
}

/// Outcome of [MatchSession.check]: the side as it would look, or why it cannot be done.
class ChangeCheck {
  final SideView? preview;
  final ChangeIssue? issue;
  const ChangeCheck.ok(SideView this.preview) : issue = null;
  const ChangeCheck.fail(ChangeIssue this.issue) : preview = null;
  bool get ok => issue == null;
}

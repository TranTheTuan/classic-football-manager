import '../model/balance.dart';
import '../model/player.dart';
import '../model/position.dart';
import '../model/tactics.dart';
import 'match_config.dart';

/// A player currently on the pitch, in a slot of [slotPos].
class PitchPlayer {
  final Player player;
  Position slotPos;
  int baseOverall; // at slotPos
  int condMilli; // condition x1000
  int yellows = 0;
  /// Index of the kickoff formation slot this player fills (kept when subs and swaps happen).
  int slot;

  PitchPlayer(this.player, this.slotPos, Balance b, {this.slot = 0})
      : baseOverall = player.attributes.overall(slotPos, b),
        condMilli = player.condition * 1000;

  void moveTo(Position pos, Balance b) {
    slotPos = pos;
    baseOverall = player.attributes.overall(pos, b);
  }

  /// Condition factor in per-mille: 600 (exhausted) .. 1000 (fresh).
  int get condFactor => 600 + condMilli ~/ 250;
  int get moraleFactor => 950 + player.morale ~/ 2;

  /// Effective overall in deci-points (600 = 60.0).
  int get effective => baseOverall * 10 * condFactor ~/ 1000 * moraleFactor ~/ 1000;
}

/// Unit strengths in deci-points.
class TeamRatings {
  final int attack, midfield, defence, keeper;
  const TeamRatings(this.attack, this.midfield, this.defence, this.keeper);
}

const _fallback = 300;

int _unit(List<PitchPlayer> xi, Map<Position, int> w) {
  var sum = 0, den = 0;
  for (final p in xi) {
    final k = w[p.slotPos];
    if (k == null) continue;
    sum += p.effective * k;
    den += k;
  }
  return den == 0 ? _fallback : sum ~/ den;
}

const _att = {Position.fwd: 100, Position.mid: 40};
const _mid = {Position.mid: 100, Position.fwd: 20, Position.def: 20};
const _def = {Position.def: 100, Position.mid: 30};
const _gk = {Position.gk: 1};

TeamRatings computeRatings(List<PitchPlayer> xi, Tactics t, MatchConfig c) {
  int m(int v, List<int> table, int idx) => v * table[idx] ~/ 1000;
  final attack = m(m(_unit(xi, _att), c.mentalityAtt, t.mentality.index), c.widthAtt, t.width.index);
  final midfield = m(m(_unit(xi, _mid), c.pressMid, t.pressing.index), c.lineMid, t.line.index);
  var defence = m(_unit(xi, _def), c.mentalityDef, t.mentality.index);
  defence = m(m(defence, c.lineDef, t.line.index), c.widthDef, t.width.index);
  return TeamRatings(attack, midfield, defence, _unit(xi, _gk));
}

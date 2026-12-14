import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  final b = loadBalance();
  final squad = generateWorld(7, b, loadNames()).clubs[2].players;
  MatchInput input(int s) => MatchInput(sheet(squad, b), sheet(variant(squad, 'x-', s % 5), b), b);
  String sig(MatchResult r) => '${r.homeGoals}-${r.awayGoals}|${r.events.join(';')}';

  test('the AI reacts only after minutes 60 and 75, whatever the chunking', () {
    for (final s in [1, 2, 3, 4]) {
      final whole = LiveMatch(MatchSession(input(s), s), Side.home)..advanceTo(500);
      for (final step in [1, 9, 61]) {
        final l = LiveMatch(MatchSession(input(s), s), Side.home);
        for (var t = step; !l.finished; t += step) {
          l.advanceTo(t);
        }
        expect(sig(l.session.result()), sig(whole.session.result()), reason: 'seed $s step $step');
      }
    }
  });

  test('a side that trails at 60 gets more attacking, and the user side is never touched', () {
    var checked = false;
    for (var s = 1; s <= 60 && !checked; s++) {
      final probe = MatchSession(input(s), s)..advanceTo(60);
      if (probe.homeGoals == probe.awayGoals) continue;
      final trailing = probe.homeGoals < probe.awayGoals ? Side.home : Side.away;
      final user = trailing == Side.home ? Side.away : Side.home;
      final l = LiveMatch(MatchSession(input(s), s), user)..advanceTo(61);
      final before = l.session.view(trailing).tactics.mentality;
      expect(before, Mentality.attacking);
      expect(l.session.view(user).tactics.mentality, Mentality.balanced);
      checked = true;
    }
    expect(checked, isTrue);
  });

  test('before minute 60 the AI tactics are untouched', () {
    final l = LiveMatch(MatchSession(input(1), 1), Side.home)..advanceTo(59);
    expect(l.session.view(Side.away).tactics, const Tactics());
  });

  test('startFriendly: same seed same result, players fielded fresh, inputs untouched', () {
    final tired = [for (final p in squad) p.copyWith(condition: 40)];
    final user = sheet(tired, b), friend = sheet(variant(squad, 'f-'), b);
    final a = startFriendly(user, friend, Side.home, 3, b)..advanceTo(500);
    final c = startFriendly(user, friend, Side.home, 3, b)..advanceTo(500);
    expect(sig(a.session.result()), sig(c.session.result()));
    expect(a.session.view(Side.home).pitch.every((p) => p.condition <= 100 && p.condition > 40), isTrue);
    expect(tired.every((p) => p.condition == 40), isTrue);
  });
}

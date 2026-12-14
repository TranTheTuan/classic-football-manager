import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import '../match/helpers.dart';

void main() {
  final b = loadBalance();
  final state = SeasonState.start(generateWorld(1, b, loadNames()).clubs, 1);
  final userId = state.fixtures[0].first.homeId;
  final club = state.clubs.firstWhere((c) => c.id == userId);
  final lineup = autoLineup(club.players, Formation.f433, 0, b);
  const tac = Tactics(mentality: Mentality.attacking);
  final choice = TeamChoice(lineup: lineup, tactics: tac);

  String sig(SeasonState s, List<PlayedMatch> ms) => '${s.toJson()}|${[for (final m in ms) '${m.fixture.homeId}${m.result.events.join()}'].join()}';

  test('finishRound after an unchanged live match equals playRound', () {
    for (final seed in [3, 8]) {
      final (s1, p1) = playRound(state, seed, b, choices: {userId: choice});
      final rip = startRound(state, seed, b, userClubId: userId, choice: choice);
      expect(rip.userSide, Side.home);
      // The AI side reacts in a live match, so compare against a run without AI reaction.
      rip.live.session.advanceTo(rip.live.session.endMinute);
      final (s2, p2) = finishRound(rip);
      expect(p2.length, p1.length);
      for (var i = 0; i < p1.length; i++) {
        if (p1[i].fixture.homeId != userId) expect(p2[i].result.events.join(), p1[i].result.events.join());
      }
      expect(p2.map((m) => m.fixture.homeId), p1.map((m) => m.fixture.homeId));
      expect(s2.round, s1.round);
      expect(sig(s2, p2), sig(s1, p1), reason: 'seed $seed');
    }
  });

  test('the user match is untouched by changes in the other fixtures and keeps kickoff lineups', () {
    final rip = startRound(state, 3, b, userClubId: userId, choice: choice);
    final inn = rip.live.session.view(Side.home).bench.first.id, out = rip.live.session.view(Side.home).pitch[6].player.id;
    rip.live.advanceTo(30);
    rip.live.session.apply(Side.home, MatchChange(ops: [Sub(out, inn)]));
    rip.live.advanceTo(500);
    final (_, played) = finishRound(rip);
    final mine = played.firstWhere((m) => m.fixture.homeId == userId);
    expect(mine.homeLineup.starters, lineup.starters);
    expect(mine.homeTactics, tac);
    expect(mine.result.events.where((e) => e.type == EventType.substitution && e.minute == 30), hasLength(1));
  });

  test('startRound leaves the state alone and finishRound before full time throws', () {
    final before = state.toJson().toString();
    final rip = startRound(state, 3, b, userClubId: userId, choice: choice)..live.advanceTo(40);
    expect(state.toJson().toString(), before);
    expect(() => finishRound(rip), throwsStateError);
  });

  test('a club without a fixture is an error', () {
    expect(() => startRound(state, 3, b, userClubId: 'nope', choice: const TeamChoice()), throwsArgumentError);
  });
}

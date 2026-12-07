import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import '../match/helpers.dart';

void main() {
  final b = loadBalance();
  final state = SeasonState.start(generateWorld(1, b, loadNames()).clubs, 1);
  final fx = state.fixtures[0].first;
  final home = state.clubs.firstWhere((c) => c.id == fx.homeId);
  String sig(List<PlayedMatch> ms) =>
      ms.map((m) => '${m.result.homeGoals}-${m.result.awayGoals}').join(',');

  // Home XI that differs from the auto one: swap formation.
  final custom = autoLineup(home.players, Formation.f433, 0, b);
  const tac = Tactics(mentality: Mentality.ultraAttacking);

  test('chosen lineup and tactics are used, others stay automatic', () {
    final (_, played) = playRound(state, 5, b, choices: {fx.homeId: TeamChoice(lineup: custom, tactics: tac)});
    final pm = played.first;
    expect(pm.homeLineup.formation.name, '4-3-3');
    expect(pm.homeTactics, tac);
    expect(pm.awayLineup.formation.name, '4-4-2');
    expect(played[1].homeLineup.formation.name, '4-4-2');
  });

  test('empty choices equal no choices', () {
    expect(sig(playRound(state, 5, b, choices: {}).$2), sig(playRound(state, 5, b).$2));
  });

  test('invalid lineup and unknown club throw ArgumentError', () {
    final hurt = custom.starters.first;
    final injured = SeasonState(state.season, [
      for (final c in state.clubs)
        c.id != fx.homeId
            ? c
            : Club(id: c.id, name: c.name, players: [
                for (final p in c.players) p.id == hurt ? p.copyWith(injuredUntilRound: 9) : p
              ])
    ], state.fixtures, 0, const [], const {});
    expect(() => playRound(injured, 5, b, choices: {fx.homeId: TeamChoice(lineup: custom)}), throwsArgumentError);
    expect(() => playRound(state, 5, b, choices: {'nope': const TeamChoice()}), throwsArgumentError);
  });

  test('half-time substitution is applied; invalid one throws', () {
    final out = custom.starters[5], inn = custom.bench.last;
    final (_, played) = playRound(state, 5, b, choices: {
      fx.homeId: TeamChoice(lineup: custom, halftime: HalftimeChange(subs: [(out, inn)]))
    });
    expect(
        played.first.result.events.any((e) =>
            e.type == EventType.substitution && e.minute == 45 && e.playerIds.first == out && e.side == Side.home),
        isTrue);
    expect(
        () => playRound(state, 5, b, choices: {
              fx.homeId: TeamChoice(lineup: custom, halftime: const HalftimeChange(subs: [('x', 'y')]))
            }),
        throwsArgumentError);
  });
}

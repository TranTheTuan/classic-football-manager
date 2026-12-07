import '../model/balance.dart';
import '../model/chips.dart';
import '../model/club.dart';
import '../model/morale.dart';
import '../model/player.dart';
import 'season_state.dart';

int chipCost(CareAction a, Balance b) => b.integer('care.${a.name}ChipCost');

/// Whether spending chips on [a] would change [p] and enough chips are left.
bool canApplyCare(SeasonState s, Player p, CareAction a, Balance b) {
  if (s.chips.of(a) < chipCost(a, b)) return false;
  return switch (a) {
    CareAction.injury => p.isInjured(s.round),
    CareAction.morale => moraleTier(p.morale, b) != MoraleTier.high,
    CareAction.condition => p.condition < 100,
  };
}

/// Spends chips on one player: injury heals fully, morale goes up one tier,
/// condition gains `care.conditionChipGain` (max 100). Throws [StateError] when
/// [canApplyCare] is false and [ArgumentError] for an unknown player.
SeasonState applyCare(SeasonState s, String playerId, CareAction a, Balance b) {
  final p = _find(s, playerId);
  if (!canApplyCare(s, p, a, b)) throw StateError('cannot apply ${a.name} care to $playerId');
  final Player next;
  switch (a) {
    case CareAction.injury:
      next = p.copyWith(injuredUntilRound: 0);
    case CareAction.morale:
      final up = moraleTier(p.morale, b) == MoraleTier.bad ? MoraleTier.average : MoraleTier.high;
      next = p.copyWith(morale: moraleValue(up, b));
    case CareAction.condition:
      final c = p.condition + b.integer('care.conditionChipGain');
      next = p.copyWith(condition: c > 100 ? 100 : c);
  }
  return s.copyWith(clubs: replacePlayer(s.clubs, next), chips: s.chips.add(a, -chipCost(a, b)));
}

/// Free refill of one chip type (sandbox source of chips).
SeasonState refillChips(SeasonState s, CareAction a, Balance b) =>
    s.copyWith(chips: s.chips.add(a, b.integer('care.refillChips')));

Player _find(SeasonState s, String id) {
  for (final c in s.clubs) {
    for (final p in c.players) {
      if (p.id == id) return p;
    }
  }
  throw ArgumentError('unknown player: $id');
}

/// Clubs with every player whose id is in [updated] replaced.
List<Club> replacePlayers(List<Club> clubs, Map<String, Player> updated) => [
      for (final c in clubs)
        c.players.any((p) => updated.containsKey(p.id))
            ? Club(id: c.id, name: c.name, players: [for (final p in c.players) updated[p.id] ?? p])
            : c
    ];

List<Club> replacePlayer(List<Club> clubs, Player p) => replacePlayers(clubs, {p.id: p});

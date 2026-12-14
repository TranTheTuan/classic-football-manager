import '../model/formation.dart';
import '../model/player.dart';
import '../model/position.dart';
import '../model/tactics.dart';

/// A player on the pitch right now.
class PitchView {
  final Player player;
  /// Index of the kickoff formation slot (see [SideView.formation]).
  final int slot;
  final Position slotPos;
  final int condition, yellows;
  const PitchView(this.player, this.slot, this.slotPos, this.condition, this.yellows);
}

/// Read-only picture of one side of a live match.
class SideView {
  final Formation formation;
  final List<PitchView> pitch;
  final List<Player> bench;
  final List<Player> sentOff;
  /// Players who left the pitch by a substitution or an injury (not sent off), in the order they left.
  final List<Player> subbedOff;
  /// Ids of players who came on by substitution and are still on the pitch.
  final Set<String> subbedOn;
  final Tactics tactics;
  final int subsLeft;
  const SideView(this.formation, this.pitch, this.bench, this.sentOff, this.subbedOff, this.subbedOn, this.tactics, this.subsLeft);

  PitchView? onPitch(String id) => pitch.where((p) => p.player.id == id).firstOrNull;
  Player? onBench(String id) => bench.where((p) => p.id == id).firstOrNull;
}

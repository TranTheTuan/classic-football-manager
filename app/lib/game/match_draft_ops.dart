import 'package:cfm_core/cfm_core.dart';

/// The engine ops that turn the live arrangement [live] (player id per kickoff slot, null for a
/// sent-off slot) into [target]: first one `Sub` per incoming player, then `Swap`s for the slots
/// still wrong. An incoming player is paired with the outgoing player who stands in his target slot
/// when there is one. Returns null when the live pitch changed behind the target (an injury or an
/// automatic change), so that the incoming and outgoing players no longer match one to one.
List<LineupOp>? opsFor(List<String?> live, List<String?> target) {
  final liveIds = {for (final id in live) ?id};
  final targetIds = {for (final id in target) ?id};
  final outgoing = [for (final id in live) if (id != null && !targetIds.contains(id)) id];
  final incoming = [for (final id in target) if (id != null && !liveIds.contains(id)) id];
  if (incoming.length != outgoing.length) return null;
  final pitch = List<String?>.of(live);
  final ops = <LineupOp>[];
  final unpaired = <String>[];
  for (final inn in incoming) {
    final slot = target.indexOf(inn);
    final out = live[slot];
    if (out != null && outgoing.remove(out)) {
      ops.add(Sub(out, inn));
      pitch[slot] = inn;
    } else {
      unpaired.add(inn);
    }
  }
  for (var k = 0; k < unpaired.length; k++) {
    final out = outgoing[k];
    ops.add(Sub(out, unpaired[k]));
    pitch[live.indexOf(out)] = unpaired[k];
  }
  for (var s = 0; s < pitch.length; s++) {
    if (pitch[s] == target[s]) continue;
    final other = pitch.indexOf(target[s]);
    ops.add(Swap(pitch[s]!, pitch[other]!));
    pitch[other] = pitch[s];
    pitch[s] = target[s];
  }
  return ops;
}

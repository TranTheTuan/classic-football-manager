import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/foundation.dart';

import 'match_draft_ops.dart';

/// Where a dragged player is: on a kickoff formation slot of the pitch, or on the bench row.
sealed class DraftEntry {
  const DraftEntry();
}

class DraftSlot extends DraftEntry {
  final int slot;
  const DraftSlot(this.slot);
}

class DraftBench extends DraftEntry {
  final String id;
  const DraftBench(this.id);
}

/// The arrangement the user wants for their side of a live match (who stands in which slot, who is
/// on the bench) plus tactics. The match is untouched until [confirm]. A player the draft took off
/// is on the bench row and can be put back; one taken off by a confirmed change cannot.
class MatchDraft extends ChangeNotifier {
  final MatchSession session;
  final Side side;
  late List<String?> _slots, _base;
  /// The bench row: every player not on the pitch and not sent off, in display order.
  late List<String> _row, _liveRow;
  Tactics? _tactics;

  MatchDraft(this.session, this.side) {
    _liveRow = [];
    _reset();
  }

  SideView get live => session.view(side);

  List<String?> _liveSlots() {
    final v = live;
    final s = List<String?>.filled(v.formation.slots.length, null);
    for (final p in v.pitch) {
      s[p.slot] = p.player.id;
    }
    return s;
  }

  void _reset() {
    _base = _liveSlots();
    _slots = List.of(_base);
    // Keep the order the user has seen; players new to the row (injured, auto-substituted) go last.
    final ids = [for (final p in live.bench) p.id, for (final p in live.subbedOff) p.id];
    _liveRow = [for (final id in _liveRow) if (ids.contains(id)) id, for (final id in ids) if (!_liveRow.contains(id)) id];
    _row = List.of(_liveRow);
    _tactics = null;
  }

  /// A draft nobody touched follows the live match (an automatic substitution changes it).
  void _sync() {
    if (!dirty && !listEquals(_base, _liveSlots())) _reset();
  }

  /// Player id per kickoff slot as the draft has it; null for a sent-off slot.
  List<String?> get slots {
    _sync();
    return List.unmodifiable(_slots);
  }

  /// The bench row in display order: the live bench, the players this draft took off (in the place
  /// of their replacements) and the players a confirmed change took off.
  List<String> get row {
    _sync();
    return List.unmodifiable(_row);
  }

  /// Players a confirmed change took off (or an injury): dimmed, they cannot come back.
  List<Player> get frozenOff => live.subbedOff;
  bool isFrozen(String id) => live.subbedOff.any((p) => p.id == id);

  /// The part of [row] that can be used.
  List<String> get bench => [for (final id in row) if (!isFrozen(id)) id];
  Set<String> get subbedOn => live.subbedOn;

  Tactics get tactics => _tactics ?? live.tactics;
  bool get dirty => !listEquals(_slots, _base) || (_tactics != null && _tactics != live.tactics);

  Set<String> get incoming => {for (final id in _slots) if (id != null && !_base.contains(id)) id};
  Set<String> get outgoing => {for (final id in _base) if (id != null && !_slots.contains(id)) id};

  /// Players whose slot differs from the live match (including the incoming ones).
  Set<String> get changed => {
        for (var s = 0; s < _slots.length; s++)
          if (_slots[s] != null && _slots[s] != _base[s]) _slots[s]!,
        ...outgoing,
      };

  int get subsLeft => live.subsLeft - incoming.length;

  Player? player(String id) {
    for (final sheet in [session.input.home, session.input.away]) {
      final p = sheet.players[id];
      if (p != null) return p;
    }
    return null;
  }

  /// Condition (0-100) of [id]: live on the pitch, otherwise the squad value.
  int conditionOf(String id) => live.pitch.where((p) => p.player.id == id).firstOrNull?.condition ?? player(id)?.condition ?? 0;

  /// The ops a Confirm would send now.
  /// Null when the draft is stale.
  List<LineupOp>? get ops => opsFor(_liveSlots(), _slots);

  /// Swaps two entries of the arrangement. Returns why it is refused, or null when done.
  ChangeIssue? swap(DraftEntry a, DraftEntry b) {
    _sync();
    final slots = List<String?>.of(_slots), row = List<String>.of(_row);
    switch ((a, b)) {
      case (DraftSlot(slot: final x), DraftSlot(slot: final y)):
        if (x == y) return null;
        if (slots[x] == null || slots[y] == null) return ChangeIssue.sentOff;
        final t = slots[x];
        slots[x] = slots[y];
        slots[y] = t;
      case (DraftBench(id: final id), DraftSlot(slot: final s)) || (DraftSlot(slot: final s), DraftBench(id: final id)):
        final at = row.indexOf(id);
        if (at < 0 || isFrozen(id)) return ChangeIssue.unknownIn;
        if (slots[s] == null) return ChangeIssue.sentOff;
        row[at] = slots[s]!;
        slots[s] = id;
      case (DraftBench(), DraftBench()):
        return null;
    }
    final ops = opsFor(_liveSlots(), slots);
    if (ops == null) return ChangeIssue.unknownIn;
    final issue = session.check(side, MatchChange(ops: ops)).issue;
    if (issue != null) return issue;
    _slots = slots;
    _row = row;
    notifyListeners();
    return null;
  }

  void setTactics(Tactics t) {
    _tactics = t == live.tactics ? null : t;
    notifyListeners();
  }

  void cancel() {
    _reset();
    notifyListeners();
  }

  /// Sends the whole draft to the match at the current minute. All or nothing: when it can no longer
  /// be applied the draft is dropped and the reason returned.
  ChangeIssue? confirm() {
    if (!dirty) return null;
    final ops = this.ops;
    final change = ops == null ? null : MatchChange(tactics: _tactics, ops: ops);
    final issue = change == null ? ChangeIssue.unknownIn : session.check(side, change).issue;
    if (issue == null) {
      session.apply(side, change!);
      _liveRow = List.of(_row); // the players who went off stay where the user saw them
    }
    cancel();
    return issue;
  }
}

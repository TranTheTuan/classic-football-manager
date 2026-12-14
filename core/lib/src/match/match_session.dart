import '../model/balance.dart';
import '../model/lineup.dart';
import '../model/player.dart';
import '../model/position.dart';
import '../model/tactics.dart';
import '../rng/rng.dart';
import 'match_change.dart';
import 'match_config.dart';
import 'match_event.dart';
import 'match_input.dart';
import 'match_result.dart';
import 'side_view.dart';
import 'team_ratings.dart';

class _Team {
  final Side side;
  final TeamSheet sheet;
  final Map<String, Player> squad;
  Tactics tactics;
  final List<PitchPlayer> pitch = [];
  final List<Player> bench = [];
  final List<Player> sentOff = [];
  final List<Player> leftPitch = []; // substituted or injured off, in order
  final Set<String> cameOn = {};
  final Set<String> appeared = {};
  final Map<String, int> condition = {}; // id -> condition when leaving the pitch
  int subsUsed = 0;
  late TeamRatings ratings;
  _Team(this.side, TeamSheet s, Balance b)
      : sheet = s,
        squad = s.players,
        tactics = s.tactics {
    final l = s.lineup;
    for (var i = 0; i < l.starters.length; i++) {
      final p = squad[l.starters[i]]!;
      pitch.add(PitchPlayer(p, l.formation.slots[i].position, b, slot: i));
      appeared.add(p.id);
    }
    for (final id in l.bench) {
      bench.add(squad[id]!);
    }
  }
}

/// A match that can be advanced minute by minute and changed in between.
/// Pure and deterministic: same input, seed and changes (at the same minutes) give the same result,
/// however the minutes are chunked into [advanceTo] calls.
class MatchSession {
  final MatchInput input;
  final Balance _b;
  final MatchConfig _c;
  final Rng _rng;
  late final Map<Side, _Team> _teams;
  final List<MatchEvent> _events = [];
  final MatchStats _stats = MatchStats();
  final Map<Side, int> _goals = {Side.home: 0, Side.away: 0};

  /// Last minute played (0 before the first one).
  int minute = 0;
  /// 90 plus the stoppage time drawn at the start.
  late final int endMinute;
  bool finished = false;

  MatchSession(this.input, int seed)
      : _b = input.balance,
        _c = MatchConfig(input.balance),
        _rng = Rng(seed) {
    for (final s in [input.home, input.away]) {
      final issues = s.lineup.validate(s.players.values, 0);
      // Injury/suspension state is the caller's concern; structure must be sound.
      final bad = issues.where((i) => i.kind != LineupIssueKind.injured && i.kind != LineupIssueKind.suspended);
      if (bad.isNotEmpty) throw ArgumentError('invalid lineup: ${bad.join(', ')}');
    }
    _teams = {Side.home: _Team(Side.home, input.home, _b), Side.away: _Team(Side.away, input.away, _b)};
    endMinute = 90 + 1 + _rng.nextInt(_c.stoppageMax);
    _emit(0, EventType.kickoff, const [], null, 'kickoff');
  }

  int get homeGoals => _goals[Side.home]!;
  int get awayGoals => _goals[Side.away]!;
  List<MatchEvent> get events => List.unmodifiable(_events);

  /// Plays the minutes up to [target] (capped at [endMinute]); returns the events they produced.
  List<MatchEvent> advanceTo(int target) {
    final from = _events.length;
    final last = target < endMinute ? target : endMinute;
    while (minute < last) {
      _step(++minute);
    }
    if (minute == endMinute && !finished) {
      _emit(endMinute, EventType.fulltime, const [], null, 'fulltime');
      finished = true;
    }
    return _events.sublist(from);
  }

  MatchResult result() {
    if (!finished) throw StateError('match not finished');
    final cond = <String, int>{};
    for (final t in _teams.values) {
      cond.addAll(t.condition);
      for (final p in t.pitch) {
        cond[p.player.id] = p.condMilli ~/ 1000;
      }
    }
    return MatchResult(homeGoals, awayGoals, List.unmodifiable(_events), _stats, _ratings(), cond);
  }

  SideView view(Side s) {
    final t = _teams[s]!;
    return SideView(
        t.sheet.lineup.formation,
        [for (final p in t.pitch) PitchView(p.player, p.slot, p.slotPos, p.condMilli ~/ 1000, p.yellows)],
        List.of(t.bench),
        List.of(t.sentOff),
        List.of(t.leftPitch),
        {for (final p in t.pitch) if (t.cameOn.contains(p.player.id)) p.player.id},
        t.tactics,
        _c.maxSubs - t.subsUsed);
  }

  /// What [change] would do to [s] right now, without doing it.
  ChangeCheck check(Side s, MatchChange change) {
    if (finished) return const ChangeCheck.fail(ChangeIssue.finished);
    final t = _teams[s]!;
    final pitch = [for (final p in t.pitch) PitchView(p.player, p.slot, p.slotPos, p.condMilli ~/ 1000, p.yellows)];
    final bench = List.of(t.bench);
    final off = List.of(t.leftPitch);
    final on = {for (final p in t.pitch) if (t.cameOn.contains(p.player.id)) p.player.id};
    var left = _c.maxSubs - t.subsUsed;
    int at(String id) => pitch.indexWhere((p) => p.player.id == id);
    for (final op in change.ops) {
      switch (op) {
        case Sub(:final out, :final inn):
          final i = at(out);
          if (i < 0) return ChangeCheck.fail(_wasSentOff(t, out) ? ChangeIssue.sentOff : ChangeIssue.unknownOut);
          final j = bench.indexWhere((p) => p.id == inn);
          if (j < 0) return const ChangeCheck.fail(ChangeIssue.unknownIn);
          if (left <= 0) return const ChangeCheck.fail(ChangeIssue.subLimit);
          left--;
          final o = pitch[i];
          final n = bench.removeAt(j);
          off.add(o.player);
          on.remove(out);
          on.add(n.id);
          pitch[i] = PitchView(n, o.slot, o.slotPos, n.condition, 0);
        case Swap(:final a, :final b):
          if (a == b) return const ChangeCheck.fail(ChangeIssue.sameSlot);
          final i = at(a), j = at(b);
          if (i < 0 || j < 0) {
            return ChangeCheck.fail(_wasSentOff(t, i < 0 ? a : b) ? ChangeIssue.sentOff : ChangeIssue.unknownOut);
          }
          if (pitch[i].slotPos == Position.gk || pitch[j].slotPos == Position.gk) {
            return const ChangeCheck.fail(ChangeIssue.goalkeeperSwap);
          }
          final x = pitch[i], y = pitch[j];
          pitch[i] = PitchView(x.player, y.slot, y.slotPos, x.condition, x.yellows);
          pitch[j] = PitchView(y.player, x.slot, x.slotPos, y.condition, y.yellows);
      }
    }
    pitch.sort((x, y) => x.slot.compareTo(y.slot));
    return ChangeCheck.ok(SideView(t.sheet.lineup.formation, pitch, bench, List.of(t.sentOff), off, on, change.tactics ?? t.tactics, left));
  }

  bool _wasSentOff(_Team t, String id) => t.sentOff.any((p) => p.id == id);

  /// Applies [change] to [s] now (affects the minutes after [minute]); throws [ArgumentError] if invalid.
  void apply(Side s, MatchChange change) {
    final c = check(s, change);
    if (!c.ok) throw ArgumentError('invalid change: ${c.issue}');
    final t = _teams[s]!;
    if (change.tactics != null) t.tactics = change.tactics!;
    for (final op in change.ops) {
      switch (op) {
        case Sub(:final out, :final inn):
          final o = t.pitch.firstWhere((p) => p.player.id == out);
          final n = t.bench.firstWhere((p) => p.id == inn);
          _substitute(t, o, n, minute, 'sub.tactical', 0);
        case Swap(:final a, :final b):
          final x = t.pitch.firstWhere((p) => p.player.id == a), y = t.pitch.firstWhere((p) => p.player.id == b);
          final xp = x.slotPos, xs = x.slot;
          x.moveTo(y.slotPos, _b);
          x.slot = y.slot;
          y.moveTo(xp, _b);
          y.slot = xs;
      }
    }
    t.pitch.sort((x, y) => x.slot.compareTo(y.slot));
  }

  void _emit(int minute, EventType t, List<String> ids, Side? side, String key, [Map<String, int> data = const {}]) =>
      _events.add(MatchEvent(minute, t, ids, side, data, key));

  int _clamp(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

  SideStats _st(Side s) => s == Side.home ? _stats.home : _stats.away;

  void _substitute(_Team t, PitchPlayer out, Player inn, int minute, String key, int reason) {
    t.condition[out.player.id] = out.condMilli ~/ 1000;
    t.leftPitch.add(out.player);
    t.cameOn.add(inn.id);
    t.bench.remove(inn);
    t.subsUsed++;
    t.appeared.add(inn.id);
    t.pitch[t.pitch.indexOf(out)] = PitchPlayer(inn, out.slotPos, _b, slot: out.slot);
    _emit(minute, EventType.substitution, [out.player.id, inn.id], t.side, key, {'reason': reason});
  }

  void _removeOrSub(_Team t, PitchPlayer out, int minute, bool allowSub) {
    Player? inn;
    if (allowSub && t.subsUsed < _c.maxSubs && t.bench.isNotEmpty) {
      var bestV = -1;
      for (final p in t.bench) {
        final v = p.attributes.overall(out.slotPos, _b) + (p.primary == out.slotPos ? 100 : 0);
        if (v > bestV) {
          inn = p;
          bestV = v;
        }
      }
    }
    if (inn != null) {
      _substitute(t, out, inn, minute, 'sub.auto', 1);
    } else {
      t.condition[out.player.id] = out.condMilli ~/ 1000;
      t.pitch.remove(out);
      if (allowSub) {
        t.leftPitch.add(out.player);
      } else {
        t.sentOff.add(out.player);
      }
      if (out.slotPos == Position.gk && t.pitch.isNotEmpty) {
        PitchPlayer? k;
        for (final p in t.pitch) {
          if (k == null || p.player.attributes.overall(Position.gk, _b) > k.player.attributes.overall(Position.gk, _b)) k = p;
        }
        k!.moveTo(Position.gk, _b);
      }
    }
  }

  // Weighted pick of an on-pitch player; weight = table[slotPos] * extra.
  PitchPlayer _pickWeighted(_Team t, Map<Position, int> table, int Function(PitchPlayer) extra) {
    var total = 0;
    for (final p in t.pitch) {
      total += (table[p.slotPos] ?? 0) * extra(p);
    }
    if (total <= 0) return t.pitch[_rng.nextInt(t.pitch.length)];
    var r = _rng.nextInt(total);
    for (final p in t.pitch) {
      final w = (table[p.slotPos] ?? 0) * extra(p);
      if (r < w) return p;
      r -= w;
    }
    return t.pitch.last;
  }

  static const _shooterW = {Position.fwd: 6, Position.mid: 3, Position.def: 1};
  static const _cardW = {Position.def: 3, Position.mid: 3, Position.fwd: 2, Position.gk: 1};

  void _applyHalftime(int minute) {
    for (final s in Side.values) {
      final ch = input.halftimeChanges[s];
      if (ch == null) continue;
      final t = _teams[s]!;
      if (ch.tactics != null) t.tactics = ch.tactics!;
      for (final (o, i) in ch.subs) {
        final out = t.pitch.where((p) => p.player.id == o).firstOrNull;
        final inn = t.bench.where((p) => p.id == i).firstOrNull;
        if (out == null || inn == null || t.subsUsed >= _c.maxSubs) {
          throw ArgumentError('invalid halftime substitution $o -> $i');
        }
        _substitute(t, out, inn, minute, 'sub.tactical', 0);
      }
    }
  }

  void _step(int minute) {
    final c = _c, rng = _rng;
    final home = _teams[Side.home]!, away = _teams[Side.away]!;
    for (final t in _teams.values) {
      t.ratings = computeRatings(t.pitch, t.tactics, c);
    }
    final hr = home.ratings, ar = away.ratings;
    final hMid = hr.midfield + c.homeAdvDeci;
    final pHome = _clamp(500 + (hMid - ar.midfield) * c.possK ~/ 100, c.possMin, c.possMax);
    final att = rng.chance(pHome) ? home : away;
    final def = att == home ? away : home;
    _st(att.side).possessionMinutes++;

    // Fatigue.
    for (final t in _teams.values) {
      for (final p in t.pitch) {
        final loss = c.fatigueBase -
            p.player.attributes.stamina * c.fatigueStaminaK ~/ 100 +
            c.pressFatigue[t.tactics.pressing.index] +
            c.tempoFatigue[t.tactics.tempo.index];
        p.condMilli = _clamp(p.condMilli - (loss < c.fatigueMin ? c.fatigueMin : loss), 0, 100000);
      }
    }

    // Chance -> shot -> save / goal.
    final bonus = att == home ? c.homeAdvDeci : 0;
    final pChance = _clamp(
        (c.chanceBase + (att.ratings.attack + bonus - def.ratings.defence) * c.chanceK ~/ 100) *
            c.tempoChance[att.tactics.tempo.index] ~/ 1000,
        c.chanceMin, c.chanceMax);
    if (att.pitch.isNotEmpty && def.pitch.isNotEmpty && rng.chance(pChance)) {
      final shooter = _pickWeighted(att, _shooterW, (p) => p.player.attributes.shooting * p.condFactor ~/ 100);
      final sEff = shooter.player.attributes.shooting * 10 * shooter.condFactor ~/ 1000;
      final pOt = _clamp(c.otBase + (sEff - def.ratings.defence) * c.otK ~/ 100, c.otMin, c.otMax);
      final pGoal = _clamp(c.goalBase + (sEff - def.ratings.keeper) * c.goalK ~/ 100, c.goalMin, c.goalMax);
      final xg = pOt * pGoal ~/ 1000;
      final id = shooter.player.id;
      if (xg >= c.bigChanceXg) _emit(minute, EventType.chance, [id], att.side, 'chance.big', {'xg': xg});
      final onTarget = rng.chance(pOt);
      final s = _st(att.side);
      s.shots++;
      s.xgMilli += xg;
      _emit(minute, EventType.shot, [id], att.side, onTarget ? 'shot.on' : 'shot.off', {'xg': xg, 'onTarget': onTarget ? 1 : 0});
      if (onTarget) {
        s.shotsOnTarget++;
        if (rng.chance(pGoal)) {
          _goals[att.side] = _goals[att.side]! + 1;
          _emit(minute, EventType.goal, [id], att.side, 'goal', {'xg': xg});
        } else {
          final k = def.pitch.where((p) => p.slotPos == Position.gk).firstOrNull;
          _emit(minute, EventType.save, [if (k != null) k.player.id], def.side, 'save');
        }
      }
    }

    // Cards and injuries.
    for (final t in _teams.values) {
      if (t.pitch.isEmpty) continue;
      final yp = c.yellowPpm * c.pressYellow[t.tactics.pressing.index] ~/ 1000;
      final direct = rng.nextInt(1000000) < c.redPpm;
      if (direct || rng.nextInt(1000000) < yp) {
        final p = _pickWeighted(t, _cardW, (p) => (100 - p.player.attributes.tackling ~/ 2) ~/ (1 + 3 * p.yellows));
        final id = p.player.id;
        _emit(minute, EventType.foul, [id], t.side, 'foul');
        if (direct || ++p.yellows == 2) {
          final ban = 1 + rng.nextInt(c.redBanMax);
          _emit(minute, EventType.red, [id], t.side, direct ? 'red.direct' : 'red.second', {'secondYellow': direct ? 0 : 1, 'ban': ban});
          _removeOrSub(t, p, minute, false);
        } else {
          _emit(minute, EventType.yellow, [id], t.side, 'yellow');
        }
      }
      for (final p in List.of(t.pitch)) {
        final ppm = c.injuryPpm * (1000 + (100000 - p.condMilli) * 6 ~/ 1000) ~/ 1000;
        if (rng.nextInt(1000000) < ppm) {
          _emit(minute, EventType.injury, [p.player.id], t.side, 'injury', {'rounds': 1 + rng.nextInt(c.injuryMaxRounds)});
          _removeOrSub(t, p, minute, true);
        }
      }
    }

    if (minute == 45) {
      _emit(45, EventType.halftime, const [], null, 'halftime');
      _applyHalftime(45);
    }
  }

  Map<String, int> _ratings() {
    final out = <String, int>{};
    for (final t in _teams.values) {
      final mine = _goals[t.side]!, theirs = _goals[t.side == Side.home ? Side.away : Side.home]!;
      final base = 60 + (mine > theirs ? 3 : (mine < theirs ? -3 : 0)) + (theirs == 0 ? 3 : 0);
      for (final id in t.appeared) {
        out[id] = base;
      }
    }
    for (final e in _events) {
      if (e.playerIds.isEmpty) continue;
      final id = e.playerIds.first;
      final d = switch (e.type) {
        EventType.goal => 12,
        EventType.save => 3,
        EventType.yellow => -3,
        EventType.red => -15,
        _ => 0,
      };
      if (d != 0 && out.containsKey(id)) out[id] = out[id]! + d;
    }
    return {for (final e in out.entries) e.key: e.value < 10 ? 10 : (e.value > 100 ? 100 : e.value)};
  }
}

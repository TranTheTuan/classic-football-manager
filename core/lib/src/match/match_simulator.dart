import '../model/balance.dart';
import '../model/lineup.dart';
import '../model/player.dart';
import '../model/position.dart';
import '../model/tactics.dart';
import '../rng/rng.dart';
import 'match_config.dart';
import 'match_event.dart';
import 'match_input.dart';
import 'match_result.dart';
import 'team_ratings.dart';

class _Team {
  final Side side;
  final Map<String, Player> squad;
  Tactics tactics;
  final List<PitchPlayer> pitch = [];
  final List<Player> bench = [];
  final Set<String> appeared = {};
  final Map<String, int> condition = {}; // id -> condition when leaving the pitch
  int subsUsed = 0;
  late TeamRatings ratings;
  _Team(this.side, TeamSheet s, Balance b)
      : squad = s.players,
        tactics = s.tactics {
    final l = s.lineup;
    for (var i = 0; i < l.starters.length; i++) {
      final p = squad[l.starters[i]]!;
      pitch.add(PitchPlayer(p, l.formation.slots[i].position, b));
      appeared.add(p.id);
    }
    for (final id in l.bench) {
      bench.add(squad[id]!);
    }
  }
}

/// Pure, deterministic: same input and seed give the same result.
MatchResult simulate(MatchInput input, int seed) {
  final b = input.balance;
  for (final s in [input.home, input.away]) {
    final issues = s.lineup.validate(s.players.values, 0);
    // Injury/suspension state is the caller's concern; structure must be sound.
    final bad = issues.where((i) =>
        i.kind != LineupIssueKind.injured && i.kind != LineupIssueKind.suspended);
    if (bad.isNotEmpty) throw ArgumentError('invalid lineup: ${bad.join(', ')}');
  }
  final c = MatchConfig(b);
  final rng = Rng(seed);
  final home = _Team(Side.home, input.home, b), away = _Team(Side.away, input.away, b);
  final teams = {Side.home: home, Side.away: away};
  final events = <MatchEvent>[];
  final stats = MatchStats();
  SideStats st(Side s) => s == Side.home ? stats.home : stats.away;
  var goals = {Side.home: 0, Side.away: 0};
  final bans = <String, int>{};

  void emit(int minute, EventType t, List<String> ids, Side? side, String key,
          [Map<String, int> data = const {}]) =>
      events.add(MatchEvent(minute, t, ids, side, data, key));

  int clamp(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

  void removeOrSub(_Team t, PitchPlayer out, int minute, bool allowSub) {
    final i = t.pitch.indexOf(out);
    t.condition[out.player.id] = out.condMilli ~/ 1000;
    Player? inn;
    if (allowSub && t.subsUsed < c.maxSubs && t.bench.isNotEmpty) {
      var bestV = -1;
      for (final p in t.bench) {
        final v = p.attributes.overall(out.slotPos, b) + (p.primary == out.slotPos ? 100 : 0);
        if (v > bestV) {
          inn = p;
          bestV = v;
        }
      }
    }
    if (inn != null) {
      t.bench.remove(inn);
      t.subsUsed++;
      t.appeared.add(inn.id);
      t.pitch[i] = PitchPlayer(inn, out.slotPos, b);
      emit(minute, EventType.substitution, [out.player.id, inn.id], t.side, 'sub.auto', {'reason': 1});
    } else {
      t.pitch.removeAt(i);
      if (out.slotPos == Position.gk && t.pitch.isNotEmpty) {
        PitchPlayer? k;
        for (final p in t.pitch) {
          if (k == null || p.player.attributes.overall(Position.gk, b) > k.player.attributes.overall(Position.gk, b)) k = p;
        }
        k!.moveTo(Position.gk, b);
      }
    }
  }

  // Weighted pick of an on-pitch player; weight = table[slotPos] * extra.
  PitchPlayer pickWeighted(_Team t, Map<Position, int> table, int Function(PitchPlayer) extra) {
    var total = 0;
    for (final p in t.pitch) {
      total += (table[p.slotPos] ?? 0) * extra(p);
    }
    if (total <= 0) return t.pitch[rng.nextInt(t.pitch.length)];
    var r = rng.nextInt(total);
    for (final p in t.pitch) {
      final w = (table[p.slotPos] ?? 0) * extra(p);
      if (r < w) return p;
      r -= w;
    }
    return t.pitch.last;
  }

  const shooterW = {Position.fwd: 6, Position.mid: 3, Position.def: 1};
  const cardW = {Position.def: 3, Position.mid: 3, Position.fwd: 2, Position.gk: 1};

  void applyHalftime(int minute) {
    for (final s in Side.values) {
      final ch = input.halftimeChanges[s];
      if (ch == null) continue;
      final t = teams[s]!;
      if (ch.tactics != null) t.tactics = ch.tactics!;
      for (final (o, i) in ch.subs) {
        final out = t.pitch.where((p) => p.player.id == o).firstOrNull;
        final inn = t.bench.where((p) => p.id == i).firstOrNull;
        if (out == null || inn == null || t.subsUsed >= c.maxSubs) {
          throw ArgumentError('invalid halftime substitution $o -> $i');
        }
        t.condition[o] = out.condMilli ~/ 1000;
        t.bench.remove(inn);
        t.subsUsed++;
        t.appeared.add(inn.id);
        t.pitch[t.pitch.indexOf(out)] = PitchPlayer(inn, out.slotPos, b);
        emit(minute, EventType.substitution, [o, i], s, 'sub.tactical', {'reason': 0});
      }
    }
  }

  final stoppage = 1 + rng.nextInt(c.stoppageMax);
  final end = 90 + stoppage;
  emit(0, EventType.kickoff, const [], null, 'kickoff');

  for (var minute = 1; minute <= end; minute++) {
    for (final t in teams.values) {
      t.ratings = computeRatings(t.pitch, t.tactics, c);
    }
    final hr = home.ratings, ar = away.ratings;
    final hMid = hr.midfield + c.homeAdvDeci;
    final pHome = clamp(500 + (hMid - ar.midfield) * c.possK ~/ 100, c.possMin, c.possMax);
    final att = rng.chance(pHome) ? home : away;
    final def = att == home ? away : home;
    st(att.side).possessionMinutes++;

    // Fatigue.
    for (final t in teams.values) {
      for (final p in t.pitch) {
        final loss = c.fatigueBase -
            p.player.attributes.stamina * c.fatigueStaminaK ~/ 100 +
            c.pressFatigue[t.tactics.pressing.index] +
            c.tempoFatigue[t.tactics.tempo.index];
        p.condMilli = clamp(p.condMilli - (loss < c.fatigueMin ? c.fatigueMin : loss), 0, 100000);
      }
    }

    // Chance -> shot -> save / goal.
    final bonus = att == home ? c.homeAdvDeci : 0;
    final pChance = clamp(
        (c.chanceBase + (att.ratings.attack + bonus - def.ratings.defence) * c.chanceK ~/ 100) *
            c.tempoChance[att.tactics.tempo.index] ~/ 1000,
        c.chanceMin, c.chanceMax);
    if (att.pitch.isNotEmpty && def.pitch.isNotEmpty && rng.chance(pChance)) {
      final shooter = pickWeighted(att, shooterW, (p) => p.player.attributes.shooting * p.condFactor ~/ 100);
      final sEff = shooter.player.attributes.shooting * 10 * shooter.condFactor ~/ 1000;
      final pOt = clamp(c.otBase + (sEff - def.ratings.defence) * c.otK ~/ 100, c.otMin, c.otMax);
      final pGoal = clamp(c.goalBase + (sEff - def.ratings.keeper) * c.goalK ~/ 100, c.goalMin, c.goalMax);
      final xg = pOt * pGoal ~/ 1000;
      final id = shooter.player.id;
      if (xg >= c.bigChanceXg) emit(minute, EventType.chance, [id], att.side, 'chance.big', {'xg': xg});
      final onTarget = rng.chance(pOt);
      final s = st(att.side);
      s.shots++;
      s.xgMilli += xg;
      emit(minute, EventType.shot, [id], att.side, onTarget ? 'shot.on' : 'shot.off',
          {'xg': xg, 'onTarget': onTarget ? 1 : 0});
      if (onTarget) {
        s.shotsOnTarget++;
        if (rng.chance(pGoal)) {
          goals[att.side] = goals[att.side]! + 1;
          emit(minute, EventType.goal, [id], att.side, 'goal', {'xg': xg});
        } else {
          final k = def.pitch.where((p) => p.slotPos == Position.gk).firstOrNull;
          emit(minute, EventType.save, [if (k != null) k.player.id], def.side, 'save');
        }
      }
    }

    // Cards and injuries.
    for (final t in teams.values) {
      if (t.pitch.isEmpty) continue;
      final yp = c.yellowPpm * c.pressYellow[t.tactics.pressing.index] ~/ 1000;
      final direct = rng.nextInt(1000000) < c.redPpm;
      if (direct || rng.nextInt(1000000) < yp) {
        final p = pickWeighted(t, cardW, (p) => (100 - p.player.attributes.tackling ~/ 2) ~/ (1 + 3 * p.yellows));
        final id = p.player.id;
        emit(minute, EventType.foul, [id], t.side, 'foul');
        if (direct || ++p.yellows == 2) {
          bans[id] = 1 + rng.nextInt(c.redBanMax);
          emit(minute, EventType.red, [id], t.side, direct ? 'red.direct' : 'red.second',
              {'secondYellow': direct ? 0 : 1, 'ban': bans[id]!});
          removeOrSub(t, p, minute, false);
        } else {
          emit(minute, EventType.yellow, [id], t.side, 'yellow');
        }
      }
      for (final p in List.of(t.pitch)) {
        final ppm = c.injuryPpm * (1000 + (100000 - p.condMilli) * 6 ~/ 1000) ~/ 1000;
        if (rng.nextInt(1000000) < ppm) {
          emit(minute, EventType.injury, [p.player.id], t.side, 'injury',
              {'rounds': 1 + rng.nextInt(c.injuryMaxRounds)});
          removeOrSub(t, p, minute, true);
        }
      }
    }

    if (minute == 45) {
      emit(45, EventType.halftime, const [], null, 'halftime');
      applyHalftime(45);
    }
  }
  emit(end, EventType.fulltime, const [], null, 'fulltime');

  final cond = <String, int>{};
  for (final t in teams.values) {
    cond.addAll(t.condition);
    for (final p in t.pitch) {
      cond[p.player.id] = p.condMilli ~/ 1000;
    }
  }
  return MatchResult(goals[Side.home]!, goals[Side.away]!, List.unmodifiable(events), stats,
      _ratings(events, teams, goals), cond);
}

Map<String, int> _ratings(List<MatchEvent> events, Map<Side, _Team> teams, Map<Side, int> goals) {
  final out = <String, int>{};
  for (final t in teams.values) {
    final mine = goals[t.side]!, theirs = goals[t.side == Side.home ? Side.away : Side.home]!;
    final base = 60 + (mine > theirs ? 3 : (mine < theirs ? -3 : 0)) + (theirs == 0 ? 3 : 0);
    for (final id in t.appeared) {
      out[id] = base;
    }
  }
  for (final e in events) {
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

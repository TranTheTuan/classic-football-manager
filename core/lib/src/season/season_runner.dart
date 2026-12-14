import '../ai/ai_tactics.dart';
import '../ai/auto_lineup.dart';
import '../match/live_match.dart';
import '../match/match_event.dart';
import '../match/match_input.dart';
import '../match/match_result.dart';
import '../match/match_session.dart';
import '../match/match_simulator.dart';
import '../model/balance.dart';
import '../model/club.dart';
import '../model/lineup.dart';
import '../model/morale.dart';
import '../model/player.dart';
import '../model/tactics.dart';
import '../rng/rng.dart';
import 'club_stats.dart';
import 'fixtures.dart';
import 'season_state.dart';
import 'table.dart';
import 'team_choice.dart';

class PlayedMatch {
  final Fixture fixture;
  final MatchResult result;
  final Lineup homeLineup, awayLineup;
  final Tactics homeTactics, awayTactics;
  const PlayedMatch(this.fixture, this.result, this.homeLineup, this.awayLineup, this.homeTactics,
      this.awayTactics);
}

/// Plays every match of the next round, then applies post-match effects
/// (condition, injuries, bans, and for clubs in [choices] a morale drop after a
/// low rating, plus the round prize for the first of them). Clubs in [choices] use their own lineup, tactics and half-time
/// changes; everything else is AI. Pure and deterministic.
(SeasonState, List<PlayedMatch>) playRound(SeasonState s, int seed, Balance b,
    {Map<String, TeamChoice> choices = const {}}) {
  if (s.isOver) throw StateError('season is over');
  final round = s.round;
  final byId = {for (final c in s.clubs) c.id: c};
  for (final id in choices.keys) {
    if (!byId.containsKey(id)) throw ArgumentError('unknown club in choices: $id');
  }
  final roundRng = Rng(seed).fork('round$round');
  final played = <PlayedMatch>[];

  for (var m = 0; m < s.fixtures[round].length; m++) {
    final p = _prepare(s, m, b, choices, byId);
    played.add(PlayedMatch(p.fixture, simulate(p.input, roundRng.fork('m$m').next()), p.homeLineup, p.awayLineup,
        p.homeTactics, p.awayTactics));
  }
  return (_apply(s, played, b, choices.keys.toSet()), played);
}

class _Prepared {
  final Fixture fixture;
  final MatchInput input;
  final Lineup homeLineup, awayLineup;
  final Tactics homeTactics, awayTactics;
  const _Prepared(this.fixture, this.input, this.homeLineup, this.awayLineup, this.homeTactics, this.awayTactics);
}

/// Lineups, tactics and match input of fixture [m] in the current round.
_Prepared _prepare(SeasonState s, int m, Balance b, Map<String, TeamChoice> choices, Map<String, Club> byId) {
  final round = s.round;
  final f = s.fixtures[round][m];
  final home = byId[f.homeId]!, away = byId[f.awayId]!;
  final hc = choices[f.homeId], ac = choices[f.awayId];
  final hl = _lineup(hc, home, round, b), al = _lineup(ac, away, round, b);
  final hs = {for (final p in home.players) p.id: p}, as = {for (final p in away.players) p.id: p};
  final hStr = lineupStrength(hl, hs, b), aStr = lineupStrength(al, as, b);
  final ht = hc?.tactics ?? aiTactics(hStr, aStr, b), at = ac?.tactics ?? aiTactics(aStr, hStr, b);
  final input = MatchInput(TeamSheet(hl, ht, hs), TeamSheet(al, at, as), b, halftimeChanges: {
    if (hc?.halftime != null) Side.home: hc!.halftime!,
    if (ac?.halftime != null) Side.away: ac!.halftime!,
  });
  return _Prepared(f, input, hl, al, ht, at);
}

/// A round whose user match is still being played; every other fixture is already decided.
class RoundInProgress {
  final SeasonState _state;
  final Balance _b;
  final String _userClubId;
  final List<PlayedMatch?> _played;
  final int _userIndex;
  final _Prepared _user;
  final LiveMatch live;
  RoundInProgress._(this._state, this._b, this._userClubId, this._played, this._userIndex, this._user, this.live);

  Side get userSide => live.userSide;
  Fixture get fixture => _user.fixture;
}

/// Like [playRound], but the user's match stays live: all other fixtures are simulated now, with the
/// same seeds [playRound] uses, and [finishRound] applies the post-match effects once it is over.
RoundInProgress startRound(SeasonState s, int seed, Balance b, {required String userClubId, required TeamChoice choice}) {
  if (s.isOver) throw StateError('season is over');
  final byId = {for (final c in s.clubs) c.id: c};
  final fixtures = s.fixtures[s.round];
  final idx = fixtures.indexWhere((f) => f.homeId == userClubId || f.awayId == userClubId);
  if (idx < 0) throw ArgumentError('club has no fixture this round: $userClubId');
  final choices = {userClubId: choice};
  final roundRng = Rng(seed).fork('round${s.round}');
  final played = <PlayedMatch?>[];
  _Prepared? user;
  LiveMatch? live;
  for (var m = 0; m < fixtures.length; m++) {
    final p = _prepare(s, m, b, choices, byId);
    final matchSeed = roundRng.fork('m$m').next();
    if (m == idx) {
      user = p;
      live = LiveMatch(MatchSession(p.input, matchSeed), p.fixture.homeId == userClubId ? Side.home : Side.away);
      played.add(null);
    } else {
      played.add(PlayedMatch(p.fixture, simulate(p.input, matchSeed), p.homeLineup, p.awayLineup, p.homeTactics, p.awayTactics));
    }
  }
  return RoundInProgress._(s, b, userClubId, played, idx, user!, live!);
}

/// Ends a round started with [startRound]; the live match must have reached full time.
(SeasonState, List<PlayedMatch>) finishRound(RoundInProgress r) {
  if (!r.live.finished) throw StateError('match not finished');
  final u = r._user;
  final played = [
    for (var i = 0; i < r._played.length; i++)
      i == r._userIndex
          ? PlayedMatch(u.fixture, r.live.session.result(), u.homeLineup, u.awayLineup, u.homeTactics, u.awayTactics)
          : r._played[i]!
  ];
  return (_apply(r._state, played, r._b, {r._userClubId}), played);
}

Lineup _lineup(TeamChoice? choice, Club club, int round, Balance b) {
  final supplied = choice?.lineup;
  final l = supplied ?? autoLineup(club.players, aiFormation, round, b);
  final issues = l.validate(club.players, round);
  if (issues.isNotEmpty) {
    final msg = 'invalid ${supplied == null ? 'AI ' : ''}lineup for ${club.id}: $issues';
    throw supplied == null ? StateError(msg) : ArgumentError(msg);
  }
  return l;
}

SeasonState _apply(SeasonState s, List<PlayedMatch> played, Balance b, Set<String> userClubs) {
  final round = s.round;
  final cond = <String, int>{}, injuredFor = <String, int>{}, ban = <String, int>{};
  final yellows = Map.of(s.yellows);
  final ratings = <String, int>{for (final pm in played) ...pm.result.ratings};
  final dropBelow = b.integer('care.moraleDropRatingBelow');
  final limit = b.integer('season.yellowLimit');
  for (final pm in played) {
    cond.addAll(pm.result.finalCondition);
    for (final e in pm.result.events) {
      final id = e.playerIds.isEmpty ? '' : e.playerIds.first;
      switch (e.type) {
        case EventType.injury:
          injuredFor[id] = e.data['rounds']!;
        case EventType.red:
          ban[id] = e.data['ban']!;
        case EventType.yellow:
          final n = (yellows[id] ?? 0) + 1;
          if (n >= limit) {
            yellows.remove(id);
            ban[id] = (ban[id] ?? 0) + 1;
          } else {
            yellows[id] = n;
          }
        default:
      }
    }
  }
  Player update(Player p, bool user) {
    final rating = user ? ratings[p.id] : null;
    final rest = b.integer('season.recoveryBase') + p.attributes.stamina ~/ b.integer('season.recoveryStaminaDiv');
    final c = (cond[p.id] ?? p.condition) + rest;
    // Bans served this round (player was unavailable) tick down before new ones apply.
    final served = p.suspendedRounds > 0 ? p.suspendedRounds - 1 : 0;
    return p.copyWith(
      condition: c > 100 ? 100 : c,
      suspendedRounds: served + (ban[p.id] ?? 0),
      injuredUntilRound: injuredFor.containsKey(p.id) ? round + 1 + injuredFor[p.id]! : null,
      morale: rating != null && rating < dropBelow ? moraleDown(p.morale, b) : null,
    );
  }

  return SeasonState(
    s.season,
    [for (final c in s.clubs) Club(id: c.id, name: c.name, players: [for (final p in c.players) update(p, userClubs.contains(c.id))])],
    s.fixtures,
    round + 1,
    [
      ...s.results,
      for (final pm in played) FixtureResult(pm.fixture, pm.result.homeGoals, pm.result.awayGoals)
    ],
    yellows,
    chips: s.chips,
    trainingSessions: s.trainingSessions,
    cash: s.cash + _prize(played, userClubs, b),
    auction: s.auction,
    pendingSignings: s.pendingSignings,
    playerStats: played.fold(s.playerStats, (m, pm) => recordMatch(m, pm.result)),
    history: s.history,
  );
}

/// Round prize for the user's club (the first club in [userClubs]; cash belongs to one club).
int _prize(List<PlayedMatch> played, Set<String> userClubs, Balance b) {
  if (userClubs.isEmpty) return 0;
  final id = userClubs.first;
  for (final pm in played) {
    final f = pm.fixture, r = pm.result;
    if (f.homeId != id && f.awayId != id) continue;
    final (mine, theirs) = f.homeId == id ? (r.homeGoals, r.awayGoals) : (r.awayGoals, r.homeGoals);
    return b.integer(mine > theirs ? 'finance.winPrize' : (mine == theirs ? 'finance.drawPrize' : 'finance.lossPrize'));
  }
  return 0;
}

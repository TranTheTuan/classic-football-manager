import 'package:cfm_core/cfm_core.dart' as core;
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/foundation.dart';

import 'game_data.dart';
import 'lineup_editing.dart';
import 'lineup_editing.dart' as le;

/// All game state and actions for the UI. The UI never touches core rules directly.
class GameController extends ChangeNotifier {
  final GameData data;
  final int seed;
  late final String userClubId;
  late SeasonState state;
  late LineupDraft _draft;
  Tactics _tactics = const Tactics();
  List<PlayedMatch> lastRound = const [];

  /// Wall clock in ms; injected by tests. Only the app reads real time, core takes it as input.
  final int Function() now;

  GameController(this.data, {this.seed = 1, int Function()? clock})
      : now = clock ?? (() => DateTime.now().millisecondsSinceEpoch) {
    final world = generateWorld(seed, data.balance, data.names);
    state = SeasonState.start(world.clubs, seed,
        chips: Chips.all(data.balance.integer('care.startChips')), cash: data.balance.integer('finance.startCash'));
    userClubId = _medianClub(world.clubs);
    _draft = draftFromAuto(userClub.players, Formation.f442, 0, data.balance);
    settle();
  }

  Balance get _b => data.balance;

  String _medianClub(List<Club> clubs) {
    int strength(Club c) => lineupStrength(
        autoLineup(c.players, aiFormation, 0, _b), {for (final p in c.players) p.id: p}, _b);
    final ranked = [...clubs]..sort((a, b) {
        final d = strength(a) - strength(b);
        return d != 0 ? d : a.id.compareTo(b.id);
      });
    return ranked[ranked.length ~/ 2].id;
  }

  // ---- views -------------------------------------------------------------

  Club clubById(String id) => state.clubs.firstWhere((c) => c.id == id);
  Club get userClub => clubById(userClubId);
  List<Player> get squad => userClub.players;
  Map<String, Player> get playersById => {for (final c in state.clubs) for (final p in c.players) p.id: p};
  int get round => state.round;
  int get season => state.season;
  bool get isOver => state.isOver;

  Formation get formation => _draft.formation;
  Tactics get tactics => _tactics;
  List<String> get starters => List.unmodifiable(_draft.starters);
  List<String> get benchRow => List.unmodifiable(_draft.bench);
  Set<String> get matchdayBench => _draft.matchdayBench(squad, round);
  Lineup get lineup => _draft.toLineup(squad, round);
  List<LineupIssue> get issues => lineup.validate(squad, round);
  bool get canPlay => !isOver && issues.isEmpty;
  int get ownStrength => lineupStrength(lineup, {for (final p in squad) p.id: p}, _b);

  Fixture? get nextFixture =>
      isOver ? null : state.fixtures[round].firstWhere((f) => f.homeId == userClubId || f.awayId == userClubId);
  bool get isHome => nextFixture?.homeId == userClubId;
  Club? get opponent {
    final f = nextFixture;
    return f == null ? null : clubById(f.homeId == userClubId ? f.awayId : f.homeId);
  }

  int get opponentStrength {
    final o = opponent;
    if (o == null) return 0;
    return lineupStrength(autoLineup(o.players, aiFormation, round, _b), {for (final p in o.players) p.id: p}, _b);
  }

  int get injuredCount => squad.where((p) => p.isInjured(round)).length;
  int get suspendedCount => squad.where((p) => p.isSuspended).length;

  /// Results of the user's finished matches, oldest first, at most 5.
  List<String> get lastFive {
    final out = <String>[];
    for (final r in state.results) {
      final home = r.fixture.homeId == userClubId;
      if (!home && r.fixture.awayId != userClubId) continue;
      final mine = home ? r.homeGoals : r.awayGoals, theirs = home ? r.awayGoals : r.homeGoals;
      out.add(mine > theirs ? 'W' : (mine == theirs ? 'D' : 'L'));
    }
    return out.length <= 5 ? out : out.sublist(out.length - 5);
  }

  List<TableRow> get table => state.table;
  int get position => table.indexWhere((r) => r.clubId == userClubId) + 1;
  String? get championId => isOver ? table.first.clubId : null;

  PlayedMatch? get userMatch {
    for (final m in lastRound) {
      if (m.fixture.homeId == userClubId || m.fixture.awayId == userClubId) return m;
    }
    return null;
  }

  Chips get chips => state.chips;
  bool canCare(String playerId, CareAction a) => canApplyCare(state, playersById[playerId]!, a, _b);
  int careCost(CareAction a) => chipCost(a, _b);

  // ---- money and transfers -------------------------------------------------

  int get cash => state.cash;
  AuctionList get auction => state.auction!;
  List<Player> get pendingSignings => state.pendingSignings;
  LotState lotState(int lot) => core.lotState(auction, lot, now(), _b);
  BidCheck canBid(int lot) => core.canBid(state, lot, now(), _b);

  /// Cash not tied up in lots the user currently leads.
  int get available => cash - committedCash(auction, now(), _b);
  SquadCheck canSign(String id) => core.canSign(state, userClubId, id, _b);
  SquadCheck canRemove(String id) => core.canRemove(state, userClubId, id, _b);
  bool isOwn(String playerId) => squad.any((p) => p.id == playerId);

  void bid(int lot) {
    state = placeBid(state, lot, now(), _b);
    notifyListeners();
  }

  /// Settles ended lots (and renews the list); returns what was settled now.
  List<SettledLot> settle() {
    final (next, out) = settleAuction(state, userClubId, seed, now(), _b, data.names);
    if (identical(next, state)) return out;
    state = next;
    notifyListeners();
    return out;
  }

  void sign(String id) => _squadChange(signPending(state, userClubId, id, _b));
  void sell(String id) => _squadChange(sellPlayer(state, userClubId, id, _b));
  void release(String id) => _squadChange(releasePlayer(state, userClubId, id, _b));

  void _squadChange(SeasonState next) {
    state = next;
    _trainPlayers.removeWhere((id) => !isOwn(id));
    _draft = repairForRound(_draft, squad, round, _b);
    notifyListeners();
  }

  // ---- actions -----------------------------------------------------------

  /// Spends chips on one of the user's players (see core `applyCare`).
  void care(String playerId, CareAction a) {
    state = applyCare(state, playerId, a, _b);
    notifyListeners();
  }

  // ---- training ----------------------------------------------------------

  final List<String> _trainPlayers = [];
  final List<String> _trainExercises = [];
  List<String> get trainingPlayers => List.unmodifiable(_trainPlayers.where((id) => squad.any((p) => p.id == id)));
  List<Exercise> get trainingExercises => [for (final id in _trainExercises) data.training.byId(id)!];
  int get maxExercises => _b.integer('training.maxExercises');
  int get sessionCostPerPlayer => sessionCost(trainingExercises, _b);
  bool get canTrain => trainingPlayers.isNotEmpty && _trainExercises.isNotEmpty;

  void togglePlayer(String id) {
    _trainPlayers.contains(id) ? _trainPlayers.remove(id) : _trainPlayers.add(id);
    notifyListeners();
  }

  void selectPlayers(Iterable<String> ids) {
    for (final id in ids) {
      if (!_trainPlayers.contains(id)) _trainPlayers.add(id);
    }
    notifyListeners();
  }

  void clearPlayers() {
    _trainPlayers.clear();
    notifyListeners();
  }

  /// Adds an exercise to the next free slot; ignored when full or already chosen.
  void addExercise(String id) {
    if (_trainExercises.length >= maxExercises || _trainExercises.contains(id)) return;
    _trainExercises.add(id);
    notifyListeners();
  }

  void removeExerciseAt(int i) {
    _trainExercises.removeAt(i);
    notifyListeners();
  }

  /// Runs one session with the current selection (kept for the next session).
  TrainingReport startTraining() {
    final (next, report) = train(state, userClubId, trainingPlayers, List.of(_trainExercises), data.training, seed, _b);
    state = next;
    notifyListeners();
    return report;
  }

  /// Free chip refill (sandbox; no real source of chips yet).
  void refill(CareAction a) {
    state = refillChips(state, a, _b);
    notifyListeners();
  }

  /// Swap two XI slots. Returns the reason when rejected (state unchanged), else null.
  LineupIssue? swapSlots(int i, int j) => _try(le.swapSlots(_draft, i, j));

  /// Put a bench-row player into [slot]. Returns the reason when rejected, else null.
  LineupIssue? swapStarterWithBench(int slot, String benchId) =>
      _try(le.swapStarterWithBench(_draft, slot, benchId));

  LineupIssue? _try(LineupDraft? next) {
    if (next == null) return null;
    final issue = firstIssue(next, squad, round);
    if (issue != null) return issue;
    _draft = next;
    notifyListeners();
    return null;
  }

  void setFormation(Formation f) {
    _draft = draftFromAuto(squad, f, round, _b);
    notifyListeners();
  }

  void setTactics(Tactics t) {
    _tactics = t;
    notifyListeners();
  }

  /// Plays the round with the user's lineup and tactics; everyone else is AI.
  void playRound() {
    if (!canPlay) throw StateError('cannot play: ${isOver ? 'season over' : issues}');
    final (next, played) = core.playRound(state, seed * 1000 + state.season, _b,
        choices: {userClubId: TeamChoice(lineup: lineup, tactics: _tactics)});
    state = next;
    lastRound = played;
    if (!state.isOver) _draft = repairForRound(_draft, squad, state.round, _b);
    notifyListeners();
  }

  void startNextSeason() {
    if (!isOver) throw StateError('season is not over');
    state = state.nextSeason(seed + state.season);
    lastRound = const [];
    _draft = draftFromAuto(squad, _draft.formation, 0, _b);
    notifyListeners();
  }
}

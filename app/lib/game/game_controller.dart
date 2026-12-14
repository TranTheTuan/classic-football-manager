import 'package:cfm_core/cfm_core.dart' as core;
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/foundation.dart';

import '../ui/club_kit.dart' show Kit;
import '../ui/kit_store_catalog.dart';
import 'game_data.dart';
import 'live_match_controller.dart';
import 'lineup_editing.dart';
import 'lineup_editing.dart' as le;

/// All game state and actions for the UI. The UI never touches core rules directly.
class GameController extends ChangeNotifier {
  static const saveVersion = 1;

  final GameData data;
  late int seed;
  late String userClubId;
  late SeasonState state;
  late LineupDraft _draft;
  late Tactics _tactics;
  List<PlayedMatch> lastRound = const [];

  /// When this career started (wall clock ms): shown as "Founded" and "Career started".
  late int createdMs;
  late ClubProfile clubProfile;
  late CoachProfile coachProfile;

  /// Wall clock in ms; injected by tests. Only the app reads real time, core takes it as input.
  final int Function() now;

  GameController(this.data, {int seed = 1, int Function()? clock})
      : now = clock ?? (() => DateTime.now().millisecondsSinceEpoch) {
    _start(seed);
  }

  /// Restores a game written by [toSave]. Throws [FormatException] on an unknown version or bad data.
  GameController.fromSave(this.data, Map<String, dynamic> j, {int Function()? clock})
      : now = clock ?? (() => DateTime.now().millisecondsSinceEpoch) {
    if (j['saveVersion'] != saveVersion) throw FormatException('save: unsupported saveVersion ${j['saveVersion']}');
    try {
      seed = j['seed'] as int;
      createdMs = j['createdMs'] as int;
      state = SeasonState.fromJson(j['state'] as Map<String, dynamic>, defaultCash: _b.integer('finance.startCash'));
      userClubId = j['userClubId'] as String;
      if (!state.clubs.any((c) => c.id == userClubId)) throw FormatException('save: unknown club $userClubId');
      final d = j['draft'] as Map<String, dynamic>;
      _draft = repairForRound(
          LineupDraft(Formation.byName(d['formation'] as String), (d['starters'] as List).cast<String>(),
              (d['bench'] as List).cast<String>()),
          squad, isOver ? 0 : round, _b);
      _tactics = Tactics.fromJson(j['tactics'] as Map<String, dynamic>);
      clubProfile = ClubProfile.fromJson(j['club'] as Map<String, dynamic>);
      coachProfile = CoachProfile.fromJson(j['coach'] as Map<String, dynamic>);
    } on TypeError catch (e) {
      throw FormatException('save: malformed data ($e)');
    } on ArgumentError catch (e) {
      throw FormatException('save: malformed data ($e)');
    }
    settle();
  }

  Map<String, dynamic> toSave() => {
        'saveVersion': saveVersion,
        'createdMs': createdMs,
        'seed': seed,
        'userClubId': userClubId,
        'state': state.toJson(),
        'draft': {'formation': _draft.formation.name, 'starters': _draft.starters, 'bench': _draft.bench},
        'tactics': _tactics.toJson(),
        'club': clubProfile.toJson(),
        'coach': coachProfile.toJson(),
      };

  void _start(int seed) {
    this.seed = seed;
    final world = generateWorld(seed, data.balance, data.names);
    state = SeasonState.start(world.clubs, seed,
        chips: Chips.all(data.balance.integer('care.startChips')), cash: data.balance.integer('finance.startCash'));
    userClubId = _medianClub(world.clubs);
    _draft = draftFromAuto(userClub.players, Formation.f442, 0, data.balance);
    _tactics = const Tactics();
    lastRound = const [];
    _trainPlayers.clear();
    _trainExercises.clear();
    createdMs = now();
    clubProfile = ClubProfile(country: defaultCountry, fanClub: '${userClub.name} Fans');
    coachProfile = const CoachProfile(name: 'Manager', country: defaultCountry);
    settle();
  }

  static const defaultCountry = 'England';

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

  /// The user's finished matches of this season, oldest first.
  List<FixtureResult> get _userResults => [
        for (final r in state.results)
          if (r.fixture.homeId == userClubId || r.fixture.awayId == userClubId) r
      ];

  /// The user's most recent finished match this season (score only), or null.
  FixtureResult? get lastUserResult => _userResults.lastOrNull;

  /// Results of the user's finished matches, oldest first, at most 5.
  List<String> get lastFive {
    final out = <String>[
      for (final r in _userResults)
        () {
          final home = r.fixture.homeId == userClubId;
          final mine = home ? r.homeGoals : r.awayGoals, theirs = home ? r.awayGoals : r.homeGoals;
          return mine > theirs ? 'W' : (mine == theirs ? 'D' : 'L');
        }()
    ];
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

  // ---- club and coach ----------------------------------------------------

  /// Why [name] cannot be the club name, or null when it can.
  String? clubNameError(String name) {
    final n = name.trim();
    if (n.length < 3 || n.length > 24) return '3 to 24 characters';
    final lower = n.toLowerCase();
    if (state.clubs.any((c) => c.id != userClubId && c.name.toLowerCase() == lower)) return 'Another club has this name';
    return null;
  }

  /// Why [name] cannot be the coach name, or null when it can.
  String? coachNameError(String name) {
    final n = name.trim().length;
    return n < 2 || n > 24 ? '2 to 24 characters' : null;
  }

  /// Saves the club details; the name must pass [clubNameError].
  void updateClub({required String name, required String country, required String fanClub, required String city}) {
    final err = clubNameError(name);
    if (err != null) throw ArgumentError(err);
    state = renameClub(state, userClubId, name.trim());
    clubProfile = clubProfile.copyWith(country: country, fanClub: fanClub.trim(), city: city.trim());
    notifyListeners();
  }

  void updateCoach({required String name, required String country}) {
    final err = coachNameError(name);
    if (err != null) throw ArgumentError(err);
    coachProfile = CoachProfile(name: name.trim(), country: country);
    notifyListeners();
  }

  /// Picking the shirt the other slot wears swaps the two, so one shirt is never both home and away.
  void setShirt(ShirtSlot slot, int index) {
    final p = clubProfile;
    clubProfile = switch (slot) {
      ShirtSlot.home => p.copyWith(homeShirt: index, awayShirt: p.awayShirt == index ? p.homeShirt : null),
      ShirtSlot.away => p.copyWith(awayShirt: index, homeShirt: p.homeShirt == index ? p.awayShirt : null),
      ShirtSlot.homeGk => p.copyWith(homeGk: index, awayGk: p.awayGk == index ? p.homeGk : null),
      ShirtSlot.awayGk => p.copyWith(awayGk: index, homeGk: p.homeGk == index ? p.awayGk : null),
    };
    notifyListeners();
  }

  void setCrest(int index) {
    clubProfile = clubProfile.copyWith(crest: index);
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

  RoundInProgress? _rip;

  /// The user's match while it is being played (null otherwise).
  LiveMatchController? live;

  /// Starts the user's match live; every other fixture is already decided and the season does not
  /// change until [finishMatch].
  void startMatch({Duration? tick}) {
    if (!canPlay) throw StateError('cannot play: ${isOver ? 'season over' : issues}');
    live?.dispose();
    final rip = core.startRound(state, seed * 1000 + state.season, _b,
        userClubId: userClubId, choice: TeamChoice(lineup: lineup, tactics: _tactics));
    _rip = rip;
    final f = rip.fixture;
    var awayKit = kitFor(f.awayId, away: true);
    final homeKit = kitFor(f.homeId);
    // Kit clash: the away side wears its colors reversed.
    if (awayKit.body == homeKit.body) awayKit = Kit(awayKit.trim, awayKit.body, awayKit.pattern);
    final info = {
      Side.home: SideInfo(f.homeId, clubById(f.homeId).name, homeKit),
      Side.away: SideInfo(f.awayId, clubById(f.awayId).name, awayKit),
    };
    live = tick == null ? LiveMatchController(rip.live, info: info) : LiveMatchController(rip.live, info: info, baseTick: tick);
    notifyListeners();
  }

  /// Applies the finished live match to the season.
  void finishMatch() {
    final rip = _rip;
    if (rip == null) throw StateError('no match in progress');
    final (next, played) = core.finishRound(rip);
    state = next;
    lastRound = played;
    _rip = null;
    live?.dispose();
    live = null;
    if (!state.isOver) _draft = repairForRound(_draft, squad, state.round, _b);
    notifyListeners();
  }

  /// Starts a friendly against [friend] (a published squad, played by the AI). The season, cash and
  /// player state stay as they are; both squads are fielded fresh.
  void startFriendly(TeamSheet friend, SideInfo friendInfo, {Duration? tick}) {
    if (!canPlay) throw StateError('cannot play: ${isOver ? 'season over' : issues}');
    if (_rip != null) throw StateError('a league match is in progress');
    live?.dispose();
    final user = TeamSheet(lineup, _tactics, {for (final p in squad) p.id: p});
    final match = core.startFriendly(user, friend, Side.home, seed * 1000 + (now() & 0xFFFFFF), _b);
    _rip = null;
    live = LiveMatchController(match,
        friendly: true,
        info: {Side.home: SideInfo(userClubId, userClub.name, kitFor(userClubId)), Side.away: friendInfo},
        baseTick: tick ?? const Duration(milliseconds: 2500));
    notifyListeners();
  }

  /// Drops a friendly match (it never touches the season).
  void finishFriendly() {
    live?.dispose();
    live = null;
    notifyListeners();
  }

  void startNextSeason() {
    if (!isOver) throw StateError('season is not over');
    state = state.nextSeason(seed + state.season, historyClubId: userClubId);
    lastRound = const [];
    _draft = draftFromAuto(squad, _draft.formation, 0, _b);
    notifyListeners();
  }
}

enum ShirtSlot { home, away, homeGk, awayGk }

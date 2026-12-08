import '../model/chips.dart';
import '../model/club.dart';
import '../model/player.dart';
import '../transfer/auction_model.dart';
import '../rng/rng.dart';
import 'club_history.dart';
import 'club_stats.dart';
import 'fixtures.dart';
import 'table.dart';

class SeasonState {
  static const schemaVersion = 4;

  final int season; // 1-based
  final List<Club> clubs;
  final List<List<Fixture>> fixtures;
  final int round; // next round to play (0-based)
  final List<FixtureResult> results;
  final Map<String, int> yellows; // player id -> cards toward the next ban
  final Chips chips; // the user's chips
  final int trainingSessions; // sessions run this season; part of the training seed
  final int cash; // the user's club money
  final AuctionList? auction; // the current auction list; null until first settled
  final List<Player> pendingSignings; // auction wins waiting for a squad place
  final Map<String, PlayerSeasonStats> playerStats; // this season, every player who played
  final ClubHistory? history; // the user club's finished seasons; null until the first ends

  const SeasonState(this.season, this.clubs, this.fixtures, this.round, this.results, this.yellows,
      {this.chips = const Chips(), this.trainingSessions = 0, this.cash = 0, this.auction,
      this.pendingSignings = const [], this.playerStats = const {}, this.history});

  factory SeasonState.start(List<Club> clubs, int seed,
      {int season = 1, Chips chips = const Chips(), int cash = 0, AuctionList? auction,
      List<Player> pendingSignings = const [], ClubHistory? history}) {
    final ids = [for (final c in clubs) c.id];
    Rng(seed).fork('fixtures$season').shuffle(ids);
    return SeasonState(season, clubs, generateFixtures(ids), 0, const [], const {},
        chips: chips, cash: cash, auction: auction, pendingSignings: pendingSignings, history: history);
  }

  SeasonState copyWith(
          {List<Club>? clubs, Chips? chips, int? trainingSessions, int? cash, AuctionList? auction,
          List<Player>? pendingSignings, Map<String, PlayerSeasonStats>? playerStats, ClubHistory? history}) =>
      SeasonState(season, clubs ?? this.clubs, fixtures, round, results, yellows,
          chips: chips ?? this.chips,
          trainingSessions: trainingSessions ?? this.trainingSessions,
          cash: cash ?? this.cash,
          auction: auction ?? this.auction,
          pendingSignings: pendingSignings ?? this.pendingSignings,
          playerStats: playerStats ?? this.playerStats,
          history: history ?? this.history);

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'season': season,
        'round': round,
        'clubs': [for (final c in clubs) c.toJson()],
        'fixtures': [
          for (final r in fixtures) [for (final f in r) f.toJson()]
        ],
        'results': [for (final r in results) r.toJson()],
        'yellows': yellows,
        'chips': chips.toJson(),
        'trainingSessions': trainingSessions,
        'cash': cash,
        if (auction != null) 'auction': auction!.toJson(),
        'pendingSignings': [for (final p in pendingSignings) p.toJson()],
        'playerStats': {for (final e in playerStats.entries) e.key: e.value.toJson()},
        if (history != null) 'history': history!.toJson(),
      };

  /// Reads schema 1 (no chips: zero chips and sessions), 2 (no money: [defaultCash], no
  /// auction, no pending signings), 3 (no player stats, no history) and 4.
  /// Throws [FormatException] on a wrong version or malformed data.
  factory SeasonState.fromJson(Map<String, dynamic> j, {int defaultCash = 0}) {
    final v = j['schemaVersion'];
    if (v != 1 && v != 2 && v != 3 && v != schemaVersion) {
      throw FormatException('season state: unsupported schemaVersion ${j['schemaVersion']}');
    }
    try {
      return SeasonState(
        j['season'] as int,
        [for (final c in j['clubs'] as List) Club.fromJson(c as Map<String, dynamic>)],
        [
          for (final r in j['fixtures'] as List)
            [for (final f in r as List) Fixture.fromJson(f as Map<String, dynamic>)]
        ],
        j['round'] as int,
        [for (final r in j['results'] as List) FixtureResult.fromJson(r as Map<String, dynamic>)],
        (j['yellows'] as Map).cast<String, int>(),
        chips: v == 1 ? const Chips() : Chips.fromJson(j['chips'] as Map<String, dynamic>),
        trainingSessions: v == 1 ? 0 : j['trainingSessions'] as int,
        cash: v is int && v >= 3 ? j['cash'] as int : defaultCash,
        auction: j['auction'] == null ? null : AuctionList.fromJson(j['auction'] as Map<String, dynamic>),
        pendingSignings: [
          for (final p in (j['pendingSignings'] as List?) ?? const []) Player.fromJson(p as Map<String, dynamic>)
        ],
        playerStats: {
          for (final e in ((j['playerStats'] as Map?) ?? const {}).entries)
            e.key as String: PlayerSeasonStats.fromJson(e.value as Map<String, dynamic>)
        },
        history: j['history'] == null ? null : ClubHistory.fromJson(j['history'] as Map<String, dynamic>),
      );
    } on TypeError catch (e) {
      throw FormatException('season state: malformed data ($e)');
    } on ArgumentError catch (e) {
      throw FormatException('season state: malformed data ($e)');
    }
  }

  bool get isOver => round >= fixtures.length;
  List<TableRow> get table => buildTable([for (final c in clubs) c.id], results);

  /// New season: same squads, fresh fixtures, full fitness, no bans or injuries; chips, cash,
  /// auction, pending signings and history carry over. With [historyClubId], that club's finished
  /// season is added to the history and its players' season stats to their career totals.
  SeasonState nextSeason(int seed, {String? historyClubId}) => SeasonState.start([
        for (final c in clubs)
          Club(id: c.id, name: c.name, players: [
            for (final p in c.players) p.copyWith(condition: 100, injuredUntilRound: 0, suspendedRounds: 0)
          ])
      ], seed,
          season: season + 1,
          chips: chips,
          cash: cash,
          auction: auction,
          pendingSignings: pendingSignings,
          history: historyClubId == null ? history : _closeSeason(historyClubId));

  ClubHistory _closeSeason(String clubId) {
    final st = clubSeasonStats(results, clubId);
    final position = table.indexWhere((r) => r.clubId == clubId) + 1;
    final summary = SeasonSummary(season, position, st.won, st.drawn, st.lost, st.gf, st.ga, st.winRun,
        st.unbeatenRun, st.bigWin);
    final old = history != null && history!.clubId == clubId ? history! : ClubHistory(clubId, const [], const {});
    final career = Map.of(old.career);
    for (final p in clubs.firstWhere((c) => c.id == clubId).players) {
      final s = playerStats[p.id];
      if (s == null) continue;
      career[p.id] = CareerEntry(p.name, (career[p.id]?.stats ?? const PlayerSeasonStats()) + s);
    }
    return ClubHistory(clubId, [...old.seasons, summary], career);
  }
}

/// Renames one club; everything else is unchanged.
SeasonState renameClub(SeasonState s, String clubId, String name) => s.copyWith(clubs: [
      for (final c in s.clubs) c.id == clubId ? Club(id: c.id, name: name, players: c.players) : c
    ]);

import '../model/chips.dart';
import '../model/club.dart';
import '../model/player.dart';
import '../transfer/auction_model.dart';
import '../rng/rng.dart';
import 'fixtures.dart';
import 'table.dart';

class SeasonState {
  static const schemaVersion = 3;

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

  const SeasonState(this.season, this.clubs, this.fixtures, this.round, this.results, this.yellows,
      {this.chips = const Chips(), this.trainingSessions = 0, this.cash = 0, this.auction,
      this.pendingSignings = const []});

  factory SeasonState.start(List<Club> clubs, int seed,
      {int season = 1, Chips chips = const Chips(), int cash = 0, AuctionList? auction,
      List<Player> pendingSignings = const []}) {
    final ids = [for (final c in clubs) c.id];
    Rng(seed).fork('fixtures$season').shuffle(ids);
    return SeasonState(season, clubs, generateFixtures(ids), 0, const [], const {},
        chips: chips, cash: cash, auction: auction, pendingSignings: pendingSignings);
  }

  SeasonState copyWith(
          {List<Club>? clubs, Chips? chips, int? trainingSessions, int? cash, AuctionList? auction,
          List<Player>? pendingSignings}) =>
      SeasonState(season, clubs ?? this.clubs, fixtures, round, results, yellows,
          chips: chips ?? this.chips,
          trainingSessions: trainingSessions ?? this.trainingSessions,
          cash: cash ?? this.cash,
          auction: auction ?? this.auction,
          pendingSignings: pendingSignings ?? this.pendingSignings);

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
      };

  /// Reads schema 1 (no chips: zero chips and sessions), 2 (no money: [defaultCash], no
  /// auction, no pending signings) and 3.
  /// Throws [FormatException] on a wrong version or malformed data.
  factory SeasonState.fromJson(Map<String, dynamic> j, {int defaultCash = 0}) {
    final v = j['schemaVersion'];
    if (v != 1 && v != 2 && v != schemaVersion) {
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
        cash: v == schemaVersion ? j['cash'] as int : defaultCash,
        auction: j['auction'] == null ? null : AuctionList.fromJson(j['auction'] as Map<String, dynamic>),
        pendingSignings: [
          for (final p in (j['pendingSignings'] as List?) ?? const []) Player.fromJson(p as Map<String, dynamic>)
        ],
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
  /// auction and pending signings carry over.
  SeasonState nextSeason(int seed) => SeasonState.start([
        for (final c in clubs)
          Club(id: c.id, name: c.name, players: [
            for (final p in c.players) p.copyWith(condition: 100, injuredUntilRound: 0, suspendedRounds: 0)
          ])
      ], seed, season: season + 1, chips: chips, cash: cash, auction: auction, pendingSignings: pendingSignings);
}

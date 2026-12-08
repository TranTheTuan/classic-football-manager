import 'club_stats.dart';

/// The user club's finished season.
class SeasonSummary {
  final int season, position, won, drawn, lost, gf, ga, winRun, unbeatenRun;
  final BigWin? bigWin;
  const SeasonSummary(this.season, this.position, this.won, this.drawn, this.lost, this.gf, this.ga,
      this.winRun, this.unbeatenRun, this.bigWin);

  Map<String, dynamic> toJson() => {
        'season': season, 'position': position, 'won': won, 'drawn': drawn, 'lost': lost,
        'gf': gf, 'ga': ga, 'winRun': winRun, 'unbeatenRun': unbeatenRun,
        if (bigWin != null) 'bigWin': bigWin!.toJson(),
      };
  factory SeasonSummary.fromJson(Map<String, dynamic> j) => SeasonSummary(
      j['season'] as int, j['position'] as int, j['won'] as int, j['drawn'] as int, j['lost'] as int,
      j['gf'] as int, j['ga'] as int, j['winRun'] as int, j['unbeatenRun'] as int,
      j['bigWin'] == null ? null : BigWin.fromJson(j['bigWin'] as Map<String, dynamic>));

  @override
  bool operator ==(Object other) =>
      other is SeasonSummary &&
      season == other.season && position == other.position && won == other.won && drawn == other.drawn &&
      lost == other.lost && gf == other.gf && ga == other.ga && winRun == other.winRun &&
      unbeatenRun == other.unbeatenRun && bigWin == other.bigWin;
  @override
  int get hashCode => Object.hash(season, position, won, drawn, lost, gf, ga, winRun, unbeatenRun, bigWin);
}

/// A player's totals while at the user club; the name is kept after he leaves.
class CareerEntry {
  final String name;
  final PlayerSeasonStats stats;
  const CareerEntry(this.name, this.stats);

  Map<String, dynamic> toJson() => {'name': name, ...stats.toJson()};
  factory CareerEntry.fromJson(Map<String, dynamic> j) =>
      CareerEntry(j['name'] as String, PlayerSeasonStats.fromJson(j));

  @override
  bool operator ==(Object other) => other is CareerEntry && name == other.name && stats == other.stats;
  @override
  int get hashCode => Object.hash(name, stats);
}

class ClubHistory {
  final String clubId;
  final List<SeasonSummary> seasons;
  final Map<String, CareerEntry> career; // player id -> totals
  const ClubHistory(this.clubId, this.seasons, this.career);

  int get leagueTitles => seasons.where((s) => s.position == 1).length;

  Map<String, dynamic> toJson() => {
        'clubId': clubId,
        'seasons': [for (final s in seasons) s.toJson()],
        'career': {for (final e in career.entries) e.key: e.value.toJson()},
      };
  factory ClubHistory.fromJson(Map<String, dynamic> j) => ClubHistory(
        j['clubId'] as String,
        [for (final s in j['seasons'] as List) SeasonSummary.fromJson(s as Map<String, dynamic>)],
        {
          for (final e in (j['career'] as Map).entries)
            e.key as String: CareerEntry.fromJson(e.value as Map<String, dynamic>)
        },
      );

  @override
  bool operator ==(Object other) {
    if (other is! ClubHistory || clubId != other.clubId || seasons.length != other.seasons.length) return false;
    for (var i = 0; i < seasons.length; i++) {
      if (seasons[i] != other.seasons[i]) return false;
    }
    if (career.length != other.career.length) return false;
    for (final e in career.entries) {
      if (other.career[e.key] != e.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(clubId, seasons.length, career.length);
}

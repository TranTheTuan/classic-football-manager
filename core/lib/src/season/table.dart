import 'fixtures.dart';

class FixtureResult {
  final Fixture fixture;
  final int homeGoals, awayGoals;
  const FixtureResult(this.fixture, this.homeGoals, this.awayGoals);

  Map<String, dynamic> toJson() => {'fixture': fixture.toJson(), 'home': homeGoals, 'away': awayGoals};
  factory FixtureResult.fromJson(Map<String, dynamic> j) => FixtureResult(
      Fixture.fromJson(j['fixture'] as Map<String, dynamic>), j['home'] as int, j['away'] as int);
}

class TableRow {
  final String clubId;
  int played = 0, won = 0, drawn = 0, lost = 0, gf = 0, ga = 0;
  TableRow(this.clubId);
  int get gd => gf - ga;
  int get points => 3 * won + drawn;
}

/// Pure fold over results. Order: points, goal difference, goals for, club id.
List<TableRow> buildTable(Iterable<String> clubIds, Iterable<FixtureResult> results) {
  final rows = {for (final id in clubIds) id: TableRow(id)};
  for (final r in results) {
    final h = rows[r.fixture.homeId]!, a = rows[r.fixture.awayId]!;
    h.played++;
    a.played++;
    h.gf += r.homeGoals;
    h.ga += r.awayGoals;
    a.gf += r.awayGoals;
    a.ga += r.homeGoals;
    if (r.homeGoals > r.awayGoals) {
      h.won++;
      a.lost++;
    } else if (r.homeGoals < r.awayGoals) {
      a.won++;
      h.lost++;
    } else {
      h.drawn++;
      a.drawn++;
    }
  }
  return rows.values.toList()
    ..sort((x, y) {
      var c = y.points - x.points;
      if (c == 0) c = y.gd - x.gd;
      if (c == 0) c = y.gf - x.gf;
      return c != 0 ? c : x.clubId.compareTo(y.clubId);
    });
}

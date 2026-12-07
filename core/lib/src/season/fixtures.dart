class Fixture {
  final int round; // 0-based
  final String homeId, awayId;
  const Fixture(this.round, this.homeId, this.awayId);

  Map<String, dynamic> toJson() => {'round': round, 'home': homeId, 'away': awayId};
  factory Fixture.fromJson(Map<String, dynamic> j) =>
      Fixture(j['round'] as int, j['home'] as String, j['away'] as String);
}

/// Double round-robin (circle method with alternating orientation): n-1 rounds,
/// then the reverse leg in reverse round order. No club has more than two home
/// or away matches in a row (checked in tests for n = 16). [ids] order decides
/// the schedule.
List<List<Fixture>> generateFixtures(List<String> ids) {
  assert(ids.length.isEven && ids.length >= 2);
  final n = ids.length, m = n - 1;
  final first = <List<(String, String)>>[];
  for (var r = 0; r < m; r++) {
    final pairs = <(String, String)>[];
    for (var i = 1; i < n ~/ 2; i++) {
      final a = ids[(r + i) % m], b = ids[(r - i + m) % m];
      pairs.add(i.isEven ? (a, b) : (b, a));
    }
    pairs.add(r.isEven ? (ids[r], ids[n - 1]) : (ids[n - 1], ids[r]));
    first.add(pairs);
  }
  final all = [
    ...first,
    for (final r in first.reversed) [for (final (h, a) in r) (a, h)],
  ];
  return [
    for (var r = 0; r < all.length; r++) [for (final (h, a) in all[r]) Fixture(r, h, a)]
  ];
}

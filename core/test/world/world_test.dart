import 'dart:convert';
import 'dart:io';

import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());

void main() {
  final b = Balance.fromJson(j('balance.json'));
  final names = NamePools.fromJson(j('names.json'));
  final deny = (jsonDecode(File('../data/name-denylist.json').readAsStringSync()) as List).cast<String>().toSet();

  int avg(Club c) =>
      c.players.fold<int>(0, (a, p) => a + p.attributes.overall(p.primary, b)) ~/ c.players.length;

  void check(World w) {
    expect(w.clubs.length, 16);
    expect(w.clubs.map((c) => c.name).toSet().length, 16);
    final ids = <String>{};
    for (final c in w.clubs) {
      expect(c.players.length, 25);
      for (final pos in Position.values) {
        expect(c.players.where((p) => p.primary == pos).length,
            {Position.gk: 3, Position.def: 8, Position.mid: 8, Position.fwd: 6}[pos]);
      }
      for (final p in c.players) {
        expect(ids.add(p.id), isTrue, reason: 'dup id ${p.id}');
        expect(p.age, inInclusiveRange(17, 36));
        expect(p.attributes.values.every((v) => v >= 1 && v <= 99), isTrue);
        expect(p.value, greaterThanOrEqualTo(0));
        expect(deny.contains(p.name), isFalse);
      }
      expect(c.players.map((p) => p.name).toSet().length, 25);
    }
    final a = w.clubs.map(avg).toList()..sort();
    expect(a.last - a.first, greaterThanOrEqualTo(8));
  }

  test('200 seeds produce valid worlds', () {
    for (var s = 1; s <= 200; s++) {
      check(generateWorld(s, b, names));
    }
  });
  test('deterministic; different seed differs', () {
    expect(generateWorld(5, b, names), generateWorld(5, b, names));
    expect(generateWorld(5, b, names), isNot(generateWorld(6, b, names)));
  });
  test('name pools large enough and denylist-free', () {
    expect(names.cultures.fold<int>(0, (a, c) => a + c.first.length), greaterThanOrEqualTo(200));
    expect(names.cultures.fold<int>(0, (a, c) => a + c.last.length), greaterThanOrEqualTo(200));
    for (final c in names.cultures) {
      for (final f in c.first) {
        for (final l in c.last) {
          expect(deny.contains('$f $l'), isFalse);
        }
      }
    }
  });
  test('lib has no dart:math or dart:io', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      final s = f.readAsStringSync();
      expect(s.contains("dart:math"), isFalse, reason: f.path);
      expect(s.contains("dart:io"), isFalse, reason: f.path);
    }
  });
}

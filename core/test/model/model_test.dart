import 'dart:convert';
import 'dart:io';

import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

Balance loadBalance() =>
    Balance.fromJson(jsonDecode(File('../data/balance.json').readAsStringSync()));

const attrs = Attributes(
    pace: 50, passing: 50, shooting: 50, tackling: 50,
    positioning: 50, goalkeeping: 50, stamina: 50);

Player p(String id, Position pos, {int injured = 0, int susp = 0}) => Player(
    id: id, name: id, age: 25, primary: pos, attributes: attrs,
    injuredUntilRound: injured, suspendedRounds: susp,
    wage: 1, contractEndSeason: 1, value: 1);

void main() {
  final squad = [
    p('g', Position.gk),
    for (var i = 0; i < 14; i++) p('o$i', Position.mid),
  ];
  List<String> xi() => ['g', for (var i = 0; i < 10; i++) 'o$i'];
  Lineup lu(List<String> s, [List<String> b = const []]) => Lineup(Formation.f442, s, b);
  Set<LineupIssueKind> kinds(Lineup l, [List<Player>? sq, int round = 5]) =>
      l.validate(sq ?? squad, round).map((i) => i.kind).toSet();

  group('Lineup.validate', () {
    test('valid', () => expect(kinds(lu(xi(), ['o10'])), isEmpty));
    test('wrongCount', () => expect(kinds(lu(xi().sublist(1))), contains(LineupIssueKind.wrongCount)));
    test('duplicate', () => expect(kinds(lu([...xi().sublist(0, 10), 'o0'])), contains(LineupIssueKind.duplicate)));
    test('unknown', () => expect(kinds(lu([...xi().sublist(0, 10), 'zzz'])), contains(LineupIssueKind.unknownPlayer)));
    test('injured', () {
      final sq = [...squad]..[1] = p('o0', Position.mid, injured: 9);
      expect(kinds(lu(xi()), sq), contains(LineupIssueKind.injured));
      expect(kinds(lu(xi()), sq, 9), isEmpty);
    });
    test('suspended', () {
      final sq = [...squad]..[1] = p('o0', Position.mid, susp: 1);
      expect(kinds(lu(xi()), sq), contains(LineupIssueKind.suspended));
    });
    test('noGoalkeeper', () => expect(kinds(lu(['o10', for (var i = 0; i < 10; i++) 'o$i'])), contains(LineupIssueKind.noGoalkeeper)));
    test('benchTooLarge', () => expect(kinds(lu(xi(), [for (var i = 10; i < 14; i++) 'o$i', 'a', 'b', 'c', 'd'])), contains(LineupIssueKind.benchTooLarge)));
  });

  group('Balance', () {
    test('loads', () => expect(loadBalance().overallWeights.length, 4));
    test('rejects bad version', () => expect(() => Balance.fromJson({'schemaVersion': 9}), throwsFormatException));
    test('rejects missing weights', () => expect(() => Balance.fromJson({'schemaVersion': 1}), throwsFormatException));
    test('rejects negative / bad sum', () {
      final j = jsonDecode(File('../data/balance.json').readAsStringSync()) as Map<String, dynamic>;
      (j['overallWeights'] as Map)['gk'] = [0, 5, 0, 0, 10, 80, 6];
      expect(() => Balance.fromJson(j), throwsFormatException);
      (j['overallWeights'] as Map)['gk'] = [-1, 5, 0, 0, 10, 80, 6];
      expect(() => Balance.fromJson(j), throwsFormatException);
    });
    test('integer path rejects missing', () => expect(() => loadBalance().integer('nope.x'), throwsFormatException));
  });

  test('Player JSON round trip, with and without secondary', () {
    final a = p('a', Position.mid, injured: 3);
    expect(Player.fromJson(a.toJson()), a);
    final c = Player(
        id: 'c', name: 'c', age: 30, primary: Position.def, secondary: Position.mid, attributes: attrs,
        wage: 2, contractEndSeason: 3, value: 4);
    expect(Player.fromJson(c.toJson()), c);
  });

  test('formations have 11 slots, 1 GK', () {
    for (final f in Formation.presets) {
      expect(f.slots.length, 11);
      expect(f.slots.where((s) => s.position == Position.gk).length, 1);
    }
  });

  test('overall uses position weights', () {
    final b = loadBalance();
    expect(attrs.overall(Position.fwd, b), 50);
    const gkAttrs = Attributes(pace: 1, passing: 1, shooting: 1, tackling: 1, positioning: 1, goalkeeping: 99, stamina: 1);
    expect(gkAttrs.overall(Position.gk, b) > 75, isTrue);
  });
}

import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import '../match/helpers.dart';

void main() {
  final b = loadBalance();
  final cat = TrainingCatalogue.fromJson(loadJson('training.json'));
  final start = SeasonState.start(generateWorld(3, b, loadNames()).clubs, 3);
  final club = start.clubs.first;
  final ids = [for (final p in club.players.take(5)) p.id];

  Player find(SeasonState s, String id) => s.clubs.expand((c) => c.players).firstWhere((p) => p.id == id);
  int total(Player p) => p.attributes.values.fold(0, (a, v) => a + v);
  SeasonState with_(SeasonState s, Player p) => s.copyWith(clubs: replacePlayer(s.clubs, p));

  test('shipped catalogue: 12 exercises, 4 per category', () {
    expect(cat.exercises.length, 12);
    for (final c in ExerciseCategory.values) {
      expect(cat.inCategory(c).length, 4);
    }
  });

  test('catalogue rejects bad data', () {
    Map<String, dynamic> one(Map<String, dynamic> e) => {'schemaVersion': 1, 'exercises': [e]};
    final ok = {'id': 'a', 'name': 'A', 'category': 'attack', 'skills': ['pace'], 'intensity': 'easy'};
    expect(TrainingCatalogue.fromJson(one(ok)).exercises.single.id, 'a');
    expect(() => TrainingCatalogue.fromJson(one({...ok, 'skills': ['speed']})), throwsFormatException);
    expect(() => TrainingCatalogue.fromJson(one({...ok, 'intensity': 'brutal'})), throwsFormatException);
    expect(() => TrainingCatalogue.fromJson({'schemaVersion': 1, 'exercises': [ok, ok]}), throwsFormatException);
    expect(() => TrainingCatalogue.fromJson({'schemaVersion': 9, 'exercises': []}), throwsFormatException);
  });

  test('cost is the sum of intensity costs (1/2/3/4)', () {
    expect(sessionCost([for (final id in ['crossing', 'pass-move', 'finishing', 'counter']) cat.byId(id)!], b), 10);
  });

  test('very hard exercises always gain; condition drops by the cost', () {
    final p = club.players.first;
    final s0 = with_(start, p.copyWith(condition: 50));
    final (s, rep) = train(s0, club.id, [p.id], ['counter', 'pressing', 'sprints'], cat, 1, b);
    expect(total(find(s, p.id)) - total(p), 3);
    expect(find(s, p.id).condition, 38);
    expect(rep.players.single.gains.values.fold(0, (a, v) => a + v), 3);
    expect(s.trainingSessions, 1);
  });

  test('skips injured and too tired players; condition floor exact', () {
    final a = club.players[0], c = club.players[1], d = club.players[2];
    var s0 = with_(start, a.copyWith(injuredUntilRound: 5));
    s0 = with_(s0, c.copyWith(condition: 3));
    s0 = with_(s0, d.copyWith(condition: 4));
    final (s, rep) = train(s0, club.id, [a.id, c.id, d.id], ['counter'], cat, 1, b);
    expect([for (final r in rep.players) r.skipped], [SkipReason.injured, SkipReason.tooTired, null]);
    expect(find(s, c.id), find(s0, c.id));
    expect(find(s, d.id).condition, 0);
  });

  test('all skipped: state and session counter unchanged', () {
    final a = club.players[0];
    final s0 = with_(start, a.copyWith(condition: 0));
    final (s, rep) = train(s0, club.id, [a.id], ['crossing'], cat, 1, b);
    expect(identical(s, s0), isTrue);
    expect(rep.anyTrained, isFalse);
  });

  test('skills cap at 99', () {
    final p = club.players.first;
    final maxed = Attributes.fromJson({for (final n in Balance.attributeNames) n: 99});
    final s0 = with_(start, p.copyWith(attributes: maxed));
    final (s, rep) = train(s0, club.id, [p.id], ['counter', 'pressing'], cat, 1, b);
    expect(find(s, p.id).attributes, maxed);
    expect(rep.players.single.gains, isEmpty);
  });

  test('deterministic per seed and session counter; gains only on exercise skills', () {
    final ex = ['pass-move', 'finishing', 'crossing', 'tackling', 'long-run', 'small-sided'];
    String sig(SeasonState s) => [for (final id in ids) find(s, id).attributes.values].toString();
    final a = train(start, club.id, ids, ex, cat, 5, b).$1, a2 = train(start, club.id, ids, ex, cat, 5, b).$1;
    expect(sig(a), sig(a2));
    final next = train(a, club.id, ids, ex, cat, 5, b).$1;
    final again = train(a.copyWith(trainingSessions: 0), club.id, ids, ex, cat, 5, b).$1;
    expect(sig(next) == sig(again), isFalse, reason: 'session counter must change the draws');
    final allowed = {for (final id in ex) ...cat.byId(id)!.skills};
    final rep = train(start, club.id, ids, ex, cat, 5, b).$2;
    expect(rep.players.expand((p) => p.gains.keys).every(allowed.contains), isTrue);
  });

  test('rejects bad sessions', () {
    final p = club.players.first.id;
    expect(() => train(start, club.id, [], ['crossing'], cat, 1, b), throwsArgumentError);
    expect(() => train(start, club.id, [p], [], cat, 1, b), throwsArgumentError);
    expect(() => train(start, club.id, [p], ['crossing', 'crossing'], cat, 1, b), throwsArgumentError);
    expect(() => train(start, club.id, [p], [for (final e in cat.exercises.take(7)) e.id], cat, 1, b),
        throwsArgumentError);
    expect(() => train(start, club.id, [p], ['nope'], cat, 1, b), throwsArgumentError);
    expect(() => train(start, club.id, [start.clubs.last.players.first.id], ['crossing'], cat, 1, b),
        throwsArgumentError);
  });
}

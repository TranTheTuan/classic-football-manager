import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

void main() {
  test('golden sequence', () {
    final r = Rng(12345);
    final got = [for (var i = 0; i < 20; i++) r.next()];
    expect(got, golden);
  });
  test('same seed same stream, different seed differs', () {
    final a = Rng(7), b = Rng(7), c = Rng(8);
    expect(a.next(), b.next());
    expect(Rng(7).next(), isNot(c.next()));
  });
  test('nextInt in bounds and covers range', () {
    final r = Rng(3);
    final seen = <int>{};
    for (var i = 0; i < 2000; i++) {
      final v = r.nextInt(10);
      expect(v, inInclusiveRange(0, 9));
      seen.add(v);
    }
    expect(seen.length, 10);
  });
  test('seed 0 is usable', () => expect(Rng(0).next(), isNonZero));
  test('chance extremes', () {
    final r = Rng(5);
    expect(List.generate(200, (_) => r.chance(0)).any((x) => x), isFalse);
    expect(List.generate(200, (_) => r.chance(1000)).every((x) => x), isTrue);
  });
  test('shuffle is a permutation', () {
    final l = List.generate(30, (i) => i);
    Rng(9).shuffle(l);
    expect(l.toSet().length, 30);
    expect(l, isNot(List.generate(30, (i) => i)));
  });
  test('fork is independent, deterministic and does not advance parent', () {
    final a = Rng(4), b = Rng(4);
    final f1 = a.fork('x'), f2 = a.fork('x'), f3 = a.fork('y');
    expect(f1.next(), f2.next());
    expect(Rng(4).fork('x').next(), isNot(f3.next()));
    expect(a.next(), b.next());
  });
}

const golden = <int>[610463809, 926368756, 914105936, 3833175659, 556147601, 1339709019, 2805444275, 249372579, 135008215, 3072577196, 271782711, 955025853, 2461325136, 59030687, 385205268, 1620408015, 131255497, 2536750700, 4281830515, 3649343183];

import 'balance.dart';
import 'position.dart';

/// Skill ratings, each 1-99.
class Attributes {
  final int pace, passing, shooting, tackling, positioning, goalkeeping, stamina;

  const Attributes({
    required this.pace,
    required this.passing,
    required this.shooting,
    required this.tackling,
    required this.positioning,
    required this.goalkeeping,
    required this.stamina,
  });

  Map<String, dynamic> toJson() => {
        for (var i = 0; i < Balance.attributeNames.length; i++) Balance.attributeNames[i]: values[i],
      };

  factory Attributes.fromJson(Map<String, dynamic> j) => Attributes(
        pace: j['pace'] as int, passing: j['passing'] as int, shooting: j['shooting'] as int,
        tackling: j['tackling'] as int, positioning: j['positioning'] as int,
        goalkeeping: j['goalkeeping'] as int, stamina: j['stamina'] as int,
      );

  /// Value of the attribute called [name] (one of [Balance.attributeNames]).
  int byName(String name) => values[_index(name)];

  /// Copy with the attribute called [name] set to [value].
  Attributes withValue(String name, int value) {
    final v = values..[_index(name)] = value;
    return Attributes(
        pace: v[0], passing: v[1], shooting: v[2], tackling: v[3], positioning: v[4], goalkeeping: v[5], stamina: v[6]);
  }

  static int _index(String name) {
    final i = Balance.attributeNames.indexOf(name);
    if (i < 0) throw ArgumentError('unknown attribute: $name');
    return i;
  }

  /// Order matches [Balance.attributeNames].
  List<int> get values =>
      [pace, passing, shooting, tackling, positioning, goalkeeping, stamina];

  /// Weighted mean (integer) using the position's weights from balance.
  int overall(Position p, Balance b) {
    final w = b.overallWeights[p]!;
    var sum = 0;
    final v = values;
    for (var i = 0; i < v.length; i++) {
      sum += v[i] * w[i];
    }
    return sum ~/ 100;
  }

  @override
  bool operator ==(Object other) =>
      other is Attributes && _eq(values, other.values);
  @override
  int get hashCode => Object.hashAll(values);
}

bool _eq(List<int> a, List<int> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The three things a chip can fix on a player.
enum CareAction { injury, morale, condition }

/// Chip counts per [CareAction]. Immutable.
class Chips {
  final int injury, morale, condition;
  const Chips({this.injury = 0, this.morale = 0, this.condition = 0});
  const Chips.all(int n) : this(injury: n, morale: n, condition: n);

  int of(CareAction a) => switch (a) {
        CareAction.injury => injury,
        CareAction.morale => morale,
        CareAction.condition => condition,
      };

  /// Adds [n] (may be negative) to [a]'s count.
  Chips add(CareAction a, int n) => Chips(
        injury: injury + (a == CareAction.injury ? n : 0),
        morale: morale + (a == CareAction.morale ? n : 0),
        condition: condition + (a == CareAction.condition ? n : 0),
      );

  Map<String, dynamic> toJson() => {'injury': injury, 'morale': morale, 'condition': condition};

  factory Chips.fromJson(Map<String, dynamic> j) =>
      Chips(injury: j['injury'] as int, morale: j['morale'] as int, condition: j['condition'] as int);

  @override
  bool operator ==(Object other) =>
      other is Chips && other.injury == injury && other.morale == morale && other.condition == condition;
  @override
  int get hashCode => Object.hash(injury, morale, condition);
}

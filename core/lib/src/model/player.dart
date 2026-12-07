import 'attributes.dart';
import 'position.dart';

class Player {
  final String id, name;
  final int age;
  final Position primary;
  final Position? secondary;
  final Attributes attributes;
  final int condition; // 0-100
  final int morale; // 0-100
  final int injuredUntilRound; // injured while round < this
  final int suspendedRounds; // remaining matches banned
  final int wage, contractEndSeason, value;

  const Player({
    required this.id,
    required this.name,
    required this.age,
    required this.primary,
    this.secondary,
    required this.attributes,
    this.condition = 100,
    this.morale = 70,
    this.injuredUntilRound = 0,
    this.suspendedRounds = 0,
    required this.wage,
    required this.contractEndSeason,
    required this.value,
  });

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'age': age, 'primary': primary.name, 'secondary': secondary?.name,
        'attributes': attributes.toJson(), 'condition': condition, 'morale': morale,
        'injuredUntilRound': injuredUntilRound, 'suspendedRounds': suspendedRounds,
        'wage': wage, 'contractEndSeason': contractEndSeason, 'value': value,
      };

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        id: j['id'] as String, name: j['name'] as String, age: j['age'] as int,
        primary: Position.values.byName(j['primary'] as String),
        secondary: j['secondary'] == null ? null : Position.values.byName(j['secondary'] as String),
        attributes: Attributes.fromJson(j['attributes'] as Map<String, dynamic>),
        condition: j['condition'] as int, morale: j['morale'] as int,
        injuredUntilRound: j['injuredUntilRound'] as int, suspendedRounds: j['suspendedRounds'] as int,
        wage: j['wage'] as int, contractEndSeason: j['contractEndSeason'] as int, value: j['value'] as int,
      );

  bool isInjured(int round) => round < injuredUntilRound;
  bool get isSuspended => suspendedRounds > 0;
  bool isAvailable(int round) => !isInjured(round) && !isSuspended;

  Player copyWith({
    int? age,
    Attributes? attributes,
    int? condition,
    int? morale,
    int? injuredUntilRound,
    int? suspendedRounds,
  }) =>
      Player(
        id: id,
        name: name,
        age: age ?? this.age,
        primary: primary,
        secondary: secondary,
        attributes: attributes ?? this.attributes,
        condition: condition ?? this.condition,
        morale: morale ?? this.morale,
        injuredUntilRound: injuredUntilRound ?? this.injuredUntilRound,
        suspendedRounds: suspendedRounds ?? this.suspendedRounds,
        wage: wage,
        contractEndSeason: contractEndSeason,
        value: value,
      );

  List<Object?> get _f => [
        id, name, age, primary, secondary, attributes, condition, morale,
        injuredUntilRound, suspendedRounds, wage, contractEndSeason, value,
      ];
  @override
  bool operator ==(Object other) {
    if (other is! Player) return false;
    final a = _f, b = other._f;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_f);
}

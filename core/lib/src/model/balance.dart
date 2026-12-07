import 'position.dart';

/// Immutable, validated game constants (from data/balance.json).
/// Loading the file is the caller's job.
class Balance {
  static const schemaVersion = 1;
  static const attributeNames = [
    'pace', 'passing', 'shooting', 'tackling', 'positioning', 'goalkeeping', 'stamina',
  ];

  /// Dotted paths that must exist as non-negative ints. Additive across versions.
  static const requiredInts = <String>[
    'gen.gk', 'gen.def', 'gen.mid', 'gen.fwd', 'gen.ageMin', 'gen.ageMax', 'gen.ageCenter',
    'gen.clubBaseMax', 'gen.clubBaseMin', 'gen.playerSpread', 'gen.valueK',
    'gen.wageDivisor', 'gen.contractMaxYears', 'gen.startSeason',
    'care.startChips', 'care.refillChips', 'care.injuryChipCost', 'care.moraleChipCost',
    'care.conditionChipCost', 'care.conditionChipGain', 'care.moraleBadBelow', 'care.moraleHighFrom',
    'care.moraleBad', 'care.moraleAverage', 'care.moraleHigh', 'care.moraleDropRatingBelow',
    'training.maxExercises', 'training.skillCap',
    'finance.startCash', 'finance.winPrize', 'finance.drawPrize', 'finance.lossPrize',
    'auction.listSize', 'auction.listSeconds', 'auction.extendSeconds', 'auction.startPerMille',
    'auction.stepPerMille', 'auction.aiBidPerMille', 'auction.aiMinBidders', 'auction.aiMaxBidders',
    'auction.aiMaxMin', 'auction.aiMaxMax',
    'squad.maxPlayers', 'squad.minPlayers',
  ];

  /// Dotted paths that must be int lists with one entry per training intensity.
  static const intensityLists = <String>['training.cost', 'training.gainPerMille'];

  final Map<String, dynamic> _raw;
  final Map<Position, List<int>> overallWeights;

  Balance._(this._raw, this.overallWeights);

  factory Balance.fromJson(Map<String, dynamic> json) {
    if (json['schemaVersion'] != schemaVersion) {
      throw FormatException('balance: schemaVersion must be $schemaVersion, got ${json['schemaVersion']}');
    }
    final b = Balance._(json, _weights(json));
    for (final path in requiredInts) {
      b.integer(path); // throws when missing or negative
    }
    for (final path in intensityLists) {
      if (b.ints(path).length != 4) throw FormatException('balance: "$path" needs 4 entries (easy..veryHard)');
    }
    return b;
  }

  /// Non-negative int at a dotted path, e.g. `match.baseChance`.
  int integer(String path) {
    Object? v = _raw;
    for (final k in path.split('.')) {
      v = v is Map ? v[k] : null;
    }
    if (v is! int || v < 0) {
      throw FormatException('balance: "$path" must be a non-negative integer, got $v');
    }
    return v;
  }

  /// Raw list of ints at a dotted path (for curves/pools).
  List<int> ints(String path) {
    Object? v = _raw;
    for (final k in path.split('.')) {
      v = v is Map ? v[k] : null;
    }
    if (v is! List || v.any((e) => e is! int || e < 0)) {
      throw FormatException('balance: "$path" must be a list of non-negative integers');
    }
    return v.cast<int>();
  }

  static Map<Position, List<int>> _weights(Map<String, dynamic> json) {
    final w = json['overallWeights'];
    if (w is! Map) throw const FormatException('balance: "overallWeights" missing');
    final out = <Position, List<int>>{};
    for (final p in Position.values) {
      final l = w[p.name];
      if (l is! List || l.length != attributeNames.length || l.any((e) => e is! int || e < 0)) {
        throw FormatException('balance: overallWeights.${p.name} needs ${attributeNames.length} non-negative ints');
      }
      if (l.fold<int>(0, (a, e) => a + (e as int)) != 100) {
        throw FormatException('balance: overallWeights.${p.name} must sum to 100');
      }
      out[p] = l.cast<int>();
    }
    return out;
  }
}

enum Mentality { ultraDefensive, defensive, balanced, attacking, ultraAttacking }

enum Level { low, medium, high }

/// pressing, defensive line, tempo, width all use [Level].
class Tactics {
  final Mentality mentality;
  final Level pressing, line, tempo, width;
  const Tactics({
    this.mentality = Mentality.balanced,
    this.pressing = Level.medium,
    this.line = Level.medium,
    this.tempo = Level.medium,
    this.width = Level.medium,
  });

  Map<String, dynamic> toJson() => {
        'mentality': mentality.name, 'pressing': pressing.name, 'line': line.name,
        'tempo': tempo.name, 'width': width.name,
      };

  /// Throws [ArgumentError] on an unknown enum name.
  factory Tactics.fromJson(Map<String, dynamic> j) => Tactics(
        mentality: Mentality.values.byName(j['mentality'] as String),
        pressing: Level.values.byName(j['pressing'] as String),
        line: Level.values.byName(j['line'] as String),
        tempo: Level.values.byName(j['tempo'] as String),
        width: Level.values.byName(j['width'] as String),
      );

  @override
  bool operator ==(Object other) =>
      other is Tactics &&
      mentality == other.mentality &&
      pressing == other.pressing &&
      line == other.line &&
      tempo == other.tempo &&
      width == other.width;
  @override
  int get hashCode => Object.hash(mentality, pressing, line, tempo, width);
}

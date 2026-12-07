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

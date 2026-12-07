import '../model/balance.dart';

/// Order matches `training.cost` and `training.gainPerMille` in balance.
enum Intensity { easy, medium, hard, veryHard }

enum ExerciseCategory { attack, defence, physical }

class Exercise {
  final String id, name;
  final ExerciseCategory category;
  final List<String> skills; // attribute names, see Balance.attributeNames
  final Intensity intensity;
  const Exercise(this.id, this.name, this.category, this.skills, this.intensity);

  int cost(Balance b) => b.ints('training.cost')[intensity.index];
  int gainPerMille(Balance b) => b.ints('training.gainPerMille')[intensity.index];
}

/// The exercises from data/training.json. Loading the file is the caller's job.
class TrainingCatalogue {
  static const schemaVersion = 1;
  final List<Exercise> exercises;
  const TrainingCatalogue(this.exercises);
  static const empty = TrainingCatalogue([]);

  /// Throws [FormatException] on a wrong version, unknown names or duplicate ids.
  factory TrainingCatalogue.fromJson(Map<String, dynamic> j) {
    if (j['schemaVersion'] != schemaVersion) {
      throw FormatException('training: schemaVersion must be $schemaVersion, got ${j['schemaVersion']}');
    }
    final out = <Exercise>[], ids = <String>{};
    try {
      for (final e in j['exercises'] as List) {
        final m = e as Map<String, dynamic>;
        final id = m['id'] as String;
        if (!ids.add(id)) throw FormatException('training: duplicate exercise id $id');
        final skills = (m['skills'] as List).cast<String>();
        if (skills.isEmpty || skills.any((s) => !Balance.attributeNames.contains(s))) {
          throw FormatException('training: $id has unknown or no skills $skills');
        }
        out.add(Exercise(id, m['name'] as String, ExerciseCategory.values.byName(m['category'] as String),
            List.unmodifiable(skills), Intensity.values.byName(m['intensity'] as String)));
      }
    } on TypeError catch (e) {
      throw FormatException('training: malformed data ($e)');
    } on ArgumentError catch (e) {
      throw FormatException('training: malformed data ($e)');
    }
    return TrainingCatalogue(List.unmodifiable(out));
  }

  Exercise? byId(String id) {
    for (final e in exercises) {
      if (e.id == id) return e;
    }
    return null;
  }

  List<Exercise> inCategory(ExerciseCategory c) => [for (final e in exercises) if (e.category == c) e];
}

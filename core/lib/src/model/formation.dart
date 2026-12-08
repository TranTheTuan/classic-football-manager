import 'position.dart';

class Slot {
  final Position position;
  final int x, y; // 0-100 pitch hint, y=0 own goal
  const Slot(this.position, this.x, this.y);
}

class Formation {
  final String name;
  final List<Slot> slots; // exactly 11
  const Formation(this.name, this.slots);

  static const gk = Slot(Position.gk, 50, 5);

  static const f442 = Formation('4-4-2', [
    gk,
    Slot(Position.def, 15, 25), Slot(Position.def, 38, 22),
    Slot(Position.def, 62, 22), Slot(Position.def, 85, 25),
    Slot(Position.mid, 15, 50), Slot(Position.mid, 38, 48),
    Slot(Position.mid, 62, 48), Slot(Position.mid, 85, 50),
    Slot(Position.fwd, 38, 80), Slot(Position.fwd, 62, 80),
  ]);
  static const f433 = Formation('4-3-3', [
    gk,
    Slot(Position.def, 15, 25), Slot(Position.def, 38, 22),
    Slot(Position.def, 62, 22), Slot(Position.def, 85, 25),
    Slot(Position.mid, 30, 48), Slot(Position.mid, 50, 45),
    Slot(Position.mid, 70, 48),
    Slot(Position.fwd, 18, 78), Slot(Position.fwd, 50, 85),
    Slot(Position.fwd, 82, 78),
  ]);
  static const f352 = Formation('3-5-2', [
    gk,
    Slot(Position.def, 25, 22), Slot(Position.def, 50, 20),
    Slot(Position.def, 75, 22),
    Slot(Position.mid, 10, 50), Slot(Position.mid, 32, 45),
    Slot(Position.mid, 50, 42), Slot(Position.mid, 68, 45),
    Slot(Position.mid, 90, 50),
    Slot(Position.fwd, 38, 80), Slot(Position.fwd, 62, 80),
  ]);
  static const f4231 = Formation('4-2-3-1', [
    gk,
    Slot(Position.def, 15, 25), Slot(Position.def, 38, 22),
    Slot(Position.def, 62, 22), Slot(Position.def, 85, 25),
    Slot(Position.mid, 38, 40), Slot(Position.mid, 62, 40),
    Slot(Position.mid, 20, 62), Slot(Position.mid, 50, 62),
    Slot(Position.mid, 80, 62),
    Slot(Position.fwd, 50, 85),
  ]);

  static const presets = [f442, f433, f352, f4231];

  /// The preset called [name]; throws [FormatException] when there is none.
  static Formation byName(String name) =>
      presets.firstWhere((f) => f.name == name, orElse: () => throw FormatException('unknown formation $name'));
}

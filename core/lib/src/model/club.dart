import 'player.dart';

class Club {
  final String id, name;
  final List<Player> players;
  const Club({required this.id, required this.name, required this.players});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'players': [for (final p in players) p.toJson()]};

  factory Club.fromJson(Map<String, dynamic> j) => Club(
        id: j['id'] as String,
        name: j['name'] as String,
        players: [for (final p in j['players'] as List) Player.fromJson(p as Map<String, dynamic>)],
      );

  @override
  bool operator ==(Object other) =>
      other is Club && id == other.id && name == other.name && _listEq(players, other.players);
  @override
  int get hashCode => Object.hash(id, name, Object.hashAll(players));
}

bool _listEq(List a, List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

import '../game/game_controller.dart';
import '../ui/star_rating.dart';
import 'match_snapshot.dart';

/// Bump when a field changes meaning; readers ignore fields they do not know.
const profileVersion = 1;

/// The club as friends see it: what the comparison popup shows. Pure; a null value means the game
/// does not track it yet.
Map<String, dynamic> buildProfileSnapshot(GameController g) {
  final club = g.userClub;
  final b = g.data.balance;
  final byId = {for (final p in g.squad) p.id: p};
  final xi = [for (final id in g.starters) byId[id]!];
  final strength = g.ownStrength;
  final history = g.state.history?.clubId == g.userClubId ? g.state.history : null;
  final last = history == null || history.seasons.isEmpty ? null : history.seasons.last;
  final ageSum = g.squad.fold<int>(0, (a, p) => a + p.age);
  return {
    'profileVersion': profileVersion,
    'match': buildMatchSnapshot(g),
    'coach': {'name': g.coachProfile.name, 'country': g.coachProfile.country},
    'club': {
      'id': club.id, // seeds the generated kit and crest, which are store item 0
      'name': club.name,
      'country': g.clubProfile.country,
      'city': g.clubProfile.city,
      'foundedMs': g.createdMs,
      'stadium': '${club.name} Stadium',
      'capacity': null,
      'fanClub': g.clubProfile.fanClub,
      'crest': g.clubProfile.crest,
      'homeShirt': g.clubProfile.homeShirt,
      'awayShirt': g.clubProfile.awayShirt,
      'homeGk': g.clubProfile.homeGk,
      'awayGk': g.clubProfile.awayGk,
    },
    'cash': g.cash,
    'squadValue': g.squad.fold<int>(0, (a, p) => a + p.value),
    'strength': strength,
    'stars': starsFor(strength),
    'form': g.lastFive,
    'averageAge': g.squad.isEmpty ? null : (ageSum * 10 / g.squad.length).round() / 10,
    'season': g.season,
    'position': g.position,
    'lastSeason': last == null ? null : {'season': last.season, 'position': last.position},
    'titles': history?.seasons.where((s) => s.position == 1).length ?? 0,
    'formation': g.formation.name,
    'xi': [
      for (var i = 0; i < xi.length; i++)
        {
          'slot': i,
          'x': g.formation.slots[i].x,
          'y': g.formation.slots[i].y,
          'name': xi[i].name,
          'pos': xi[i].primary.name,
          'pos2': xi[i].secondary?.name,
          'age': xi[i].age,
          'quality': xi[i].attributes.overall(xi[i].primary, b),
        },
    ],
  };
}

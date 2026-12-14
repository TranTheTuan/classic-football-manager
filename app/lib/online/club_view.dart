import 'package:cfm_core/cfm_core.dart';

import '../ui/club_kit.dart';
import '../ui/kit_store_catalog.dart';

class XiPlayer {
  final String name, pos;
  final String? pos2;
  final int age, quality, x, y;
  const XiPlayer(this.name, this.pos, this.pos2, this.age, this.quality, this.x, this.y);

  Position get position => Position.values.asNameMap()[pos] ?? Position.mid;

  /// A player from a live match, in a slot of the formation (bench players use x = y = 0).
  factory XiPlayer.live(Player p, Position slotPos, Balance b, {int x = 0, int y = 0}) =>
      XiPlayer(p.name, slotPos.name, p.secondary?.name, p.age, p.attributes.overall(p.primary, b), x, y);
}

/// A published snapshot (`buildProfileSnapshot`) read safely: a field this app version does not know
/// or the sender has not published is null. [seed] stands in for the club id when the snapshot has none.
class ClubView {
  final Map<String, dynamic> _s;
  final String seed;
  ClubView(Map<String, dynamic>? snapshot, {required this.seed}) : _s = snapshot ?? const {};

  bool get published => _s.isNotEmpty;
  Map<String, dynamic> get _club => (_s['club'] as Map?)?.cast<String, dynamic>() ?? const {};

  String get coachName => ((_s['coach'] as Map?)?['name'] as String?) ?? 'New player';
  String? get coachCountry => (_s['coach'] as Map?)?['country'] as String?;
  String get clubName => _club['name'] as String? ?? '-';
  String get clubId => _club['id'] as String? ?? seed;
  String? get country => _club['country'] as String?;
  String? get city => _club['city'] as String?;
  int? get foundedMs => _club['foundedMs'] as int?;
  String? get stadium => _club['stadium'] as String?;
  int? get capacity => _club['capacity'] as int?;
  String? get fanClub => _club['fanClub'] as String?;

  int? get cash => _s['cash'] as int?;
  int? get squadValue => _s['squadValue'] as int?;
  int? get strength => _s['strength'] as int?;
  List<String> get form => [...?(_s['form'] as List?)?.cast<String>()];
  double? get averageAge => (_s['averageAge'] as num?)?.toDouble();
  int? get position => _s['position'] as int?;
  int? get lastSeasonPosition => (_s['lastSeason'] as Map?)?['position'] as int?;
  int get titles => _s['titles'] as int? ?? 0;
  String? get formation => _s['formation'] as String?;

  List<XiPlayer> get xi => [
        for (final p in (_s['xi'] as List?) ?? const [])
          XiPlayer(p['name'] as String, p['pos'] as String, p['pos2'] as String?, p['age'] as int, p['quality'] as int,
              p['x'] as int, p['y'] as int),
      ];

  int _i(String k) => _club[k] as int? ?? 0;
  Kit homeKit() => _pick(shirtsFor(clubId), _i('homeShirt'));
  Kit awayKit() => _pick(shirtsFor(clubId), _i('awayShirt'));
  Kit homeGk() => _pick(gkShirts, _i('homeGk'));
  CrestDesign crest() => _pick(crestsFor(clubId), _i('crest'));

  static E _pick<E>(List<E> l, int i) => l[i < 0 || i >= l.length ? 0 : i];
}

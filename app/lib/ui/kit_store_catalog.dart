import '../game/game_controller.dart';
import '../theme/tokens.dart';
import 'club_kit.dart';

enum CrestShape { shield, round, diamond }

/// A crest in the store: a shape in two kit colors (the club initial is drawn on top).
class CrestDesign {
  final CrestShape shape;
  final Kit kit;
  const CrestDesign(this.shape, this.kit);
}

Kit _k(int body, int trim, KitPattern p) => Kit(T.kit[body], T.kit[trim], p);

/// Store shirts; item 0 is the club's generated kit, so a new game looks as before.
/// Palette indexes: 0 red, 1 yellow, 2 blue, 3 white, 4 green, 5 black, 6 brown, 7 sky,
/// 8 purple, 9 orange, 10 teal, 11 pink.
List<Kit> shirtsFor(String clubId) => [
      Kit.of(clubId),
      _k(3, 5, KitPattern.plain),
      _k(5, 1, KitPattern.stripes),
      _k(2, 3, KitPattern.hoops),
      _k(0, 3, KitPattern.sash),
      _k(7, 2, KitPattern.plain),
      _k(4, 3, KitPattern.halves),
      _k(1, 2, KitPattern.plain),
      _k(9, 5, KitPattern.stripes),
      _k(8, 3, KitPattern.hoops),
      _k(10, 1, KitPattern.sash),
      _k(11, 5, KitPattern.halves),
    ];

/// Goalkeeper shirts: plain, bright colors that stand apart from outfield kits.
final gkShirts = [
  _k(4, 5, KitPattern.plain),
  _k(1, 5, KitPattern.plain),
  _k(9, 5, KitPattern.plain),
  _k(8, 3, KitPattern.plain),
  _k(11, 5, KitPattern.plain),
  _k(5, 4, KitPattern.plain),
];

/// Store crests; item 0 is the club's generated shield.
List<CrestDesign> crestsFor(String clubId) => [
      CrestDesign(CrestShape.shield, Kit.of(clubId)),
      CrestDesign(CrestShape.round, _k(2, 3, KitPattern.plain)),
      CrestDesign(CrestShape.diamond, _k(0, 1, KitPattern.plain)),
      CrestDesign(CrestShape.shield, _k(5, 1, KitPattern.plain)),
      CrestDesign(CrestShape.round, _k(4, 3, KitPattern.plain)),
      CrestDesign(CrestShape.diamond, _k(8, 7, KitPattern.plain)),
    ];

E _at<E>(List<E> list, int i) => list[i < 0 || i >= list.length ? 0 : i];

/// The user's choices from the store; AI clubs keep their generated kit and crest.
extension KitLookup on GameController {
  /// [away]: the user club playing away wears its away shirt.
  Kit kitFor(String clubId, {bool away = false}) => clubId != userClubId
      ? Kit.of(clubId)
      : _at(shirtsFor(clubId), away ? clubProfile.awayShirt : clubProfile.homeShirt);

  Kit gkKit({bool away = false}) => _at(gkShirts, away ? clubProfile.awayGk : clubProfile.homeGk);

  CrestDesign crestFor(String clubId) =>
      clubId != userClubId ? crestsFor(clubId).first : _at(crestsFor(clubId), clubProfile.crest);
}

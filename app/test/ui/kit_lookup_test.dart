import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/ui/club_kit.dart';
import 'package:cfm_app/ui/kit_store_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));

void main() {
  bool same(Kit a, Kit b) => a.body == b.body && a.trim == b.trim && a.pattern == b.pattern;

  test('store sizes: 12 shirts, 6 GK shirts, 6 crests; item 0 is the generated look', () {
    expect([shirtsFor('c01').length, gkShirts.length, crestsFor('c01').length], [12, 6, 6]);
    expect(same(shirtsFor('c01').first, Kit.of('c01')), isTrue);
    expect(crestsFor('c01').first.shape, CrestShape.shield);
  });

  test('defaults look as before; choices change only the user club', () {
    final g = GameController(data, seed: 5, clock: () => 0);
    final ai = g.state.clubs.firstWhere((c) => c.id != g.userClubId).id;
    expect(same(g.kitFor(g.userClubId), Kit.of(g.userClubId)), isTrue);
    expect(same(g.kitFor(g.userClubId, away: true), shirtsFor(g.userClubId)[1]), isTrue);
    g.setShirt(ShirtSlot.away, 5);
    g.setShirt(ShirtSlot.home, 3);
    g.setShirt(ShirtSlot.awayGk, 4);
    g.setCrest(2);
    expect(same(g.kitFor(g.userClubId, away: true), shirtsFor(g.userClubId)[5]), isTrue);
    expect(same(g.kitFor(g.userClubId), shirtsFor(g.userClubId)[3]), isTrue);
    expect(same(g.gkKit(away: true), gkShirts[4]), isTrue);
    expect(g.crestFor(g.userClubId).shape, CrestShape.diamond);
    expect(same(g.kitFor(ai, away: true), Kit.of(ai)), isTrue);
    expect(g.crestFor(ai).shape, CrestShape.shield);
  });

  test('taking the shirt the other slot wears swaps the two', () {
    final g = GameController(data, seed: 5, clock: () => 0);
    g.setShirt(ShirtSlot.away, 0); // home 0, away 1 -> home 1, away 0
    expect([g.clubProfile.homeShirt, g.clubProfile.awayShirt], [1, 0]);
    g.setShirt(ShirtSlot.home, 0);
    expect([g.clubProfile.homeShirt, g.clubProfile.awayShirt], [0, 1]);
    g.setShirt(ShirtSlot.home, 7); // not worn: no swap
    expect([g.clubProfile.homeShirt, g.clubProfile.awayShirt], [7, 1]);
    g.setShirt(ShirtSlot.homeGk, 1);
    expect([g.clubProfile.homeGk, g.clubProfile.awayGk], [1, 0]);
    g.setShirt(ShirtSlot.awayGk, 1);
    expect([g.clubProfile.homeGk, g.clubProfile.awayGk], [0, 1]);
  });
}

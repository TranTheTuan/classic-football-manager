import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart' show Size, Icons;
import 'package:flutter_test/flutter_test.dart';

import '../test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));
const t0 = 1700000000000;

/// Controller on a fake clock; [quiet] swaps in lots without AI bidders so only the user bids.
(GameController, void Function(int sec)) make({bool quiet = false}) {
  var now = t0;
  final c = GameController(data, seed: 3, clock: () => now);
  if (quiet) {
    final a = c.auction;
    c.state = c.state.copyWith(
        auction: AuctionList(a.listNo, a.seed, a.createdMs, a.deadlineMs,
            [for (final l in a.lots) Lot(l.player, 1000000, const [])]));
  }
  return (c, (sec) => now = t0 + sec * 1000);
}

Future<void> openTransfers(WidgetTester t, GameController c) async {
  t.view.physicalSize = const Size(844, 390);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(CfmApp(controller: c));
  await t.pump();
  await goTab(t, 'Transfers');
}

/// Lets the 1 s screen timer fire once.
Future<void> tick(WidgetTester t) async {
  await t.pump(const Duration(seconds: 1));
  await t.pump();
}

void main() {
  setUpAll(loadAppFonts);

  group('controller', () {
    test('starts with 5M and a 10-lot list', () {
      final (c, _) = make();
      expect([c.cash, c.auction.lots.length, c.auction.deadlineMs], [5000000, 10, t0 + 180000]);
    });

    test('bid commits money; win settles into a pending signing; sign joins the bench', () {
      final (c, at) = make(quiet: true);
      at(10);
      c.bid(2);
      expect([c.available, c.canBid(2)], [4000000, BidCheck.leading]);
      at(200);
      final won = c.settle();
      expect(won.where((x) => x.userWon).single.lot, 2);
      expect([c.cash, c.pendingSignings.length, c.auction.listNo], [4000000, 1, 2]);
      final id = c.pendingSignings.single.id;
      c.sign(id);
      expect([c.squad.length, c.benchRow.contains(id), c.pendingSignings], [26, true, isEmpty]);
    });

    test('selling a starter pays his value and the lineup stays valid', () {
      final (c, _) = make();
      final id = c.starters.first == c.squad.firstWhere((p) => p.primary == Position.gk).id ? c.starters[1] : c.starters.first;
      final value = c.playersById[id]!.value;
      c.sell(id);
      expect(c.cash, 5000000 + value);
      expect([c.starters.contains(id), c.benchRow.contains(id), c.issues], [false, false, isEmpty]);
      expect(c.starters.length, 11);
    });
  });

  testWidgets('list shows 10 lots and a countdown that ticks', (t) async {
    final (c, at) = make();
    await openTransfers(t, c);
    expect(find.bySemanticsLabel(RegExp('^Lot ')), findsWidgets); // lazily built: only visible rows
    expect(ft('03:00'), findsOneWidget);
    at(5);
    await tick(t);
    expect(ft('02:55'), findsOneWidget);
  });

  testWidgets('bid from the lot dialog; then "You lead"; no money blocks', (t) async {
    final (c, at) = make(quiet: true);
    await openTransfers(t, c);
    await t.tap(find.bySemanticsLabel('Lot ${c.auction.lots[0].player.name}'));
    await t.pump();
    expect(ft('Next offer 1M'), findsOneWidget);
    await t.tap(ft('Bid'));
    await t.pump();
    expect(ft('You lead'), findsOneWidget);
    expect(c.lotState(0).userLeads, isTrue);
    await t.tap(find.byIcon(Icons.close).last);
    await t.pump();
    c.state = c.state.copyWith(cash: 1500000); // 1M is committed to lot 0
    await t.tap(find.bySemanticsLabel('Lot ${c.auction.lots[1].player.name}'));
    await t.pump();
    expect(ft('Not enough money'), findsOneWidget);
  });

  testWidgets('winning shows the popup and a pending row; Sign is blocked when the squad is full', (t) async {
    final (c, at) = make(quiet: true);
    final extra = c.state.clubs.firstWhere((x) => x.id != c.userClubId).players.first;
    c.state = c.state.copyWith(clubs: [
      for (final cl in c.state.clubs)
        cl.id == c.userClubId ? Club(id: cl.id, name: cl.name, players: [...cl.players, extra]) : cl
    ]);
    c.bid(4);
    await openTransfers(t, c);
    at(181);
    await tick(t);
    expect(ft('YOU WON THE AUCTION!'), findsOneWidget);
    expect(ft('Squad full: sell or release a player'), findsWidgets);
    await t.tap(find.byIcon(Icons.close).last);
    await t.pump();
    expect(ft('WAITING TO SIGN'), findsOneWidget);
    expect(c.canSign(c.pendingSignings.single.id), SquadCheck.squadFull);
  });

  testWidgets('Offers tab: sell after confirm', (t) async {
    final (c, _) = make();
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(CfmApp(controller: c));
    await t.pump();
    final p = c.playersById[c.starters[1]]!;
    await goTab(t, 'Squad');
    await t.tap(find.bySemanticsLabel('Players'));
    await t.pumpAndSettle();
    await t.tap(ft(p.name));
    await t.pumpAndSettle();
    await t.tap(ft('Offers'));
    await t.pumpAndSettle();
    await t.tap(ft('Sell').first);
    await t.pumpAndSettle();
    expect(ft('Sell ${p.name} for ${formatMoney(p.value)}?'), findsOneWidget);
    await t.tap(ft('Sell').last);
    await t.pumpAndSettle();
    expect([c.squad.any((x) => x.id == p.id), c.cash], [false, 5000000 + p.value]);
    expect(ft(p.name), findsNothing);
  });

  testWidgets('lots I bid on sit on top under MY BIDS with Leading / Outbid', (t) async {
    final (c, at) = make();
    final lot = List.generate(10, (i) => i).lastWhere((i) => c.canBid(i) == BidCheck.ok);
    c.bid(lot);
    await openTransfers(t, c);
    expect(ft('MY BIDS'), findsOneWidget);
    expect(ft('Leading'), findsOneWidget);
    final name = c.auction.lots[lot].player.name;
    double y(String text) => t.getTopLeft(ft(text)).dy;
    expect(y(name), lessThan(y('ALL PLAYERS')));
    // Advance until an AI outbids him (AIs bid while he leads only if outbid is possible).
    var sec = 1;
    while (sec < 180) {
      at(sec);
      if (!c.lotState(lot).userLeads) break;
      sec++;
    }
    expect(c.lotState(lot).userLeads, isFalse, reason: 'some AI should outbid within the round');
    await tick(t);
    expect(ft('Outbid'), findsOneWidget);
    expect(y(name), lessThan(y('ALL PLAYERS')));
  });

  testWidgets('tapping a column header sorts, tapping again reverses', (t) async {
    final (c, _) = make();
    await openTransfers(t, c);
    final lots = c.auction.lots.map((l) => l.player).toList();
    String first(List<Player> ps, int Function(Player) k, bool asc) {
      final sorted = [...ps]..sort((x, y) => asc ? k(x) - k(y) : k(y) - k(x));
      return sorted.first.name;
    }
    double y(String n) => t.getTopLeft(find.bySemanticsLabel('Lot $n')).dy;
    double top() => [for (final p in lots) if (find.bySemanticsLabel('Lot ${p.name}').evaluate().isNotEmpty) y(p.name)]
        .reduce((a, b) => a < b ? a : b);
    await t.tap(find.bySemanticsLabel('Sort by Age'));
    await t.pump();
    expect(y(first(lots, (p) => p.age, true)), top());
    await t.tap(find.bySemanticsLabel('Sort by Age'));
    await t.pump();
    expect(y(first(lots, (p) => p.age, false)), top());
  });
}

// Writes one PNG per screen next to the mockups, for the owner design review:
//   flutter test tool/screenshots.dart --update-goldens
import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/app.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/game/match_draft.dart';
import 'package:cfm_app/online/friends_api.dart';
import 'package:cfm_app/online/friends_controller.dart';
import 'package:cfm_app/online/online_session.dart';
import 'package:cfm_app/online/profile_snapshot.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart' show Icons, Size, TextField, UniqueKey;
import 'package:flutter_test/flutter_test.dart';

import '../test/online/fake_friends_api.dart';
import '../test/test_fonts.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
const out = '../../docs/design/mockups/core-loop/app';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('screens', (t) async {
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = GameController(GameData.fromJson(j('balance.json'), j('names.json')), seed: 3);
    await t.pumpWidget(CfmApp(controller: c));
    await t.pump();
    Future<void> shot(String n) => expectLater(find.byType(CfmApp), matchesGoldenFile('$out/$n.png'));
    await shot('home');
    await goTab(t, 'Squad');
    await shot('squad');
    await t.tap(find.bySemanticsLabel('Players'));
    await t.pumpAndSettle();
    await shot('squad-players');
    await t.tap(find.bySemanticsLabel('Tactics'));
    await t.pumpAndSettle();
    await shot('squad-tactics');
    await goTab(t, 'Home');
    await goTab(t, 'Table');
    await shot('table');
    await goTab(t, 'Home');
    await t.tap(ft('Play round'));
    await t.pump();
    // The match runs on its own clock; pumping time plays minutes (a repeating timer never settles).
    await t.pump(const Duration(seconds: 60));
    await shot('match');
    Future<void> openPage(String label) async {
      await t.tap(find.bySemanticsLabel(label));
      await t.pump(const Duration(milliseconds: 500));
    }

    await openPage('Opponent');
    await shot('match-opponent');
    await openPage('Tactics');
    await shot('match-tactics');
    await openPage('Lineup');
    final draft = c.live!.draft;
    draft.swap(const DraftSlot(5), DraftBench(draft.bench.first));
    await t.pump(const Duration(milliseconds: 300));
    await shot('match-lineup-draft');
    c.live!.confirm();
    await t.pump(const Duration(milliseconds: 300));
    await shot('match-lineup');
    // ignore: invalid_use_of_visible_for_testing_member
    c.live!.playOut();
    await t.pump();
    await t.tap(ft('See result'));
    await t.pumpAndSettle();
    await shot('result');
    await t.tap(ft('Continue'));
    await t.pumpAndSettle();
    await shot('home-after-match');
  });

  testWidgets('training and player care', (t) async {
    const out = '../../docs/design/mockups/training/app';
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = GameController(GameData.fromJson(j('balance.json'), j('names.json'), j('training.json')), seed: 3);
    await t.pumpWidget(CfmApp(controller: c));
    await t.pump();
    Future<void> shot(String n) => expectLater(find.byType(CfmApp), matchesGoldenFile('$out/$n.png'));
    await goTab(t, 'Squad');
    await t.tap(find.bySemanticsLabel('Players'));
    await t.pumpAndSettle();
    await t.tap(find.text(c.playersById[c.starters[5]]!.name));
    await t.pumpAndSettle();
    await shot('player-overview');
    await t.tap(ft('Skills'));
    await t.pumpAndSettle();
    await shot('player-skills');
    await t.tap(find.bySemanticsLabel('Close'));
    await t.pumpAndSettle();
    await goTab(t, 'Home');
    await goTab(t, 'Training');
    await shot('training-hub-empty');
    await t.tap(ft('Choose players'));
    await t.pumpAndSettle();
    await t.tap(ft('Select all'));
    await t.pumpAndSettle();
    await shot('training-players');
    await t.tap(ft('Done'));
    await t.pumpAndSettle();
    await t.tap(ft('Choose exercises'));
    await t.pumpAndSettle();
    for (final n in ['Add Pass and move', 'Add Counter attack', 'Add Finishing drill']) {
      await t.tap(find.bySemanticsLabel(n));
      await t.pump();
    }
    await t.tap(ft('Physical'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Add Sprint ladder'));
    await t.pumpAndSettle();
    await shot('training-exercises');
    await t.tap(ft('Done'));
    await t.pumpAndSettle();
    await shot('training-hub-ready');
    await t.tap(ft('Start training'));
    await t.pumpAndSettle();
    await shot('training-result');
  });

  testWidgets('transfers and auction', (t) async {
    const out = '../../docs/design/mockups/auction/app';
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const t0 = 1700000000000;
    var now = t0;
    final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));
    var c = GameController(data, seed: 3, clock: () => now);
    Future<void> shot(String n) => expectLater(find.byType(CfmApp), matchesGoldenFile('$out/$n.png'));
    Future<void> settle() async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 400)); // dialog transitions; the 1 s list timer may fire
    }

    now = t0 + 40000;
    await t.pumpWidget(CfmApp(controller: c));
    await settle();
    await t.tap(find.bySemanticsLabel('Menu'));
    await t.pumpAndSettle(); // the menu slides in
    await t.tap(ft('Transfers'));
    await settle();
    await shot('auction-list');
    final lot = List.generate(10, (i) => i).firstWhere((i) => c.canBid(i) == BidCheck.ok);
    await t.tap(find.bySemanticsLabel('Lot ${c.auction.lots[lot].player.name}'));
    await settle();
    await t.tap(ft('Bid'));
    await settle();
    await shot('auction-lot');
    await t.tap(find.byIcon(Icons.close).last);
    await settle();
    now = t0 + 90000; // AIs may have outbid him by now
    await t.tap(find.bySemanticsLabel('Sort by Price'));
    await settle();
    await shot('auction-list-my-bids');

    // Everything ended; open a lot an AI won before the screen settles the list.
    now = t0 + 3600000;
    final sold = List.generate(10, (i) => i).firstWhere((i) {
      final st = c.lotState(i);
      return st.leader != null && !st.userLeads;
    });
    await t.tap(find.bySemanticsLabel('Lot ${c.auction.lots[sold].player.name}'));
    await settle();
    await shot('auction-sold');

    // A user-only list: win it with a full squad.
    now = t0;
    c = GameController(data, seed: 3, clock: () => now);
    final a = c.auction;
    final extra = c.state.clubs.firstWhere((x) => x.id != c.userClubId).players.first;
    c.state = c.state.copyWith(
      auction: AuctionList(a.listNo, a.seed, a.createdMs, a.deadlineMs, [for (final l in a.lots) Lot(l.player, 1200000, const [])]),
      clubs: [
        for (final cl in c.state.clubs)
          cl.id == c.userClubId ? Club(id: cl.id, name: cl.name, players: [...cl.players, extra]) : cl
      ],
    );
    c.bid(2);
    await t.pumpWidget(CfmApp(controller: c, key: UniqueKey()));
    await settle();
    await t.tap(find.bySemanticsLabel('Menu'));
    await t.pumpAndSettle(); // the menu slides in
    await t.tap(ft('Transfers'));
    await settle();
    now = t0 + 181000;
    await t.pump(const Duration(seconds: 1));
    await settle();
    await shot('auction-won');
    await t.tap(find.byIcon(Icons.close).last);
    await settle();
    await shot('auction-pending-full');
    await t.tap(find.bySemanticsLabel('Menu'));
    await t.pumpAndSettle(); // the menu slides in
    await t.tap(ft('Squad'));
    await settle();
    await t.tap(find.bySemanticsLabel('Players'));
    await settle();
    await t.tap(find.text(c.playersById[c.starters[5]]!.name));
    await settle();
    await t.tap(ft('Offers'));
    await settle();
    await shot('player-offers');
  });

  testWidgets('friends', (t) async {
    const out = '../../docs/design/mockups/friends/app';
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));
    GameController club(int seed, String coach, String name, String country, int shirt, int crest, {int rounds = 6}) {
      final g = GameController(data, seed: seed, clock: () => 1700000000000 + seed * 90000000)
        ..updateCoach(name: coach, country: country)
        ..updateClub(name: name, country: country, fanClub: '$name Fans', city: 'Lisbon')
        ..setShirt(ShirtSlot.home, shirt)
        ..setCrest(crest);
      for (var i = 0; i < rounds; i++) {
        g.playRound();
      }
      return g;
    }

    final me = club(3, 'Tuan', 'Hanam United', 'Vietnam', 2, 1);
    final api = FakeFriendsApi()
      ..add('MMMMMMMMMM', 'u1', buildProfileSnapshot(club(11, 'Jose Mourinho', 'Mourinho FC', 'Portugal', 4, 2, rounds: 7)),
          relation: Relation.friend)
      ..add('BBBBBBBBBB', 'u2', buildProfileSnapshot(club(12, 'Ana Silva', 'Porto Rovers', 'Portugal', 6, 3)), relation: Relation.friend)
      ..add('RRRRRRRRRR', 'u3', buildProfileSnapshot(club(13, 'Kenji Mori', 'Osaka Dynamos', 'Japan', 3, 4)), relation: Relation.received)
      ..add('NNNNNNNNNN', 'u4', buildProfileSnapshot(club(14, 'Lena Fischer', 'Hamburg Harbour', 'Germany', 5, 5, rounds: 8)));
    final friends = FriendsController(OnlineSession(() async => api));
    Future<void> shot(String n) => expectLater(find.byType(CfmApp), matchesGoldenFile('$out/$n.png'));

    await t.pumpWidget(CfmApp(controller: me, friends: friends));
    await t.pumpAndSettle();
    await shot('home-friends-button');
    await t.tap(find.bySemanticsLabel(RegExp('^Friends')));
    await t.pumpAndSettle();
    await shot('friends-list');
    await t.tap(ft('Add friend').first);
    await t.pumpAndSettle();
    await shot('add-friend');
    await t.enterText(find.byType(TextField).last, 'zzzz-zzzz-zz');
    await t.tap(ft('Send'));
    await t.pumpAndSettle();
    await shot('add-friend-error');
    await t.enterText(find.byType(TextField).last, 'nnnn-nnnn-nn');
    await t.tap(ft('Send'));
    await t.pumpAndSettle();
    await shot('compare-overview-stranger');
    await t.tap(find.bySemanticsLabel('Close'));
    await t.pumpAndSettle();
    await t.tap(ft('Mourinho FC'));
    await t.pumpAndSettle();
    await shot('compare-overview-friend');
    await t.tap(ft('Squad'));
    await t.pumpAndSettle();
    await shot('compare-squad');
  });

  testWidgets('club and coach', (t) async {
    const out = '../../docs/design/mockups/club-manager/app';
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));
    final c = GameController(data, seed: 3, clock: () => 1765152000000);
    while (!c.isOver) {
      c.playRound();
    }
    c.startNextSeason();
    for (var i = 0; i < 6; i++) {
      c.playRound();
    }
    c.setShirt(ShirtSlot.away, 3);
    c.setCrest(1);
    Future<void> shot(String n) => expectLater(find.byType(CfmApp), matchesGoldenFile('$out/$n.png'));

    await t.pumpWidget(CfmApp(controller: c));
    await t.pump();
    await t.tap(find.bySemanticsLabel('Menu'));
    await t.pumpAndSettle(); // the menu slides in
    await shot('nav-menu');
    await t.tap(ft('Club'));
    await t.pumpAndSettle();
    await shot('club-overview');
    await t.tap(find.bySemanticsLabel('Edit club'));
    await t.pump();
    await shot('club-edit');
    await t.tap(ft('Cancel'));
    await t.pump();
    for (final (tab, name) in [('Store', 'club-store'), ('Season', 'club-season'), ('History', 'club-history')]) {
      await t.tap(find.bySemanticsLabel(tab));
      await t.pumpAndSettle();
      await shot(name);
    }
    await t.tap(find.bySemanticsLabel('Store'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Crest 3'));
    await t.pumpAndSettle();
    await shot('club-crest-confirm');
    await t.tap(ft('Cancel'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Shirt 2'));
    await t.pumpAndSettle();
    await shot('club-shirt-choose');
    await t.tapAt(const Offset(5, 380)); // outside the dialog closes it
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Menu'));
    await t.pumpAndSettle(); // the menu slides in
    await t.tap(ft('Coach'));
    await t.pumpAndSettle();
    await shot('coach');
    await t.tap(find.bySemanticsLabel('Edit coach'));
    await t.pump();
    await shot('coach-edit');
  });
}

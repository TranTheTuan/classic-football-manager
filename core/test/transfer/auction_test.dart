import 'dart:convert';

import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import '../match/helpers.dart';

void main() {
  final b = loadBalance();
  final names = loadNames();
  final world = generateWorld(7, b, names);
  const t0 = 1000000;
  final userId = world.clubs.first.id;
  final base = SeasonState.start(world.clubs, 7, cash: 5000000);
  final list = newAuctionList(1, 42, t0, world.clubs, userId, b, names);
  final s0 = base.copyWith(auction: list);
  int at(int sec) => t0 + sec * 1000;

  /// A list whose lots have no AI bidders, so only user bids move them.
  AuctionList quiet(int startPrice) => AuctionList(1, 1, t0, at(180), [
        for (final l in list.lots.take(3)) Lot(l.player, startPrice, const []),
      ]);

  test('list: 10 generated lots, unique names, rivals only, prices per balance', () {
    expect(list.lots.length, 10);
    expect(list.deadlineMs, at(180));
    final worldNames = {for (final c in world.clubs) for (final p in c.players) p.name};
    final lotNames = {for (final l in list.lots) l.player.name};
    expect(lotNames.length, 10);
    expect(lotNames.intersection(worldNames), isEmpty);
    expect(list.lots.first.player.primary, Position.gk);
    for (final l in list.lots) {
      expect(l.ai.length, inInclusiveRange(2, 5));
      expect(l.ai.any((a) => a.name.startsWith(world.clubs.first.name)), isFalse);
      expect(l.startPrice, startPrice(l.player.value, b));
      for (final a in l.ai) {
        expect(a.max, inInclusiveRange(l.player.value * 800 ~/ 1000, l.player.value * 1400 ~/ 1000));
      }
    }
    expect(jsonEncode(newAuctionList(1, 42, t0, world.clubs, userId, b, names).toJson()), jsonEncode(list.toJson()));
  });

  test('prices: start 50% floored to 1K (min 1K), step 5% (min 1K)', () {
    expect([startPrice(1234567, b), startPrice(500, b)], [617000, 1000]);
    expect([nextPrice(1000000, b), nextPrice(5000, b)], [1050000, 6000]);
  });

  test('replay is deterministic and survives JSON', () {
    final s = placeBid(s0, 0, at(3), b);
    final back = AuctionList.fromJson(jsonDecode(jsonEncode(s.auction!.toJson())) as Map<String, dynamic>);
    for (final sec in [0, 5, 60, 179, 400]) {
      for (var i = 0; i < 10; i++) {
        final a = lotState(s.auction!, i, at(sec), b), c = lotState(back, i, at(sec), b);
        expect([a.price, a.leader, a.bids.length, a.endMs, a.ended], [c.price, c.leader, c.bids.length, c.endMs, c.ended]);
      }
    }
    // The user's bid stays in the replay at its price.
    final later = lotState(s.auction!, 0, at(400), b);
    expect(later.bids.where((x) => x.bidder == userBidder).single.sec, 3);
  });

  test('AI never bids above its max nor against itself', () {
    for (var i = 0; i < 10; i++) {
      final st = lotState(list, i, at(1000), b);
      expect(st.ended, isTrue);
      for (var k = 0; k < st.bids.length; k++) {
        final x = st.bids[k];
        expect(x.price, lessThanOrEqualTo(list.lots[i].ai[x.bidder].max));
        if (k > 0) expect(st.bids[k - 1].bidder, isNot(x.bidder));
      }
    }
  });

  test('anti-sniping: bid 11 s before the end does not extend, 10 s does, and repeats', () {
    final s = base.copyWith(auction: quiet(1000));
    final early = placeBid(s, 0, at(169), b);
    expect(lotState(early.auction!, 0, at(169), b).endMs, at(180));
    final late = placeBid(s, 0, at(170), b);
    expect(lotState(late.auction!, 0, at(170), b).endMs, at(180));
    final snipe = placeBid(s, 0, at(171), b);
    expect(lotState(snipe.auction!, 0, at(171), b).endMs, at(181));
    expect(lotState(snipe.auction!, 0, at(180), b).ended, isFalse);
    expect(lotState(snipe.auction!, 0, at(181), b).ended, isTrue);
    expect(lotState(snipe.auction!, 1, at(180), b).ended, isTrue, reason: 'other lots end on time');
  });

  test('bid checks: leading, money committed elsewhere, ended', () {
    final s = base.copyWith(auction: quiet(2000000), cash: 3200000);
    final a = placeBid(s, 0, at(1), b); // leads lot 0 at 2.0M
    expect(canBid(a, 0, at(2), b), BidCheck.leading);
    expect(canBid(a, 1, at(2), b), BidCheck.noMoney); // 2.0M + 2.0M > 3.2M
    expect(canBid(a.copyWith(cash: 4000000), 1, at(2), b), BidCheck.ok);
    expect(canBid(a, 1, at(180), b), BidCheck.ended);
    expect(() => placeBid(a, 0, at(2), b), throwsStateError);
  });

  test('settle: user win pays and becomes pending; unsold lots; new list when all settled; idempotent', () {
    final s = placeBid(base.copyWith(auction: quiet(1000000)), 1, at(5), b);
    final (a, out) = settleAuction(s, userId, 9, at(100), b, names);
    expect(out, isEmpty);
    expect(identical(a, s), isTrue);
    final (done, settled) = settleAuction(s, userId, 9, at(500), b, names);
    expect(settled.length, 3);
    expect([for (final x in settled) x.userWon], [false, true, false]);
    expect([settled[0].winner, settled[1].winner], ['', 'You']);
    expect(done.cash, 5000000 - 1000000);
    expect(done.pendingSignings.single.id, s.auction!.lots[1].player.id);
    expect([done.auction!.listNo, done.auction!.createdMs, done.auction!.settled], [2, at(500), isEmpty]);
    final (again, none) = settleAuction(done, userId, 9, at(500), b, names);
    expect([none, again.cash], [isEmpty, done.cash]);
  });

  test('settle creates the first list when none exists', () {
    final (s, out) = settleAuction(base, userId, 3, t0, b, names);
    expect([out, s.auction!.listNo, s.auction!.lots.length], [isEmpty, 1, 10]);
  });

  test('clock before the list start counts as second 0', () {
    expect(lotState(list, 0, t0 - 50000, b).bids, isEmpty);
    final s = placeBid(base.copyWith(auction: quiet(1000)), 0, at(20), b);
    final back = placeBid(s, 1, at(10), b); // device clock moved back
    expect(back.auction!.userBids.last.sec, 20);
  });
}

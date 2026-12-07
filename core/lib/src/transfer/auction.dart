import '../model/balance.dart';
import '../model/club.dart';
import '../model/player.dart';
import '../model/position.dart';
import '../rng/rng.dart';
import '../season/season_state.dart';
import '../world/name_pools.dart';
import '../world/world_generator.dart';
import 'auction_model.dart';

export 'auction_model.dart';

/// Bidder index of the user in [Bid.bidder] and [LotState.leader]; AIs are 0..n-1.
const userBidder = -1;

const _positions = [
  Position.gk, Position.def, Position.def, Position.mid, Position.mid,
  Position.mid, Position.fwd, Position.fwd, Position.def, Position.mid,
];

class Bid {
  final int bidder, price, sec;
  const Bid(this.bidder, this.price, this.sec);
}

class LotState {
  final int price; // last bid, or the start price before any bid
  final int nextPrice;
  final int? leader; // null: no bids; [userBidder] or an AI index
  final List<Bid> bids; // oldest first
  final int endMs;
  final bool ended;
  const LotState(this.price, this.nextPrice, this.leader, this.bids, this.endMs, this.ended);

  bool get userLeads => leader == userBidder;
}

enum BidCheck { ok, ended, leading, noMoney }

class SettledLot {
  final int lot;
  final Player player;
  final String winner; // '' when unsold
  final int price;
  final bool userWon;
  const SettledLot(this.lot, this.player, this.winner, this.price, this.userWon);
}

int _round1k(int v) => v < 1000 ? 1000 : v ~/ 1000 * 1000;
int startPrice(int value, Balance b) => _round1k(value * b.integer('auction.startPerMille') ~/ 1000);
int nextPrice(int price, Balance b) => price + _round1k(price * b.integer('auction.stepPerMille') ~/ 1000);

/// A fresh list of `auction.listSize` generated players; AI bidders are named after AI clubs.
AuctionList newAuctionList(int listNo, int seed, int nowMs, List<Club> clubs, String userClubId, Balance b,
    NamePools names, {Iterable<Player> extraPlayers = const []}) {
  int a(String k) => b.integer('auction.$k');
  final used = {for (final c in clubs) for (final p in c.players) p.name, for (final p in extraPlayers) p.name};
  final rivals = [for (final c in clubs) if (c.id != userClubId) c.name];
  final rng = Rng(seed);
  final lots = <Lot>[];
  for (var i = 0; i < a('listSize'); i++) {
    final r = rng.fork('lot$i');
    final lo = b.integer('gen.clubBaseMin'), hi = b.integer('gen.clubBaseMax');
    final p = generatePlayer('auc$listNo-$i', _positions[i % _positions.length], lo + r.nextInt(hi - lo + 1), r, b,
        names, used);
    final pool = [...rivals]..sort();
    r.shuffle(pool);
    final n = a('aiMinBidders') + r.nextInt(a('aiMaxBidders') - a('aiMinBidders') + 1);
    lots.add(Lot(p, startPrice(p.value, b), [
      for (final name in pool.take(n))
        AiBidder('$name manager', p.value * (a('aiMaxMin') + r.nextInt(a('aiMaxMax') - a('aiMaxMin') + 1)) ~/ 1000)
    ]));
  }
  return AuctionList(listNo, seed, nowMs, nowMs + a('listSeconds') * 1000, lots);
}

int _sec(AuctionList l, int nowMs) => nowMs <= l.createdMs ? 0 : (nowMs - l.createdMs) ~/ 1000;

/// [nowMs] never earlier than the user's last bid, so stored bid seconds stay ascending
/// even if the device clock moves back.
int _bidNow(AuctionList l, int nowMs) {
  final last = l.userBids.isEmpty ? 0 : l.createdMs + l.userBids.last.sec * 1000;
  return nowMs < last ? last : nowMs;
}

/// Replays one lot up to [nowMs]: each whole second s < t, user bids at s first, then every AI
/// (one draw from its own stream per second) bids if not leading, the next price is within its
/// max and the draw hits `auction.aiBidPerMille`. User bids at second t apply last.
/// A bid in the final `auction.extendSeconds` moves the end to bid + extendSeconds.
LotState lotState(AuctionList list, int lot, int nowMs, Balance b) {
  final l = list.lots[lot];
  final t = _sec(list, nowMs);
  final extend = b.integer('auction.extendSeconds'), perMille = b.integer('auction.aiBidPerMille');
  var end = (list.deadlineMs - list.createdMs) ~/ 1000;
  final bids = <Bid>[];
  int? leader;
  int next() => bids.isEmpty ? l.startPrice : nextPrice(bids.last.price, b);
  void bid(int who, int s) {
    bids.add(Bid(who, next(), s));
    leader = who;
    if (s >= end - extend) end = s + extend;
  }

  final user = [for (final u in list.userBids) if (u.lot == lot) u.sec];
  final streams = [for (var j = 0; j < l.ai.length; j++) Rng(list.seed).fork('lot$lot-ai$j')];
  var ui = 0;
  for (var s = 0; s < t && s < end; s++) {
    while (ui < user.length && user[ui] == s) {
      bid(userBidder, s);
      ui++;
    }
    for (var j = 0; j < l.ai.length; j++) {
      final hit = streams[j].chance(perMille);
      if (hit && leader != j && l.ai[j].max >= next()) bid(j, s);
    }
  }
  if (t < end) {
    while (ui < user.length && user[ui] == t) {
      bid(userBidder, t);
      ui++;
    }
  }
  return LotState(bids.isEmpty ? l.startPrice : bids.last.price, next(), leader, bids,
      list.createdMs + end * 1000, t >= end);
}

/// Current prices of unended lots the user leads (money he may still have to pay).
int committedCash(AuctionList list, int nowMs, Balance b, {int? exceptLot}) {
  var sum = 0;
  for (var i = 0; i < list.lots.length; i++) {
    if (i == exceptLot || list.settled.contains(i)) continue;
    final st = lotState(list, i, nowMs, b);
    if (!st.ended && st.userLeads) sum += st.price;
  }
  return sum;
}

BidCheck canBid(SeasonState s, int lot, int nowMs, Balance b) {
  final list = s.auction;
  if (list == null || list.settled.contains(lot)) return BidCheck.ended;
  nowMs = _bidNow(list, nowMs);
  final st = lotState(list, lot, nowMs, b);
  if (st.ended) return BidCheck.ended;
  if (st.userLeads) return BidCheck.leading;
  return st.nextPrice + committedCash(list, nowMs, b, exceptLot: lot) > s.cash ? BidCheck.noMoney : BidCheck.ok;
}

SeasonState placeBid(SeasonState s, int lot, int nowMs, Balance b) {
  final check = canBid(s, lot, nowMs, b);
  if (check != BidCheck.ok) throw StateError('cannot bid on lot $lot: ${check.name}');
  final list = s.auction!;
  final sec = _sec(list, _bidNow(list, nowMs));
  return s.copyWith(auction: list.copyWith(userBids: [...list.userBids, UserBid(lot, sec)]));
}

/// Settles every ended lot once (user win: pay and add to pending signings), creates the
/// first list when there is none ([seed] is used only then) and a new list once all lots
/// are settled. Idempotent for the same [nowMs].
(SeasonState, List<SettledLot>) settleAuction(SeasonState s, String userClubId, int seed, int nowMs, Balance b,
    NamePools names) {
  var list = s.auction;
  if (list == null) {
    return (s.copyWith(auction: newAuctionList(1, seed, nowMs, s.clubs, userClubId, b, names, extraPlayers: s.pendingSignings)), const []);
  }
  var cash = s.cash;
  final pending = [...s.pendingSignings];
  final settled = {...list.settled};
  final out = <SettledLot>[];
  for (var i = 0; i < list.lots.length; i++) {
    if (settled.contains(i)) continue;
    final st = lotState(list, i, nowMs, b);
    if (!st.ended) continue;
    settled.add(i);
    final p = list.lots[i].player;
    final leader = st.leader;
    if (leader == userBidder) {
      cash -= st.price;
      pending.add(p);
    }
    out.add(SettledLot(i, p, leader == null ? '' : (leader == userBidder ? 'You' : list.lots[i].ai[leader].name),
        st.price, leader == userBidder));
  }
  if (out.isEmpty) return (s, const []);
  list = list.copyWith(settled: settled);
  if (settled.length == list.lots.length) {
    // ponytail: AI-won players leave the game; AI squads stay as generated.
    list = newAuctionList(list.listNo + 1, Rng(list.seed).fork('next').next(), nowMs, s.clubs, userClubId, b, names,
        extraPlayers: pending);
  }
  return (s.copyWith(auction: list, cash: cash, pendingSignings: pending), out);
}

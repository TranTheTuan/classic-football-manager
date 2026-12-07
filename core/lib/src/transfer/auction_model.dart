import '../model/player.dart';

class AiBidder {
  final String name;
  final int max; // private ceiling
  const AiBidder(this.name, this.max);

  Map<String, dynamic> toJson() => {'name': name, 'max': max};
  factory AiBidder.fromJson(Map<String, dynamic> j) => AiBidder(j['name'] as String, j['max'] as int);
}

class Lot {
  final Player player;
  final int startPrice;
  final List<AiBidder> ai;
  const Lot(this.player, this.startPrice, this.ai);

  Map<String, dynamic> toJson() =>
      {'player': player.toJson(), 'startPrice': startPrice, 'ai': [for (final a in ai) a.toJson()]};
  factory Lot.fromJson(Map<String, dynamic> j) => Lot(Player.fromJson(j['player'] as Map<String, dynamic>),
      j['startPrice'] as int, [for (final a in j['ai'] as List) AiBidder.fromJson(a as Map<String, dynamic>)]);
}

class UserBid {
  final int lot, sec; // sec: whole seconds since the list was created
  const UserBid(this.lot, this.sec);
}

/// A list of lots sharing one deadline. Only inputs are stored (seed, times, user bids);
/// prices, leaders and end times are replayed from them, see `lotState`.
class AuctionList {
  final int listNo, seed, createdMs, deadlineMs;
  final List<Lot> lots;
  final List<UserBid> userBids;
  final Set<int> settled;
  const AuctionList(this.listNo, this.seed, this.createdMs, this.deadlineMs, this.lots,
      {this.userBids = const [], this.settled = const {}});

  AuctionList copyWith({List<UserBid>? userBids, Set<int>? settled}) =>
      AuctionList(listNo, seed, createdMs, deadlineMs, lots,
          userBids: userBids ?? this.userBids, settled: settled ?? this.settled);

  Map<String, dynamic> toJson() => {
        'listNo': listNo,
        'seed': seed,
        'createdMs': createdMs,
        'deadlineMs': deadlineMs,
        'lots': [for (final l in lots) l.toJson()],
        'userBids': [for (final u in userBids) {'lot': u.lot, 'sec': u.sec}],
        'settled': (settled.toList()..sort()),
      };

  factory AuctionList.fromJson(Map<String, dynamic> j) => AuctionList(
        j['listNo'] as int,
        j['seed'] as int,
        j['createdMs'] as int,
        j['deadlineMs'] as int,
        [for (final l in j['lots'] as List) Lot.fromJson(l as Map<String, dynamic>)],
        userBids: [
          for (final u in j['userBids'] as List) UserBid((u as Map)['lot'] as int, u['sec'] as int)
        ],
        settled: {for (final i in j['settled'] as List) i as int},
      );
}

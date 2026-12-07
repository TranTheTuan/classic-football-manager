import 'dart:async';

import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_controller.dart';
import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/primary_button.dart';
import '../../ui/screen_header.dart';
import '../player/player_detail_dialog.dart';
import '../player/player_status_tabs.dart' show PlayerSkills;
import 'auction_list_screen.dart' show clock;

Future<void> showAuctionLot(BuildContext context, int lot) {
  final list = GameScope.of(context).auction;
  return showDialog(context: context, builder: (_) => AuctionLotDialog(list, lot));
}

/// One lot: bidders, latest bids, countdown, next offer and Bid. Keeps showing the lot
/// (from its own list snapshot) after the list renews, so the result stays readable.
class AuctionLotDialog extends StatefulWidget {
  final AuctionList list;
  final int lot;
  const AuctionLotDialog(this.list, this.lot, {super.key});

  @override
  State<AuctionLotDialog> createState() => _AuctionLotDialogState();
}

class _AuctionLotDialogState extends State<AuctionLotDialog> {
  int tab = 0;
  late AuctionList list = widget.list;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final current = g.auction;
    if (current.listNo == list.listNo) list = current; // pick up new bids until the list renews
    final live = identical(list, current);
    final lot = list.lots[widget.lot];
    final st = lotState(list, widget.lot, g.now(), g.data.balance);
    return PlayerCardFrame(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        PlayerCardHeader(lot.player, clubId: 'free-agent', clubName: 'Free agent'),
        Padding(
          padding: const EdgeInsets.fromLTRB(T.spaceMd, T.spaceSm, T.spaceMd, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: DarkTabs(labels: const ['Auction', 'Skills'], selected: tab, onSelect: (i) => setState(() => tab = i)),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(T.spaceMd),
            child: tab == 0 ? _auction(g, lot, st, live) : PlayerSkills(lot.player),
          ),
        ),
      ]),
    );
  }

  Widget _auction(GameController g, Lot lot, LotState st, bool live) {
    String who(int bidder) => bidder == userBidder ? 'You' : lot.ai[bidder].name;
    final check = live ? g.canBid(widget.lot) : BidCheck.ended;
    final reason = switch (check) {
      BidCheck.ok => null,
      BidCheck.ended => null,
      BidCheck.leading => 'You lead',
      BidCheck.noMoney => 'Not enough money',
    };
    final bidders = {for (final x in st.bids) x.bidder}.length;
    final recent = st.bids.reversed.take(3).toList();

    final Widget box;
    if (!st.ended) {
      box = Column(mainAxisSize: MainAxisSize.min, children: [
        Semantics(
          label: 'Time left ${clock(st.endMs - g.now())}',
          child: ExcludeSemantics(
              child: Text(clock(st.endMs - g.now()), style: AppText.display.copyWith(color: T.accentNeon))),
        ),
        const SizedBox(height: T.spaceSm),
        Text('Next offer ${formatMoney(st.nextPrice)}',
            style: AppText.onDark.copyWith(fontSize: T.fontHeading)),
      ]);
    } else {
      final title = st.leader == null ? 'UNSOLD' : (st.userLeads ? 'WON' : 'SOLD');
      box = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title, style: AppText.display.copyWith(color: st.userLeads ? T.accentNeon : T.resultLoss)),
        if (st.leader != null) ...[
          const SizedBox(height: T.spaceSm),
          Text('Winning offer ${formatMoney(st.price)}', style: AppText.onDark.copyWith(fontSize: T.fontHeading)),
          Text(who(st.leader!), style: AppText.onDarkMuted),
        ],
      ]);
    }

    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Bidders: $bidders', textAlign: TextAlign.center, style: AppText.onDark),
          const SizedBox(height: T.spaceSm),
          if (recent.isEmpty)
            Text('No offers yet. Start price ${formatMoney(lot.startPrice)}.', textAlign: TextAlign.center, style: AppText.onDarkMuted),
          for (final x in recent)
            Container(
              height: T.rowHeight,
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: T.spaceMd),
              decoration: rowDecoration(highlight: x.bidder == userBidder),
              child: Row(children: [
                Expanded(child: Text(who(x.bidder), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.rowStrong)),
                Text('offers ${formatMoney(x.price)}', style: AppText.row),
              ]),
            ),
          if (st.ended && !st.userLeads && st.leader != null) ...[
            const SizedBox(height: T.spaceSm),
            Text('KEEP BIDDING ON OTHER TOP PLAYERS!', textAlign: TextAlign.center,
                style: barlow(T.fontHeading, 800, color: T.inkOnDark)),
          ],
        ]),
      ),
      const SizedBox(width: T.spaceMd),
      SizedBox(
        width: 300,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(T.spaceMd),
            decoration: charcoalDecoration(raised: true),
            child: box,
          ),
          const SizedBox(height: T.spaceSm),
          Text('Available ${formatMoney(g.available)}', textAlign: TextAlign.center, style: AppText.onDark),
          const SizedBox(height: T.spaceSm),
          AppButton.primary(reason ?? 'Bid', onPressed: check == BidCheck.ok ? () => g.bid(widget.lot) : null),
        ]),
      ),
    ]);
  }
}

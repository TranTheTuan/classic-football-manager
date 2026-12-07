import 'dart:async';

import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/chip_bar.dart';
import '../../ui/game_icon.dart';
import '../../ui/nav_rail.dart';
import '../../ui/position_badge.dart';
import '../../ui/primary_button.dart';
import '../../ui/rail_scaffold.dart';
import '../../ui/star_rating.dart';
import '../../ui/tag_chip.dart';
import '../player/player_offers_tab.dart' show squadCheckText;
import 'auction_lot_dialog.dart';
import 'auction_won_dialog.dart';

String clock(int ms) {
  final s = ms <= 0 ? 0 : (ms + 999) ~/ 1000;
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Auction list: generated players, one shared deadline, pending signings on top, then the
/// lots the user bid on (highlighted, Leading/Outbid), then the rest; sortable by column.
/// Ticks once a second while open to settle ended lots and renew the list.
class AuctionListScreen extends StatefulWidget {
  const AuctionListScreen({super.key});

  @override
  State<AuctionListScreen> createState() => _AuctionListScreenState();
}

class _AuctionListScreenState extends State<AuctionListScreen> {
  Timer? _timer;
  int? sortColumn; // 1 Pos, 2 Age, 3 Quality, 4 Price; null keeps list order
  bool ascending = true;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    final won = GameScope.of(context).settle().where((x) => x.userWon);
    setState(() {});
    for (final w in won) {
      showAuctionWon(context, w.player);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final a = g.auction;
    final now = g.now();
    final states = [for (var i = 0; i < a.lots.length; i++) g.lotState(i)];
    var end = a.deadlineMs;
    for (final st in states) {
      if (!st.ended && st.endMs > end) end = st.endMs;
    }
    const flex = [4, 2, 2, 3, 3];
    const headers = ['Name', 'Pos', 'Age', 'Quality', 'Price'];
    Widget cell(Widget w, int i) => Expanded(
        flex: flex[i], child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Align(alignment: Alignment.centerLeft, child: w)));

    final b = g.data.balance;
    int key(int i) {
      final p = a.lots[i].player;
      return switch (sortColumn) {
        1 => p.primary.index,
        2 => p.age,
        3 => p.attributes.overall(p.primary, b),
        _ => states[i].price,
      };
    }

    final order = [for (var i = 0; i < a.lots.length; i++) i];
    if (sortColumn != null) {
      order.sort((x, y) {
        final d = key(x) - key(y);
        return d != 0 ? (ascending ? d : -d) : x - y;
      });
    }
    final bidOn = {for (final u in a.userBids) u.lot};
    final mine = [for (final i in order) if (bidOn.contains(i)) i];
    final others = [for (final i in order) if (!bidOn.contains(i)) i];

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 0, 4),
          child: Text(title, style: AppText.columnHeader),
        );
    Widget row(int i) {
      final p = a.lots[i].player, st = states[i];
      return Semantics(
        container: true,
        button: true,
        label: 'Lot ${p.name}',
        child: GestureDetector(
          onTap: () => showAuctionLot(context, i),
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: T.rowHeight,
            margin: const EdgeInsets.only(bottom: 4),
            decoration: rowDecoration(highlight: bidOn.contains(i)),
            child: ExcludeSemantics(
              child: Row(children: [
                cell(Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.rowStrong), 0),
                cell(PositionBadge(p.primary), 1),
                cell(Text('${p.age}', style: AppText.row), 2),
                cell(StarRating(p.attributes.overall(p.primary, b), size: 14), 3),
                cell(Row(children: [
                  _price(st),
                  if (bidOn.contains(i) && !st.ended) ...[
                    const SizedBox(width: 6),
                    st.userLeads ? const TagChip.win('Leading') : const TagChip.danger('Outbid'),
                  ],
                ]), 4),
              ]),
            ),
          ),
        ),
      );
    }

    return RailScaffold(
      selected: NavItem.transfers,
      title: 'Transfers',
      icon: GameIcons.gavel,
      trailing: const [MoneyTile()],
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Column(children: [
            for (final p in g.pendingSignings) _PendingRow(p),
            Container(
              height: 32,
              decoration: charcoalDecoration(),
              child: Row(children: [
                cell(Text(headers[0].toUpperCase(), style: AppText.columnHeader), 0),
                for (var c = 1; c < headers.length; c++)
                  cell(
                    Semantics(
                      button: true,
                      label: 'Sort by ${headers[c]}',
                      child: GestureDetector(
                        onTap: () => setState(() {
                          ascending = sortColumn == c ? !ascending : true;
                          sortColumn = c;
                        }),
                        behavior: HitTestBehavior.opaque,
                        child: ExcludeSemantics(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(headers[c].toUpperCase(),
                                style: AppText.columnHeader.copyWith(color: sortColumn == c ? T.inkOnDark : null)),
                            Icon(sortColumn != c ? Icons.unfold_more : (ascending ? Icons.arrow_drop_up : Icons.arrow_drop_down),
                                size: 18, color: sortColumn == c ? T.inkOnDark : T.inkOnDarkMuted),
                            ]),
                          ),
                        ),
                      ),
                    ),
                    c,
                  ),
              ]),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: ListView(children: [
                if (mine.isNotEmpty) ...[
                  section('MY BIDS'),
                  for (final i in mine) row(i),
                  section('ALL PLAYERS'),
                ],
                for (final i in others) row(i),
              ]),
            ),
          ]),
        ),
        const SizedBox(width: T.spaceMd),
        SizedBox(
          width: 170,
          child: Column(children: [
            Container(
              height: 32,
              alignment: Alignment.center,
              decoration: charcoalDecoration(),
              child: Text('DEADLINE', style: AppText.columnHeader),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(vertical: T.spaceMd),
              alignment: Alignment.center,
              decoration: charcoalDecoration(raised: true),
              child: Semantics(
                label: 'Deadline ${clock(end - now)}',
                child: ExcludeSemantics(child: Text(clock(end - now), style: AppText.display.copyWith(color: T.accentNeon))),
              ),
            ),
            const SizedBox(height: T.spaceSm),
            Text('Time left in this auction round. A bid in the last 10 seconds adds 10 seconds to that player.',
                textAlign: TextAlign.center, style: AppText.onDarkMuted),
          ]),
        ),
      ]),
    );
  }

  Widget _price(LotState st) {
    if (!st.ended) return Text(formatMoney(st.price), style: AppText.rowStrong);
    final (text, color) = st.leader == null
        ? ('Unsold', T.inkMuted)
        : (st.userLeads ? ('Won', T.resultWin) : ('Sold', T.resultLoss));
    return Text(text, style: AppText.rowStrong.copyWith(color: color));
  }
}

class _PendingRow extends StatelessWidget {
  final Player p;
  const _PendingRow(this.p);

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final check = g.canSign(p.id);
    return Container(
      height: T.rowHeight + 14,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: T.spaceMd),
      decoration: rowDecoration(highlight: true),
      child: Row(children: [
        Text('WAITING TO SIGN', style: AppText.columnHeader.copyWith(color: T.inkStrong)),
        const SizedBox(width: T.spaceMd),
        PositionBadge(p.primary),
        const SizedBox(width: T.spaceSm),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.rowStrong),
            if (check != SquadCheck.ok)
              Text(squadCheckText(check), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppText.row.copyWith(color: T.resultLoss, fontSize: T.fontCaption)),
          ]),
        ),
        const SizedBox(width: T.spaceSm),
        AppButton.primary('Sign', expand: false, onPressed: check == SquadCheck.ok ? () => g.sign(p.id) : null),
      ]),
    );
  }
}

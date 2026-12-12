import 'package:flutter/services.dart';
import 'package:cfm_core/cfm_core.dart' show formatMoney;
import 'package:material_ui/material_ui.dart';

import '../../app.dart' show showNotice;
import '../../online/club_view.dart';
import '../../online/friend_code.dart';
import '../../online/friends_api.dart';
import '../../online/friends_controller.dart';
import '../../online/online_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_card.dart';
import '../../ui/crest.dart';
import '../../ui/game_icon.dart';
import '../../ui/primary_button.dart';
import '../../ui/screen_header.dart';
import '../../ui/stadium_background.dart';
import 'add_friend_dialog.dart';
import 'club_comparison_popup.dart';
import 'friends_error_text.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final filter = TextEditingController();
  var _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => OnlineScope.of(context).refresh());
  }

  @override
  void dispose() {
    filter.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final r = await showDialog<(LookupResult, String)>(context: context, builder: (_) => const AddFriendDialog());
    if (r != null && mounted) {
      await showClubComparison(context, player: r.$1.player, relation: r.$1.relation, code: r.$2);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = OnlineScope.of(context);
    return Scaffold(
      body: StadiumBackground(
        child: SafeArea(
          child: Column(children: [
            ScreenHeader(title: 'Friends', icon: GameIcons.house, onBack: () => Navigator.of(context).maybePop()),
            Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 10), child: _body(f))),
          ]),
        ),
      ),
    );
  }

  Widget _body(FriendsController f) => switch (f.view) {
        FriendsView.loading => const Center(child: CircularProgressIndicator(color: T.accentNeon)),
        FriendsView.disabled => const _Message('Online play is not set up in this build.'),
        FriendsView.offline => _Message('Needs an internet connection.', action: AppButton.secondary('Retry', expand: false, onPressed: f.refresh)),
        FriendsView.ready => RefreshIndicator(onRefresh: f.refresh, child: _list(f)),
      };

  Widget _list(FriendsController f) {
    final q = filter.text.trim().toLowerCase();
    final shown = [
      for (final c in f.friends)
        if (q.isEmpty || ClubView(c.snapshot, seed: c.userId).coachName.toLowerCase().contains(q)) c
    ];
    return ListView(children: [
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: T.spaceMd, vertical: T.spaceSm),
        child: Row(children: [
          Text('Your code:', style: AppText.row),
          const SizedBox(width: T.spaceSm),
          Text(formatFriendCode(f.myCode ?? ''), style: AppText.rowStrong.copyWith(fontSize: T.fontHeading, letterSpacing: 1)),
          Semantics(
            button: true,
            label: 'Copy code',
            child: IconButton(
              icon: const Icon(Icons.copy_rounded, size: 20),
              color: T.inkStrong,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: formatFriendCode(f.myCode ?? '')));
                showNotice('Code copied');
              },
            ),
          ),
          const Spacer(),
          AppButton.primary('Add friend', expand: false, compact: true, onPressed: _add),
        ]),
      ),
      const SizedBox(height: T.spaceSm),
      if (f.requests.isNotEmpty) ...[
        Panel(title: 'Friend requests', child: Column(children: [for (final r in f.requests) _requestRow(f, r)])),
        const SizedBox(height: T.spaceSm),
      ],
      Panel(
        title: 'Friends',
        trailing: SizedBox(width: 200, height: 28, child: _filterField()),
        child: shown.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(T.spaceLg),
                child: Text(
                  f.friends.isEmpty ? 'No friends yet. Share your code, or add a friend with theirs.' : 'No friend matches.',
                  style: AppText.rowMuted,
                  textAlign: TextAlign.center,
                ),
              )
            : Column(children: [
                for (var i = 0; i < shown.length; i++)
                  _PlayerRow(shown[i], number: i + 1, onTap: () => showClubComparison(context, player: shown[i], relation: Relation.friend)),
              ]),
      ),
    ]);
  }

  Widget _filterField() => TextField(
        controller: filter,
        onChanged: (_) => setState(() {}),
        style: barlow(T.fontLabel, 600, color: T.inkOnDark),
        cursorColor: T.accentNeon,
        decoration: InputDecoration(
          isDense: true,
          hintText: 'Find friend',
          hintStyle: AppText.onDarkMuted,
          filled: true,
          fillColor: T.panelHeaderRaised,
          prefixIcon: const Icon(Icons.search, size: 18, color: T.inkOnDarkMuted),
          prefixIconConstraints: const BoxConstraints(minWidth: 30),
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(T.radiusSm), borderSide: BorderSide.none),
        ),
      );

  Widget _requestRow(FriendsController f, FriendRequest r) => _PlayerRow(
        r.from,
        onTap: () => showClubComparison(context, player: r.from, relation: Relation.received),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          AppButton.primary('Accept', expand: false, compact: true, onPressed: () => runFriends(() => f.respond(r.id, accept: true))),
          const SizedBox(width: T.spaceSm),
          AppButton.secondary('Decline', expand: false, compact: true, onPressed: () => runFriends(() => f.respond(r.id, accept: false))),
        ]),
      );
}

class _Message extends StatelessWidget {
  final String text;
  final Widget? action;
  const _Message(this.text, {this.action});

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(text, style: AppText.onDark.copyWith(fontSize: T.fontHeading), textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: T.spaceMd), action!],
        ]),
      );
}

/// Light row: number, crest, coach and club, cash; [trailing] replaces nothing but sits after it.
class _PlayerRow extends StatelessWidget {
  final PlayerCard card;
  final int? number;
  final Widget? trailing;
  final VoidCallback onTap;
  const _PlayerRow(this.card, {this.number, this.trailing, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final v = ClubView(card.snapshot, seed: card.userId);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: T.spaceMd),
        decoration: rowDecoration(),
        child: Row(children: [
          if (number != null) SizedBox(width: 30, child: Text('$number.', style: AppText.rowMuted)),
          Crest(clubId: v.clubId, name: v.clubName, size: 30, design: v.crest()),
          const SizedBox(width: T.spaceMd),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.coachName, style: AppText.rowStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(v.clubName, style: AppText.rowMuted, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          if (v.cash != null) ...[
            const Icon(Icons.payments, size: 20, color: T.conditionHigh),
            const SizedBox(width: 4),
            Text(formatMoney(v.cash!), style: AppText.rowStrong),
          ],
          if (trailing != null) ...[const SizedBox(width: T.spaceMd), trailing!],
        ]),
      ),
    );
  }
}

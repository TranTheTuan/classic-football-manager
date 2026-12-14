import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../online/club_view.dart';
import '../../game/live_match_controller.dart';
import '../../online/friends_api.dart';
import '../../online/match_snapshot.dart';
import '../../ui/kit_store_catalog.dart';
import '../../online/online_scope.dart';
import '../../online/profile_snapshot.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_dialog.dart';
import '../../ui/club_kit.dart';
import '../../ui/crest.dart';
import '../../ui/primary_button.dart';
import '../../ui/screen_header.dart';
import 'comparison_rows.dart';
import 'friends_error_text.dart';
import 'squad_comparison.dart';

/// Opens the comparison of my club with [player]'s. [relation] decides the action in the header;
/// [code] is needed to send a request to a player who is not yet a friend.
Future<void> showClubComparison(BuildContext context, {required PlayerCard player, required Relation relation, String? code}) =>
    showDialog<void>(context: context, builder: (_) => _Comparison(player, relation, code));

class _Comparison extends StatefulWidget {
  final PlayerCard player;
  final Relation relation;
  final String? code;
  const _Comparison(this.player, this.relation, this.code);

  @override
  State<_Comparison> createState() => _ComparisonState();
}

class _ComparisonState extends State<_Comparison> {
  late Relation rel = widget.relation;
  var tab = 0;
  var busy = false;

  late final theirs = ClubView(widget.player.snapshot, seed: widget.player.userId);

  Future<bool> _confirm(String title, String text, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AppDialog(
          title: title,
          content: Text(text, style: AppText.onDark, textAlign: TextAlign.center),
          actions: [
            AppButton.secondary('Cancel', expand: false, compact: true, onPressed: () => Navigator.of(c).pop(false)),
            AppButton.primary(yes, expand: false, compact: true, onPressed: () => Navigator.of(c).pop(true)),
          ],
        ),
      ) ??
      false;

  /// Runs [body] while the buttons are disabled; it answers the new relation.
  Future<void> _act(Future<Relation> Function() body) async {
    setState(() => busy = true);
    try {
      final r = await body();
      if (mounted) rel = r;
    } on FriendsFailure catch (e) {
      showFriendsError(e.error);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _add() async {
    final name = theirs.coachName;
    if (!await _confirm('Add friend', 'Send a friend request to $name?', 'Send')) return;
    await _act(() => OnlineScope.of(context).send(widget.code!));
  }

  Future<void> _accept() => _act(() async {
        await OnlineScope.of(context).acceptFrom(widget.player.userId);
        return Relation.friend;
      });

  Future<void> _cancel() async {
    if (!await _confirm('Cancel request', 'Cancel your request to ${theirs.coachName}?', 'Cancel it')) return;
    await _act(() async {
      await OnlineScope.of(context).cancelTo(widget.player.userId);
      return Relation.none;
    });
  }

  Future<void> _remove() async {
    if (!await _confirm('Remove friend', 'Remove ${theirs.coachName} from your friends?', 'Remove')) return;
    await _act(() async {
      await OnlineScope.of(context).remove(widget.player.userId);
      return Relation.none;
    });
    if (mounted && rel == Relation.none) Navigator.of(context).pop();
  }

  List<Widget> _actions() => switch (rel) {
        Relation.none => [AppButton.primary('Add friend', expand: false, compact: true, onPressed: busy || widget.code == null ? null : _add)],
        Relation.sent => [AppButton.secondary('Request sent', expand: false, compact: true, onPressed: busy ? null : _cancel)],
        Relation.received => [AppButton.primary('Accept', expand: false, compact: true, onPressed: busy ? null : _accept)],
        Relation.friend => [
            AppButton.primary('Invite to friendly', expand: false, compact: true, onPressed: busy || _friendlyBlock != null ? null : _friendly),
            const SizedBox(width: T.spaceSm),
            AppButton.secondary('Remove friend', expand: false, compact: true, onPressed: busy ? null : _remove),
          ],
      };

  late final friendSheet = parseMatchSnapshot(widget.player.snapshot);

  /// Why a friendly cannot start now, or null.
  String? get _friendlyBlock {
    final g = GameScope.of(context);
    if (friendSheet == null) return 'This friend has not published a squad you can play yet.';
    if (!g.canPlay) return 'Fix your lineup first.';
    return null;
  }

  void _friendly() {
    final g = GameScope.of(context);
    var awayKit = theirs.homeKit();
    final homeKit = g.kitFor(g.userClubId);
    // Kit clash: the friend wears the colors reversed.
    if (awayKit.body == homeKit.body) awayKit = Kit(awayKit.trim, awayKit.body, awayKit.pattern);
    g.startFriendly(friendSheet!, SideInfo(theirs.clubId, theirs.clubName, awayKit));
    final nav = Navigator.of(context);
    nav.pop();
    nav.pushNamed('/match');
  }

  String? get _stale {
    final at = widget.player.updatedAt;
    if (at == null || !theirs.published) return null;
    final days = DateTime.now().difference(at).inDays;
    return days < 1 ? null : 'Updated ${days == 1 ? '1 day' : '$days days'} ago';
  }

  @override
  Widget build(BuildContext context) {
    final mine = ClubView(buildProfileSnapshot(GameScope.of(context)), seed: GameScope.of(context).userClubId);
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: T.panelHeader,
      insetPadding: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      child: SizedBox(
        width: size.width.clamp(0, 800),
        height: size.height - 24,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(T.spaceMd, T.spaceSm, T.spaceSm, T.spaceSm),
            child: Row(children: [
              Crest(clubId: theirs.clubId, name: theirs.clubName, size: 28, design: theirs.crest()),
              const SizedBox(width: T.spaceSm),
              Expanded(child: Text(theirs.published ? theirs.clubName : theirs.coachName, style: AppText.heading, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ..._actions(),
              const SizedBox(width: T.spaceSm),
              Semantics(
                button: true,
                label: 'Close',
                child: IconButton(icon: const Icon(Icons.close_rounded, color: T.inkOnDark), onPressed: () => Navigator.of(context).pop()),
              ),
            ]),
          ),
          if (rel == Relation.friend && _friendlyBlock != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(T.spaceMd, 0, T.spaceMd, T.spaceXs),
              child: Align(alignment: Alignment.centerRight, child: Text(_friendlyBlock!, style: AppText.onDarkMuted)),
            ),
          Align(alignment: Alignment.centerLeft, child: Padding(
            padding: const EdgeInsets.only(left: T.spaceMd),
            child: DarkTabs(labels: const ['Overview', 'Squad'], selected: tab, onSelect: (i) => setState(() => tab = i), width: 120),
          )),
          Expanded(
            child: Container(
              color: T.panelRowBottom,
              padding: const EdgeInsets.all(T.spaceSm),
              child: ListView(children: [
                if (_stale != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(_stale!, style: AppText.rowMuted, textAlign: TextAlign.right)),
                if (tab == 0) ...[
                  Row(children: [
                    Expanded(child: _ClubCard(mine)),
                    const SizedBox(width: T.spaceSm),
                    Expanded(child: _ClubCard(theirs)),
                  ]),
                  const SizedBox(height: T.spaceSm),
                  OverviewRows(mine, theirs),
                ] else
                  SquadComparison.club(theirs),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Crest and shirts of one club over the coach's name.
class _ClubCard extends StatelessWidget {
  final ClubView v;
  const _ClubCard(this.v);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: T.spaceSm),
        decoration: charcoalDecoration(),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            Crest(clubId: v.clubId, name: v.clubName, size: 44, design: v.crest()),
            Row(mainAxisSize: MainAxisSize.min, children: [
              KitShirt(v.homeKit(), size: 56),
              Transform.translate(offset: const Offset(-12, 6), child: KitShirt(v.homeGk(), size: 44)),
            ]),
          ]),
          Text(v.coachName, style: barlow(T.fontBody, 800, color: T.inkOnDark), maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      );
}

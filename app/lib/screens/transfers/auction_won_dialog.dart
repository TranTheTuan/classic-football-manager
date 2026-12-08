import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/club_kit.dart';
import '../../ui/kit_store_catalog.dart';
import '../../ui/game_icon.dart';
import '../player/player_offers_tab.dart' show squadCheckText;

Future<void> showAuctionWon(BuildContext context, Player p) =>
    showDialog(context: context, builder: (_) => AuctionWonDialog(p));

/// "You won the auction!" with the player's name; says when he must wait for a squad place.
class AuctionWonDialog extends StatelessWidget {
  final Player player;
  const AuctionWonDialog(this.player, {super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final check = g.canSign(player.id);
    return Dialog(
      backgroundColor: T.stadiumNight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusLg)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(T.spaceMd),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Align(
              alignment: Alignment.topRight,
              child: Semantics(
                button: true,
                label: 'Close',
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: T.inkOnDark, size: 28),
                ),
              ),
            ),
            Text('YOU WON THE AUCTION!', textAlign: TextAlign.center, style: AppText.heading.copyWith(fontSize: 26)),
            const SizedBox(height: T.spaceMd),
            const GameIcon(GameIcons.gavel, size: 96, color: T.accentGold),
            const SizedBox(height: T.spaceMd),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: T.spaceMd, vertical: T.spaceSm),
              decoration: charcoalDecoration(raised: true),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                KitShirt(g.kitFor(g.userClubId), size: 40),
                const SizedBox(width: T.spaceSm),
                Text(player.name, style: AppText.onDark.copyWith(fontSize: T.fontHeading)),
              ]),
            ),
            const SizedBox(height: T.spaceSm),
            Text(check == SquadCheck.ok ? 'Sign him from the Transfers screen.' : squadCheckText(check),
                textAlign: TextAlign.center, style: AppText.onDarkMuted),
          ]),
        ),
      ),
    );
  }
}

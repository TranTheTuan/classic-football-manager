import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/primary_button.dart';

String squadCheckText(SquadCheck c) => switch (c) {
      SquadCheck.ok => '',
      SquadCheck.squadFull => 'Squad full: sell or release a player',
      SquadCheck.tooFew => 'Squad cannot drop below the minimum',
      SquadCheck.lastGoalkeeper => 'He is your only goalkeeper',
      SquadCheck.notFound => 'Player not found',
    };

/// Sell (paid at his value) or release (free) one of the user's players.
class PlayerOffers extends StatelessWidget {
  final Player player;
  const PlayerOffers(this.player, {super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final p = player;
    final check = g.canRemove(p.id);
    final ok = check == SquadCheck.ok;

    Future<void> confirm(String title, String body, VoidCallback action) async {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: T.stadiumNight,
          title: Text(title, style: AppText.heading),
          content: Text(body, style: AppText.onDark),
          actions: [
            AppButton.secondary('Cancel', expand: false, onPressed: () => Navigator.of(c).pop(false)),
            AppButton.primary(title, expand: false, onPressed: () => Navigator.of(c).pop(true)),
          ],
        ),
      );
      if (yes != true || !context.mounted) return;
      Navigator.of(context).pop(); // the player card: he is about to leave the club
      action();
    }

    Widget option(String title, String text, String button, VoidCallback onConfirm, String confirmText) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(T.spaceMd),
            decoration: rowDecoration(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title.toUpperCase(), style: barlow(T.fontHeading, 800, color: T.inkStrong, spacing: 0.4)),
              const SizedBox(height: T.spaceSm),
              Text(text, style: AppText.row),
              const SizedBox(height: T.spaceMd),
              AppButton.primary(button, onPressed: ok ? () => confirm(button, confirmText, onConfirm) : null),
            ]),
          ),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        option('Sell player', 'Another club pays his value of ${formatMoney(p.value)} at once.', 'Sell',
            () => g.sell(p.id), 'Sell ${p.name} for ${formatMoney(p.value)}?'),
        const SizedBox(width: T.spaceMd),
        option('Release player', 'He leaves for free. You get no money.', 'Release', () => g.release(p.id),
            'Release ${p.name}? You get no money.'),
      ]),
      if (!ok) ...[
        const SizedBox(height: T.spaceSm),
        Text(squadCheckText(check), style: AppText.onDark.copyWith(color: T.resultLoss)),
      ],
    ]);
  }
}

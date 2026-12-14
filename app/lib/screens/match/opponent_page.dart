import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/live_match_controller.dart';
import '../../online/club_view.dart';
import '../friends/squad_comparison.dart';

/// Page 1: the opponent's formation, XI and bench as they are right now.
class OpponentPage extends StatelessWidget {
  final LiveMatchController c;
  final Balance balance;
  const OpponentPage(this.c, this.balance, {super.key});

  @override
  Widget build(BuildContext context) {
    final side = c.userSide == Side.home ? Side.away : Side.home;
    final v = c.live.session.view(side);
    return SingleChildScrollView(
      child: SquadComparison(
        formation: v.formation.name,
        xi: [
          for (final p in v.pitch)
            XiPlayer.live(p.player, p.slotPos, balance, x: v.formation.slots[p.slot].x, y: v.formation.slots[p.slot].y),
        ],
        bench: [for (final p in v.bench) XiPlayer.live(p, p.primary, balance)],
      ),
    );
  }
}

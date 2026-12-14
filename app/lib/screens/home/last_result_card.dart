import 'package:material_ui/material_ui.dart';

import '../../game/game_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_card.dart';
import '../../ui/crest.dart';
import '../../ui/tag_chip.dart';

/// The user's latest finished league match. Tapping opens the full-time summary while the match
/// detail is still in memory (it is not saved).
class LastResultCard extends StatelessWidget {
  final GameController g;
  const LastResultCard(this.g, {super.key});

  @override
  Widget build(BuildContext context) {
    final r = g.lastUserResult;
    if (r == null) {
      return Panel(
        title: 'Last result',
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text('No matches played yet', style: AppText.row),
        ),
      );
    }
    final home = g.clubById(r.fixture.homeId), away = g.clubById(r.fixture.awayId);
    final mine = r.fixture.homeId == g.userClubId ? r.homeGoals : r.awayGoals;
    final theirs = r.fixture.homeId == g.userClubId ? r.awayGoals : r.homeGoals;
    final tag = mine > theirs ? TagChip.win('Win') : (mine == theirs ? const TagChip('Draw') : TagChip.danger('Loss'));
    final tappable = g.userMatch != null;
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          Expanded(child: _Team(home.id, home.name)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: charcoalDecoration(radius: T.radiusSm),
            child: Text('${r.homeGoals} – ${r.awayGoals}', style: barlow(30, 800, color: T.accentNeon, height: 1.1)),
          ),
          Expanded(child: _Team(away.id, away.name)),
        ],
      ),
    );
    return Panel(
      title: 'Last result',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Round ${r.fixture.round + 1}', style: AppText.onDarkMuted),
          const SizedBox(width: 8),
          tag,
          if (tappable) const Icon(Icons.chevron_right_rounded, color: T.inkOnDarkMuted),
        ],
      ),
      child: tappable ? InkWell(onTap: () => Navigator.of(context).pushNamed('/result'), child: body) : body,
    );
  }
}

class _Team extends StatelessWidget {
  final String id, name;
  const _Team(this.id, this.name);

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Crest(clubId: id, name: name, size: 44),
      const SizedBox(height: 4),
      Text(name.toUpperCase(), style: barlow(T.fontBody, 800), maxLines: 1, overflow: TextOverflow.ellipsis),
    ],
  );
}

import 'package:material_ui/material_ui.dart';

import '../../game/game_controller.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_card.dart';
import '../../ui/club_kit.dart';
import '../../ui/crest.dart';
import '../../ui/game_icon.dart';
import '../../ui/kit_store_catalog.dart';
import '../../ui/primary_button.dart';
import '../../ui/stadium_background.dart';
import '../../ui/star_rating.dart';
import 'home_screen.dart' show ordinal;

/// The Home screen's main card: the next match (both kits, crests, strength) with the Play round
/// button, or the season result with Start next season. It fills the screen height.
class NextMatchHero extends StatelessWidget {
  final GameController g;
  const NextMatchHero(this.g, {super.key});

  @override
  Widget build(BuildContext context) {
    if (g.isOver) return _SeasonEnd(g);
    final me = g.userClub, opp = g.opponent!;
    final home = g.isHome ? me : opp, away = g.isHome ? opp : me;
    int strength(String id) => id == me.id ? g.ownStrength : g.opponentStrength;
    return Panel(
      title: 'Next match',
      expandBody: true,
      trailing: Text('${g.isHome ? 'Home' : 'Away'} · Round ${g.round + 1}'.toUpperCase(), style: AppText.onDarkMuted),
      child: StadiumBackground(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            children: [
              Expanded(child: _Side(g, home.id, home.name, strength(home.id), me.id == home.id, away: false)),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('VS', style: barlow(40, 800, color: T.inkOnDarkMuted)),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: 200,
                    child: AppButton.primary(
                      'Play round',
                      icon: Icons.play_arrow_rounded,
                      onPressed: g.canPlay
                          ? () {
                              g.startMatch();
                              Navigator.of(context).pushNamed('/match');
                            }
                          : null,
                    ),
                  ),
                ],
              ),
              Expanded(child: _Side(g, away.id, away.name, strength(away.id), me.id == away.id, away: true)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  final GameController g;
  final String id, name;
  final int strength;
  final bool mine, away;
  const _Side(this.g, this.id, this.name, this.strength, this.mine, {required this.away});

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Flexible(
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            KitShirt(g.kitFor(id, away: away), size: 110),
            Positioned(
              bottom: -6,
              right: -26,
              child: Crest(clubId: id, name: name, size: 52),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Text(
        name.toUpperCase(),
        style: barlow(T.fontHeading + 2, 800, color: mine ? T.inkOnDark : T.inkOnDarkMuted),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      StarRating(strength, size: 20),
      Text('Strength $strength', style: AppText.onDarkMuted),
    ],
  );
}

class _SeasonEnd extends StatelessWidget {
  final GameController g;
  const _SeasonEnd(this.g);

  @override
  Widget build(BuildContext context) {
    final champ = g.clubById(g.championId!);
    return Panel(
      title: 'Season result',
      expandBody: true,
      child: StadiumBackground(
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GameIcon(GameIcons.trophyCup, size: 90, color: T.accentGold),
              const SizedBox(width: 16),
              Crest(clubId: champ.id, name: champ.name, size: 64),
              const SizedBox(width: 16),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('CHAMPIONS', style: AppText.onDarkMuted),
                  Text(champ.name.toUpperCase(), style: barlow(T.fontHeading + 8, 800, color: T.inkOnDark)),
                  Text('You finished ${ordinal(g.position)}', style: AppText.onDarkMuted),
                  const SizedBox(height: 10),
                  SizedBox(width: 220, child: AppButton.primary('Start next season', onPressed: g.startNextSeason)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

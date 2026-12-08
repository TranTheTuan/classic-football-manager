import 'package:material_ui/material_ui.dart';

import '../../game/game_controller.dart';
import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_dialog.dart';
import '../../ui/club_kit.dart';
import '../../ui/crest.dart';
import '../../ui/kit_store_catalog.dart';
import '../../ui/primary_button.dart';

/// Shirts, crests and GK shirts; all free. Items in use carry a check mark. A shirt asks
/// whether it is for home or away (taking the other slot's shirt swaps them); a crest asks to confirm.
class ClubStoreTab extends StatelessWidget {
  const ClubStoreTab({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final p = g.clubProfile;
    final shirts = shirtsFor(g.userClubId), crests = crestsFor(g.userClubId);

    Future<void> chooseSlot(String what, Kit kit, int index, ShirtSlot home, ShirtSlot away) => showDialog<void>(
          context: context,
          builder: (c) => AppDialog(
            title: what,
            stacked: true,
            content: Center(heightFactor: 1, child: KitShirt(kit, size: 80)),
            actions: [
              for (final (label, slot) in [('Use as home${home == ShirtSlot.homeGk ? ' GK' : ''}', home), ('Use as away${away == ShirtSlot.awayGk ? ' GK' : ''}', away)])
                AppButton.primary(label, compact: true, onPressed: () {
                  g.setShirt(slot, index);
                  Navigator.of(c).pop();
                }),
            ],
          ),
        );

    Future<void> confirmCrest(int index) => showDialog<void>(
          context: context,
          builder: (c) => AppDialog(
            title: 'Crest ${index + 1}',
            content: Center(heightFactor: 1, child: Crest(clubId: g.userClubId, name: g.userClub.name, size: 64, design: crests[index])),
            actions: [
              AppButton.secondary('Cancel', expand: false, compact: true, onPressed: () => Navigator.of(c).pop()),
              AppButton.primary('Use this crest', expand: false, compact: true, onPressed: () {
                g.setCrest(index);
                Navigator.of(c).pop();
              }),
            ],
          ),
        );

    Widget section(String title, List<Widget> items) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(2, T.spaceSm, 0, T.spaceXs), child: Text(title.toUpperCase(), style: AppText.heading)),
          Wrap(spacing: T.spaceSm, runSpacing: T.spaceSm, children: items),
        ]);

    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        section('Shirts', [
          for (var i = 0; i < shirts.length; i++)
            _Item('Shirt ${i + 1}', KitShirt(shirts[i], size: 52),
                tag: [if (p.homeShirt == i) 'Home', if (p.awayShirt == i) 'Away'].join(' / '),
                onTap: () => chooseSlot('Shirt ${i + 1}', shirts[i], i, ShirtSlot.home, ShirtSlot.away)),
        ]),
        section('Crests', [
          for (var i = 0; i < crests.length; i++)
            _Item('Crest ${i + 1}', Crest(clubId: g.userClubId, name: g.userClub.name, size: 44, design: crests[i]),
                tag: p.crest == i ? 'In use' : '', onTap: () => confirmCrest(i)),
        ]),
        section('GK shirts', [
          for (var i = 0; i < gkShirts.length; i++)
            _Item('GK shirt ${i + 1}', KitShirt(gkShirts[i], size: 52),
                tag: [if (p.homeGk == i) 'Home', if (p.awayGk == i) 'Away'].join(' / '),
                onTap: () => chooseSlot('GK shirt ${i + 1}', gkShirts[i], i, ShirtSlot.homeGk, ShirtSlot.awayGk)),
        ]),
      ]),
    );
  }
}

/// A light card with a picture; [tag] (non-empty when in use) shows the slot and a ticked corner.
class _Item extends StatelessWidget {
  final String label, tag;
  final Widget picture;
  final VoidCallback onTap;
  const _Item(this.label, this.picture, {required this.tag, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: tag.isNotEmpty,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: ExcludeSemantics(
            child: Container(
              width: 128,
              height: 72,
              decoration: lightCard(),
              child: Stack(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: T.spaceSm),
                  child: Row(children: [
                    picture,
                    const SizedBox(width: T.spaceSm),
                    Expanded(
                      child: Text(tag.isEmpty ? label : tag,
                          textAlign: TextAlign.right,
                          style: tag.isEmpty ? AppText.rowMuted : AppText.rowStrong,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ),
                  ]),
                ),
                if (tag.isNotEmpty) const Positioned(top: 0, right: 0, child: _InUseCorner()),
              ]),
            ),
          ),
        ),
      );
}

/// Dark triangle in the top-right corner with a tick: the item is in use.
class _InUseCorner extends StatelessWidget {
  const _InUseCorner();

  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: _Triangle(),
        child: Container(
          width: 30,
          height: 30,
          color: T.panelHeaderRaised,
          alignment: const Alignment(0.55, -0.55),
          child: const Icon(Icons.check, size: 13, color: T.inkOnDark),
        ),
      );
}

class _Triangle extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height)
    ..close();

  @override
  bool shouldReclip(_) => false;
}

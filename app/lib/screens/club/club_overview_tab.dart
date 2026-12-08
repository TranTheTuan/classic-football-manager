import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_card.dart';
import '../../ui/club_kit.dart';
import '../../ui/crest.dart';
import '../../ui/kit_store_catalog.dart';
import '../../ui/primary_button.dart';
import 'profile_fields.dart';

/// Kit shelf (home + home GK, crest, away + away GK) and the club details, editable in place.
class ClubOverviewTab extends StatefulWidget {
  const ClubOverviewTab({super.key});

  @override
  State<ClubOverviewTab> createState() => _ClubOverviewTabState();
}

class _ClubOverviewTabState extends State<ClubOverviewTab> {
  bool editing = false;
  final name = TextEditingController(), fanClub = TextEditingController(), city = TextEditingController();
  String country = '';

  @override
  void dispose() {
    name.dispose();
    fanClub.dispose();
    city.dispose();
    super.dispose();
  }

  void _edit() {
    final g = GameScope.of(context);
    name.text = g.userClub.name;
    fanClub.text = g.clubProfile.fanClub;
    city.text = g.clubProfile.city;
    country = g.clubProfile.country;
    setState(() => editing = true);
  }

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final p = g.clubProfile;
    Widget pair(Kit shirt, Kit gk) => Row(mainAxisSize: MainAxisSize.min, children: [
          KitShirt(shirt, size: 96),
          Transform.translate(offset: const Offset(-18, 8), child: KitShirt(gk, size: 72)),
        ]);
    final shelf = Container(
      height: 136,
      clipBehavior: Clip.antiAlias,
      decoration: charcoalDecoration(),
      child: CustomPaint(
        painter: _PitchMotif(),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          Semantics(label: 'Home kit', child: pair(g.kitFor(g.userClubId), g.gkKit())),
          Crest(clubId: g.userClubId, name: g.userClub.name, size: 96),
          Semantics(label: 'Away kit', child: pair(g.kitFor(g.userClubId, away: true), g.gkKit(away: true))),
        ]),
      ),
    );

    final Widget details;
    if (!editing) {
      details = Panel(
        title: 'Club details',
        trailing: Semantics(
          button: true,
          label: 'Edit club',
          child: GestureDetector(onTap: _edit, child: const Icon(Icons.edit, size: 20, color: T.accentNeon)),
        ),
        child: InfoGrid([
          ('Club level', InfoGrid.text(orDash(null))),
          ('Founded', InfoGrid.text(formatDate(g.createdMs))),
          ('Country', InfoGrid.text(orDash(p.country))),
          ('City', InfoGrid.text(orDash(p.city))),
          ('Stadium', InfoGrid.text('${g.userClub.name} Stadium')),
          ('Capacity', InfoGrid.text(orDash(null))),
          ('Coach', InfoGrid.text(g.coachProfile.name)),
          ('Fan club', InfoGrid.text(orDash(p.fanClub))),
        ]),
      );
    } else {
      final err = g.clubNameError(name.text);
      details = Panel(
        title: 'Edit club',
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          AppButton.secondary('Cancel', expand: false, compact: true, onPressed: () => setState(() => editing = false)),
          const SizedBox(width: T.spaceSm),
          AppButton.primary('Confirm',
              expand: false,
              compact: true,
              onPressed: err != null
                  ? null
                  : () {
                      g.updateClub(name: name.text, country: country, fanClub: fanClub.text, city: city.text);
                      setState(() => editing = false);
                    }),
        ]),
        child: Container(
          color: T.panelHeader,
          padding: const EdgeInsets.all(T.spaceMd),
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: ProfileField('Club name', name, maxLength: 24, error: err, onChanged: (_) => setState(() {}))),
              const SizedBox(width: T.spaceMd),
              Expanded(child: CountryField('Country', country, (c) => setState(() => country = c))),
            ]),
            const SizedBox(height: T.spaceSm),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: ProfileField('Fan club', fanClub, maxLength: 30)),
              const SizedBox(width: T.spaceMd),
              Expanded(child: ProfileField('City', city, maxLength: 24)),
            ]),
          ]),
        ),
      );
    }
    return SingleChildScrollView(child: Column(children: [shelf, const SizedBox(height: T.spaceSm), details]));
  }
}

/// Faint pitch markings (halfway line and centre circle) behind the kits.
class _PitchMotif extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = T.inkOnDark.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawLine(Offset(s.width / 2, 0), Offset(s.width / 2, s.height), p);
    canvas.drawCircle(Offset(s.width / 2, s.height / 2), s.height * 0.42, p);
  }

  @override
  bool shouldRepaint(_) => false;
}

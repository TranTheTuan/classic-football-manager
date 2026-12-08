import 'package:cfm_core/cfm_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../game/game_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/game_icon.dart';
import '../../ui/nav_rail.dart';
import '../../ui/primary_button.dart';
import '../../ui/rail_scaffold.dart';
import '../../ui/result_chip.dart';
import '../../ui/star_rating.dart';
import '../club/profile_fields.dart';

const mentalityLabels = {
  Mentality.ultraDefensive: 'Ultra defensive',
  Mentality.defensive: 'Defensive',
  Mentality.balanced: 'Balanced',
  Mentality.attacking: 'Attacking',
  Mentality.ultraAttacking: 'Ultra attacking',
};

/// The user as coach: name and nationality (editable in place) and the team at a glance.
class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key});

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  bool editing = false;
  final name = TextEditingController();
  String country = '';

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final c = g.coachProfile;
    final err = g.coachNameError(name.text);
    final form = g.lastFive;

    final Widget info = editing
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ProfileField('Coach name', name, maxLength: 24, error: err, onChanged: (_) => setState(() {})),
            const SizedBox(height: T.spaceSm),
            CountryField('Nationality', country, (v) => setState(() => country = v)),
            const SizedBox(height: T.spaceSm),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              AppButton.secondary('Cancel', expand: false, compact: true, onPressed: () => setState(() => editing = false)),
              const SizedBox(width: T.spaceSm),
              AppButton.primary('Save',
                  expand: false,
                  compact: true,
                  onPressed: err != null
                      ? null
                      : () {
                          g.updateCoach(name: name.text, country: country);
                          setState(() => editing = false);
                        }),
            ]),
          ])
        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(c.name, style: AppText.screenTitle.copyWith(color: T.inkOnDark), maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: T.spaceSm),
              Semantics(
                button: true,
                label: 'Edit coach',
                child: GestureDetector(
                  onTap: () => setState(() {
                    name.text = c.name;
                    country = c.country;
                    editing = true;
                  }),
                  child: const Icon(Icons.edit, size: 22, color: T.accentNeon),
                ),
              ),
            ]),
            const SizedBox(height: T.spaceSm),
            for (final (k, v) in [('Nationality', orDash(c.country)), ('Coach level', orDash(null)), ('Career started', formatDate(g.createdMs))])
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '$k: ', style: AppText.onDark.copyWith(fontWeight: FontWeight.w800)),
                  TextSpan(text: v, style: AppText.onDark),
                ])),
              ),
          ]);

    return RailScaffold(
      selected: NavItem.coach,
      title: 'Coach',
      icon: GameIcons.tie,
      child: SingleChildScrollView(
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(T.spaceMd),
            decoration: charcoalDecoration(),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(color: T.panelHeaderRaised, borderRadius: BorderRadius.circular(T.radiusMd)),
                child: const Center(child: GameIcon(GameIcons.tie, size: 72, color: T.inkOnDarkMuted)),
              ),
              const SizedBox(width: T.spaceLg),
              Expanded(child: info),
            ]),
          ),
          const SizedBox(height: T.spaceSm),
          InfoGrid([
            ('Team strength', Row(mainAxisSize: MainAxisSize.min, children: [
              Text('${g.ownStrength}', style: AppText.row),
              const SizedBox(width: 6),
              StarRating(g.ownStrength, size: 15),
            ])),
            ('Style', InfoGrid.text(mentalityLabels[g.tactics.mentality]!)),
            ('Form', Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 5; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: i < form.length ? ResultChip(form[i]) : const _EmptyForm(),
                ),
            ])),
            ('Association', InfoGrid.text(orDash(null))),
            ('Fan club', InfoGrid.text(orDash(g.clubProfile.fanClub))),
            ('Stadium', InfoGrid.text('${g.userClub.name} Stadium')),
            ('Favourite formation', InfoGrid.text(g.formation.name)),
          ], rowHeight: 34),
        ]),
      ),
    );
  }
}

/// A form slot with no match yet.
class _EmptyForm extends StatelessWidget {
  const _EmptyForm();

  @override
  Widget build(BuildContext context) => Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: T.panelRowBottom, borderRadius: BorderRadius.circular(T.radiusSm)),
        child: Text('-', style: AppText.rowMuted),
      );
}

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'game_icon.dart';

enum NavItem { home, squad, training, transfers, table, club, coach }

/// Charcoal left rail with seven items; the selected one gets a neon bar and icon.
class NavRail extends StatelessWidget {
  final NavItem selected;
  final ValueChanged<NavItem> onSelect;
  const NavRail({super.key, required this.selected, required this.onSelect});

  static const _labels = {NavItem.home: 'Home', NavItem.squad: 'Squad', NavItem.training: 'Training', NavItem.transfers: 'Transfers', NavItem.table: 'Table', NavItem.club: 'Club', NavItem.coach: 'Coach'};
  static const _icons = {NavItem.home: GameIcons.house, NavItem.squad: GameIcons.shirt, NavItem.training: GameIcons.whistle, NavItem.transfers: GameIcons.gavel, NavItem.table: GameIcons.trophyCup, NavItem.club: GameIcons.shield, NavItem.coach: GameIcons.tie};

  @override
  Widget build(BuildContext context) => Container(
        width: T.navRailWidth,
        decoration: BoxDecoration(color: T.panelHeader, boxShadow: raisedShadow),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final item in NavItem.values)
            Semantics(
              button: true,
              selected: item == selected,
              label: _labels[item],
              child: GestureDetector(
                onTap: () => onSelect(item),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 50, // 7 x 50 fits a 360 px landscape screen
                  decoration: BoxDecoration(
                    color: item == selected ? T.panelHeaderRaised : null,
                    border: Border(left: BorderSide(color: item == selected ? T.accentNeon : const Color(0x00000000), width: 4)),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    GameIcon(_icons[item]!, size: 22, color: item == selected ? T.accentNeon : T.inkOnDarkMuted),
                    const SizedBox(height: 1),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(_labels[item]!.toUpperCase(),
                          maxLines: 1,
                          style: barlow(T.fontCaption, 700, color: item == selected ? T.inkOnDark : T.inkOnDarkMuted, spacing: 0.5)),
                    ),
                  ]),
                ),
              ),
            ),
        ]),
      );
}

/// Slides the navigation rail over the current screen (the header logo opens it) and goes to the chosen tab.
Future<void> showNavMenu(BuildContext context, NavItem selected) {
  final nav = Navigator.of(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close menu',
    barrierColor: T.stadiumNight.withValues(alpha: 0.7),
    transitionDuration: Duration.zero,
    pageBuilder: (ctx, _, _) => Align(
      alignment: Alignment.centerLeft,
      child: Material(
        color: const Color(0x00000000),
        child: SizedBox(
          height: double.infinity,
          child: NavRail(
            selected: selected,
            onSelect: (item) {
              Navigator.of(ctx).pop();
              if (item == selected) return;
              switch (item) {
                case NavItem.home:
                  nav.pushReplacementNamed('/');
                case NavItem.squad:
                  nav.pushNamed('/squad');
                case NavItem.training:
                  nav.pushReplacementNamed('/training');
                case NavItem.transfers:
                  nav.pushReplacementNamed('/transfers');
                case NavItem.table:
                  nav.pushReplacementNamed('/table');
                case NavItem.club:
                  nav.pushReplacementNamed('/club');
                case NavItem.coach:
                  nav.pushReplacementNamed('/coach');
              }
            },
          ),
        ),
      ),
    ),
  );
}

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'game_icon.dart';

enum NavItem { home, squad, training, transfers, table, club, coach }

/// Charcoal left rail with seven items; the selected one gets a neon bar and icon.
class NavRail extends StatelessWidget {
  final NavItem selected;
  final ValueChanged<NavItem> onSelect;
  final Animation<double>? animation; // the menu opening: items fade in one after another
  const NavRail({super.key, required this.selected, required this.onSelect, this.animation});

  /// Item [i] enters over [i] * 30 ms .. [i] * 30 + 70 ms of the opening.
  Widget _enter(int i, Widget child) {
    final a = animation;
    if (a == null) return child;
    final base = T.motionBase.inMilliseconds;
    final t = CurvedAnimation(parent: a, curve: Interval(i * 30 / base, (i * 30 + 70) / base, curve: T.easeOut));
    return FadeTransition(
      opacity: t,
      child: AnimatedBuilder(animation: t, builder: (_, c) => Transform.translate(offset: Offset(-12 * (1 - t.value), 0), child: c), child: child),
    );
  }

  static const _labels = {NavItem.home: 'Home', NavItem.squad: 'Squad', NavItem.training: 'Training', NavItem.transfers: 'Transfers', NavItem.table: 'Table', NavItem.club: 'Club', NavItem.coach: 'Coach'};
  static const _icons = {NavItem.home: GameIcons.house, NavItem.squad: GameIcons.shirt, NavItem.training: GameIcons.whistle, NavItem.transfers: GameIcons.gavel, NavItem.table: GameIcons.trophyCup, NavItem.club: GameIcons.shield, NavItem.coach: GameIcons.tie};

  @override
  Widget build(BuildContext context) => Container(
        width: T.navRailWidth,
        decoration: const BoxDecoration(
          // light from the top, a lit right rim so the rail stands off the screen
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [T.panelHeaderRaised, T.panelHeader], stops: [0, 0.6]),
          border: Border(right: BorderSide(color: T.panelHeaderRaised)),
          boxShadow: raisedShadow,
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final item in NavItem.values)
            _enter(item.index, Semantics(
              button: true,
              selected: item == selected,
              label: _labels[item],
              child: GestureDetector(
                onTap: () => onSelect(item),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 50, // 7 x 50 fits a 360 px landscape screen
                  decoration: item == selected ? _selected : _groove,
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
            )),
        ]),
      );
}

/// Slides the navigation rail over the current screen (the header logo opens it) and goes to the chosen tab.
/// Unselected item: an engraved line below it (dark groove over a faint light edge).
const _groove = BoxDecoration(border: Border(top: BorderSide(color: T.panelHeaderRaised), bottom: BorderSide(color: Color(0x66000000))));

/// Selected item: square charcoal tile with the buttons' two-tone face and short shadow, and a neon bar.
final _selected = BoxDecoration(
  gradient: splitGradient(Color.lerp(T.panelHeaderRaised, T.inkOnDark, 0.1)!, T.panelHeaderRaised, T.panelHeader, 0.55),
  border: const Border(left: BorderSide(color: T.accentNeon, width: 4)),
  boxShadow: raisedShadow,
);

Future<void> showNavMenu(BuildContext context, NavItem selected) {
  final nav = Navigator.of(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close menu',
    barrierColor: T.stadiumNight.withValues(alpha: 0.7),
    transitionDuration: motion(context, T.motionBase),
    transitionBuilder: (ctx, a, _, child) => SlideTransition(
      position: Tween(begin: const Offset(-1, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: T.easeOut, reverseCurve: T.easeIn)),
      child: child,
    ),
    pageBuilder: (ctx, a, _) => Align(
      alignment: Alignment.centerLeft,
      child: Material(
        color: const Color(0x00000000),
        child: SizedBox(
          height: double.infinity,
          child: NavRail(
            selected: selected,
            animation: a,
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

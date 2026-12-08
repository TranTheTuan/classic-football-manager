import 'package:material_ui/material_ui.dart';

import 'game_icon.dart';
import 'nav_rail.dart';
import 'screen_header.dart';
import 'stadium_background.dart';

/// Screen header (its logo opens the navigation menu) and content on the stadium background; used by Home, Training, Transfers and Table.
class RailScaffold extends StatelessWidget {
  final NavItem selected;
  final String title;
  final GameIcons icon;
  final List<Widget> trailing;
  final Widget child;
  final EdgeInsets padding;
  const RailScaffold(
      {super.key,
      required this.selected,
      required this.title,
      required this.icon,
      required this.child,
      this.trailing = const [],
      this.padding = const EdgeInsets.fromLTRB(12, 10, 12, 10)});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: StadiumBackground(
          child: SafeArea(
            child: Column(children: [
              ScreenHeader(title: title, icon: icon, trailing: trailing, onMenu: () => showNavMenu(context, selected)),
              Expanded(child: Padding(padding: padding, child: child)),
            ]),
          ),
        ),
      );
}

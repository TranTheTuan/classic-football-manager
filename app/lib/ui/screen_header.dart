import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'game_icon.dart';

/// Charcoal top bar: bevelled icon tile (or back button), big neon uppercase title, trailing readouts.
class ScreenHeader extends StatelessWidget {
  final String title;
  final GameIcons icon;
  final VoidCallback? onBack;
  final VoidCallback? onMenu; // tapping the logo opens the navigation menu
  final List<Widget> trailing;
  const ScreenHeader({super.key, required this.title, required this.icon, this.onBack, this.onMenu, this.trailing = const []});

  @override
  Widget build(BuildContext context) {
    final tile = Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [T.panelRowTop, T.panelRowBottom]),
        borderRadius: BorderRadius.circular(T.radiusMd),
        border: Border.all(color: T.panelHeader, width: 2),
        boxShadow: raisedShadow,
      ),
      child: onBack != null
          ? const Icon(Icons.arrow_back_rounded, size: 28, color: T.inkStrong)
          : GameIcon(icon, size: 30, color: T.inkStrong),
    );
    return Container(
      height: T.headerHeight,
      padding: const EdgeInsets.symmetric(horizontal: T.spaceMd),
      decoration: const BoxDecoration(color: T.panelHeader, boxShadow: raisedShadow),
      child: Row(children: [
        onMenu != null
            ? Semantics(button: true, label: 'Menu', child: GestureDetector(onTap: onMenu, behavior: HitTestBehavior.opaque, child: tile))
            : onBack == null
            ? tile
            : Semantics(
                button: true, label: 'Back', child: GestureDetector(onTap: onBack, behavior: HitTestBehavior.opaque, child: tile)),
        const SizedBox(width: T.spaceMd),
        Text(title.toUpperCase(), style: AppText.screenTitle),
        const Spacer(),
        for (final w in trailing) Padding(padding: const EdgeInsets.only(left: T.spaceSm), child: w),
      ]),
    );
  }
}

/// Charcoal tabs; the selected one is lifted with a neon underline.
class DarkTabs extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;
  final double width;
  const DarkTabs({super.key, required this.labels, required this.selected, required this.onSelect, this.width = 104});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < labels.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Semantics(
              button: true,
              selected: i == selected,
              label: labels[i],
              child: GestureDetector(
                onTap: () => onSelect(i),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: width,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? T.panelHeaderRaised : T.panelHeader,
                    borderRadius: BorderRadius.circular(T.radiusSm),
                    boxShadow: edgeShadow(i == selected ? T.accentNeon : T.inkStrong, 3),
                  ),
                  child: Text(labels[i].toUpperCase(), style: AppText.tab),
                ),
              ),
            ),
          ),
      ]);
}

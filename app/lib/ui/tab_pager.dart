import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Tabs as pages: a slim band under the header shows the current tab's name on the left and one dot
/// per tab in the middle (the current one green; tap a dot to jump). Swipe sideways to change tab.
class TabPager extends StatefulWidget {
  final List<String> labels;
  final List<Widget> pages;
  final EdgeInsets pagePadding;
  final ValueChanged<int>? onChanged;
  final int initialPage;
  /// Pages whose dot carries a gold ring (something on that page needs attention).
  final Set<int> marked;
  const TabPager(
      {super.key,
      required this.labels,
      required this.pages,
      this.pagePadding = const EdgeInsets.fromLTRB(12, 8, 12, 8),
      this.onChanged,
      this.initialPage = 0,
      this.marked = const {}});

  @override
  State<TabPager> createState() => _TabPagerState();
}

class _TabPagerState extends State<TabPager> {
  late final controller = PageController(initialPage: widget.initialPage);
  late int index = widget.initialPage;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: T.spaceMd),
          color: T.panelHeaderRaised,
          child: Stack(alignment: Alignment.center, children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(widget.labels[index].toUpperCase(), style: AppText.tab.copyWith(fontSize: T.fontBody + 1)),
            ),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < widget.labels.length; i++)
                Semantics(
                  button: true,
                  selected: i == index,
                  label: widget.labels[i],
                  child: GestureDetector(
                    onTap: () => controller.jumpToPage(i),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == index ? T.accentNeon : T.inkOnDarkMuted.withValues(alpha: 0.4),
                          border: widget.marked.contains(i) ? Border.all(color: T.accentGold, width: 3) : null,
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
        Expanded(
          child: PageView(
            controller: controller,
            onPageChanged: (i) {
              setState(() => index = i);
              widget.onChanged?.call(i);
            },
            children: [for (final p in widget.pages) Padding(padding: widget.pagePadding, child: p)],
          ),
        ),
      ]);
}

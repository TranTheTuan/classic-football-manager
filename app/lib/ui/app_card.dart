import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Light grey bevelled block (the "data row" look) for stats, rows and small panels.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool highlight;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: T.spaceMd, vertical: T.spaceSm),
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) => Container(padding: padding, decoration: rowDecoration(highlight: highlight), child: child);
}

/// Charcoal header (neon uppercase title, hatch marks on the right) over a body.
class Panel extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;
  final bool expandBody;
  const Panel({super.key, required this.title, required this.child, this.trailing, this.expandBody = false});

  @override
  Widget build(BuildContext context) {
    final body = Container(
      decoration: BoxDecoration(
        color: T.panelRowBottom,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(T.radiusMd)),
        boxShadow: raisedShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: expandBody ? MainAxisSize.max : MainAxisSize.min, children: [
      PanelHeader(title, trailing: trailing),
      expandBody ? Expanded(child: body) : body,
    ]);
  }
}

class PanelHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const PanelHeader(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: T.spaceMd),
        decoration: const BoxDecoration(
          color: T.panelHeader,
          borderRadius: BorderRadius.vertical(top: Radius.circular(T.radiusMd)),
        ),
        child: CustomPaint(
          painter: _Hatch(),
          child: Row(children: [
            Expanded(child: Text(title.toUpperCase(), style: AppText.heading, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ?trailing,
          ]),
        ),
      );
}

/// Faint diagonal hatching at the right end of a charcoal header.
class _Hatch extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = T.inkOnDark.withValues(alpha: 0.05)
      ..strokeWidth = 3;
    for (var x = s.width - 90; x < s.width + 20; x += 9) {
      canvas.drawLine(Offset(x, s.height + 4), Offset(x + s.height + 8, -4), p);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

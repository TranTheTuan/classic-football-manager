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

/// Charcoal header (neon uppercase title) over a body; small radius and a short shadow.
class Panel extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;
  final bool expandBody;
  const Panel({super.key, required this.title, required this.child, this.trailing, this.expandBody = false});

  @override
  Widget build(BuildContext context) {
    final body = Container(color: T.panelRowBottom, child: child);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(borderRadius: cornerRadius, boxShadow: raisedShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: expandBody ? MainAxisSize.max : MainAxisSize.min, children: [
        PanelHeader(title, trailing: trailing),
        expandBody ? Expanded(child: body) : body,
      ]),
    );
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
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [T.panelHeaderRaised, T.panelHeader], stops: [0, 0.6]),
        ),
        child: Row(children: [
          Expanded(child: Text(title.toUpperCase(), style: AppText.heading, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ?trailing,
        ]),
      );
}

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Bevelled button with an uppercase label. Primary is green (one per screen), secondary is charcoal.
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final double height;
  final bool expand;
  final IconData? icon;

  const AppButton.primary(this.label, {super.key, this.onPressed, this.expand = true, this.icon})
      : filled = true,
        height = T.buttonHeight;

  const AppButton.secondary(this.label,
      {super.key, this.onPressed, this.expand = true, this.height = T.buttonHeight, this.icon})
      : filled = false;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final colors = !enabled
        ? const [T.panelHeaderRaised, T.panelHeader]
        : (filled ? const [T.actionTop, T.actionBottom] : const [T.panelHeaderRaised, T.panelHeader]);
    final edge = filled && enabled ? T.actionEdge : T.panelHeader;
    final fg = enabled ? T.inkOnDark : T.inkOnDarkMuted;
    final child = Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: T.spaceXl),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
        borderRadius: BorderRadius.circular(T.radiusMd),
        boxShadow: edgeShadow(edge, 3),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) Padding(padding: const EdgeInsets.only(right: 6), child: Icon(icon, size: 24, color: fg)),
        Text(label.toUpperCase(),
            style: barlow(height > 44 ? 22 : T.fontBody, 800, color: fg, spacing: 0.6).copyWith(
                shadows: filled && enabled ? [Shadow(color: T.actionEdge, offset: const Offset(0, 1.5))] : null),
            maxLines: 1),
      ]),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: expand ? SizedBox(width: double.infinity, child: child) : child,
      ),
    );
  }
}

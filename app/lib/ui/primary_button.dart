import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// Two-tone raised button with an uppercase label. Primary is green (one per screen), secondary is charcoal.
/// [compact] is the slim size for dialogs and edit forms: [T.buttonHeightCompact] high, smaller text.
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final double height;
  final bool expand;
  final IconData? icon;
  final bool compact;

  const AppButton.primary(this.label, {super.key, this.onPressed, this.expand = true, this.icon, this.compact = false})
      : filled = true,
        height = compact ? T.buttonHeightCompact : T.buttonHeight;

  const AppButton.secondary(this.label,
      {super.key, this.onPressed, this.expand = true, double? height, this.icon, this.compact = false})
      : filled = false,
        height = height ?? (compact ? T.buttonHeightCompact : T.buttonHeight);

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final (top, bottom, base) = !enabled
        ? (T.panelHeaderRaised, T.panelHeader, T.panelHeader)
        : filled
            ? (T.actionTop, T.actionTop, T.actionBottom)
            : (T.panelHeaderRaised, T.panelHeaderRaised, T.panelHeader);
    final fg = enabled ? T.inkOnDark : T.inkOnDarkMuted;
    final child = Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: compact ? T.spaceLg : T.spaceXl),
      alignment: Alignment.center,
      decoration: raisedDecoration(top, bottom, base, split: 0.55),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) Padding(padding: const EdgeInsets.only(right: 6), child: Icon(icon, size: 22, color: fg)),
        Text(label.toUpperCase(),
            style: compact
                ? barlow(T.fontLabel, 600, color: fg, spacing: 0.8)
                : barlow(height > 44 ? 20 : T.fontBody, 700, color: fg, spacing: 0.8),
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

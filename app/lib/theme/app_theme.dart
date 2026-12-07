import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Barlow Condensed at a token size and weight (500, 600, 700, 800 are bundled).
TextStyle barlow(double size, int weight, {Color color = T.inkStrong, double? height, double spacing = 0}) => TextStyle(
      fontFamily: 'Barlow Condensed',
      fontSize: size,
      fontWeight: FontWeight.values[(weight ~/ 100) - 1],
      color: color,
      height: height,
      letterSpacing: spacing,
      decoration: TextDecoration.none,
    );

abstract final class AppText {
  // On charcoal or the stadium background.
  static final screenTitle = barlow(T.fontTitle, 800, color: T.accentNeon, spacing: 0.5);
  static final heading = barlow(T.fontHeading, 800, color: T.accentNeon, spacing: 0.5);
  static final tab = barlow(T.fontLabel + 2, 700, color: T.inkOnDark, spacing: 0.5);
  static final columnHeader = barlow(T.fontLabel, 700, color: T.accentNeon, spacing: 0.4);
  static final onDark = barlow(T.fontBody, 600, color: T.inkOnDark);
  static final onDarkMuted = barlow(T.fontLabel, 600, color: T.inkOnDarkMuted);
  // On light rows.
  static final rowStrong = barlow(T.fontBody + 1, 700);
  static final row = barlow(T.fontBody, 600);
  static final rowMuted = barlow(T.fontLabel, 600, color: T.inkMuted);
  static final caption = barlow(T.fontCaption, 600, color: T.inkMuted);
  static final display = barlow(T.fontDisplay, 800, color: T.inkOnDark);
}

/// The shadow.raised token.
const raisedShadow = [BoxShadow(color: Color(0x66000000), offset: Offset(0, 2), blurRadius: 4)];

/// Light data row: grey gradient with a darker bottom edge, nearly square corners.
BoxDecoration rowDecoration({bool highlight = false}) => BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: highlight ? const [T.accentGold, T.accentGoldEdge] : const [T.panelRowTop, T.panelRowBottom],
        stops: highlight ? const [0.0, 1.6] : null,
      ),
      borderRadius: BorderRadius.circular(T.radiusSm),
      boxShadow: edgeShadow(highlight ? T.accentGoldEdge : T.panelRowEdge),
    );

/// Solid bottom edge (bevel) plus the raised drop shadow. Borders cannot mix colors with a radius.
List<BoxShadow> edgeShadow(Color edge, [double depth = 2]) =>
    [BoxShadow(color: edge, offset: Offset(0, depth)), ...raisedShadow.map((s) => s.scale(1))];

/// Charcoal bar with a faint top highlight.
BoxDecoration charcoalDecoration({double radius = T.radiusMd, bool raised = false}) => BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: raised ? const [T.panelHeaderRaised, T.panelHeader] : const [T.panelHeader, T.panelHeader],
      ),
      borderRadius: BorderRadius.circular(radius),
      boxShadow: raisedShadow,
    );

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      fontFamily: 'Barlow Condensed',
      scaffoldBackgroundColor: T.stadiumNight,
      colorScheme: const ColorScheme.dark(
        primary: T.actionBottom,
        onPrimary: T.inkOnDark,
        secondary: T.accentGold,
        onSecondary: T.inkStrong,
        surface: T.panelHeader,
        onSurface: T.inkOnDark,
        error: T.resultLoss,
        surfaceTint: Color(0x00000000),
      ),
      splashFactory: NoSplash.splashFactory,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: T.panelHeader,
        contentTextStyle: barlow(T.fontBody, 700, color: T.inkOnDark),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusMd), side: const BorderSide(color: T.accentGold, width: 2)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: T.panelHeaderRaised,
        textStyle: barlow(T.fontBody, 700, color: T.inkOnDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.radiusMd)),
      ),
    );

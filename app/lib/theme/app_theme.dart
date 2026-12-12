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

/// [d], or no time at all when the system asks for reduced motion.
Duration motion(BuildContext context, Duration d) => MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

/// Short soft drop shadow: surfaces sit just above what is behind them.
const raisedShadow = [BoxShadow(color: Color(0x66000000), offset: Offset(0, 2), blurRadius: 3)];

/// Corners: slightly rounded, never sharp, never pill-like.
const cornerRadius = BorderRadius.all(Radius.circular(T.radiusMd));

/// Two tones with a hard edge at [split]: a lighter face over a darker base strip. This is the
/// app's depth cue (with [raisedShadow]); no bevels, gloss or textures on top of it.
Gradient splitGradient(Color faceTop, Color faceBottom, Color base, [double split = 0.78]) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [faceTop, faceBottom, base, base],
      stops: [0, split, split, 1],
    );

/// A raised surface: split gradient, small radius, short shadow.
BoxDecoration raisedDecoration(Color faceTop, Color faceBottom, Color base, {double split = 0.78}) => BoxDecoration(
      gradient: splitGradient(faceTop, faceBottom, base, split),
      borderRadius: cornerRadius,
      boxShadow: raisedShadow,
    );

/// Light card (store items, header tile): near-white face over a grey base.
BoxDecoration lightCard({double split = 0.78}) => raisedDecoration(T.inkOnDark, T.panelRowTop, T.panelRowBottom, split: split);

/// Light data row: flat, square, separated from the next by a 1 px line.
BoxDecoration rowDecoration({bool highlight = false}) => BoxDecoration(
      color: highlight ? T.accentGold : T.panelRowTop,
      border: Border(bottom: BorderSide(color: highlight ? T.accentGoldEdge : T.panelRowEdge)),
    );

List<BoxShadow> edgeShadow(Color edge, [double depth = 2]) => raisedShadow;

/// Charcoal surface with a faint top-down light; [raised] is one tone lighter.
BoxDecoration charcoalDecoration({double radius = T.radiusMd, bool raised = false}) => BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: raised ? const [T.panelHeaderRaised, T.panelHeader] : const [T.panelHeaderRaised, T.panelHeader],
        stops: raised ? null : const [0, 0.35],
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

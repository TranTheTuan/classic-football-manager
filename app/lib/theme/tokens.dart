// Mirror of docs/design/design-system/tokens.json ("Stadium Night"). tokens_test.dart keeps them equal.

import 'package:flutter/animation.dart';

abstract final class T {
  // color.stadium
  static const stadiumNight = Color(0xFF081430);
  static const stadiumGlow = Color(0xFF1F44B8);
  static const stadiumLight = Color(0xFFDCE8FF);
  // color.panel
  static const panelHeader = Color(0xFF16181B);
  static const panelHeaderRaised = Color(0xFF2A2E33);
  static const panelRowTop = Color(0xFFEEF1F4);
  static const panelRowBottom = Color(0xFFCCD3DA);
  static const panelRowEdge = Color(0xFFA9B3BD);
  // color.ink
  static const inkStrong = Color(0xFF1B2025);
  static const inkMuted = Color(0xFF56616C);
  static const inkOnDark = Color(0xFFFFFFFF);
  static const inkOnDarkMuted = Color(0xFFA7B3C4);
  // color.accent
  static const accentNeon = Color(0xFF5FE04A);
  static const accentGold = Color(0xFFF5C518);
  static const accentGoldEdge = Color(0xFF9C7A00);
  // color.action
  static const actionTop = Color(0xFF5ACB3F);
  static const actionBottom = Color(0xFF2D8A1F);
  static const actionEdge = Color(0xFF1D5E13);
  // color.result
  static const resultWin = Color(0xFF2FA52F);
  static const resultDraw = Color(0xFFE0A21B);
  static const resultLoss = Color(0xFFD93636);
  static const resultInfo = Color(0xFF2F7BEA);
  // color.position
  static const positionGk = Color(0xFF5AAAF2);
  static const positionDef = Color(0xFF5CC24A);
  static const positionMid = Color(0xFFF2C230);
  static const positionFwd = Color(0xFFEC5A4E);
  // color.pitch
  static const pitchGrassLight = Color(0xFF4A9A36);
  static const pitchGrassDark = Color(0xFF3D8A2C);
  static const pitchLine = Color(0xFFE8F5E2);
  // color.condition
  static const conditionHigh = Color(0xFF5CC24A);
  static const conditionMid = Color(0xFFF2C230);
  static const conditionLow = Color(0xFFF08A24);
  // color.kit
  static const kit = [Color(0xFFD62828), Color(0xFFF7C800), Color(0xFF1D4ED8), Color(0xFFFFFFFF), Color(0xFF15803D), Color(0xFF111111), Color(0xFF7C2D12), Color(0xFF7DD3FC), Color(0xFF6D28D9), Color(0xFFF97316), Color(0xFF0F766E), Color(0xFFBE185D)];

  /// Every color token by its tokens.json path (for the equality test).
  static const byPath = {
    'color.stadium.night': stadiumNight,
    'color.stadium.glow': stadiumGlow,
    'color.stadium.light': stadiumLight,
    'color.panel.header': panelHeader,
    'color.panel.header-raised': panelHeaderRaised,
    'color.panel.row-top': panelRowTop,
    'color.panel.row-bottom': panelRowBottom,
    'color.panel.row-edge': panelRowEdge,
    'color.ink.strong': inkStrong,
    'color.ink.muted': inkMuted,
    'color.ink.on-dark': inkOnDark,
    'color.ink.on-dark-muted': inkOnDarkMuted,
    'color.accent.neon': accentNeon,
    'color.accent.gold': accentGold,
    'color.accent.gold-edge': accentGoldEdge,
    'color.action.top': actionTop,
    'color.action.bottom': actionBottom,
    'color.action.edge': actionEdge,
    'color.result.win': resultWin,
    'color.result.draw': resultDraw,
    'color.result.loss': resultLoss,
    'color.result.info': resultInfo,
    'color.position.gk': positionGk,
    'color.position.def': positionDef,
    'color.position.mid': positionMid,
    'color.position.fwd': positionFwd,
    'color.pitch.grass-light': pitchGrassLight,
    'color.pitch.grass-dark': pitchGrassDark,
    'color.pitch.line': pitchLine,
    'color.condition.high': conditionHigh,
    'color.condition.mid': conditionMid,
    'color.condition.low': conditionLow,
  };

  // dimension.spacing
  static const spaceXs = 4.0;
  static const spaceSm = 8.0;
  static const spaceMd = 12.0;
  static const spaceLg = 16.0;
  static const spaceXl = 24.0;
  // dimension.radius
  static const radiusSm = 2.0;
  static const radiusMd = 4.0;
  static const radiusLg = 8.0;
  static const radiusPill = 999.0;
  // dimension.size
  static const touchTarget = 48.0;
  static const buttonHeight = 52.0;
  static const buttonHeightCompact = 34.0;
  static const navRailWidth = 76.0;
  static const headerHeight = 56.0;
  static const rowHeight = 40.0;
  static const designWidth = 844.0;
  static const designHeight = 390.0;
  // motion
  static const motionFast = Duration(milliseconds: 180);
  static const motionBase = Duration(milliseconds: 250);
  static const motionSlow = Duration(milliseconds: 420);
  static const easeOut = Curves.easeOutCubic;
  static const easeIn = Curves.easeInCubic;
  // font.size
  static const fontDisplay = 36.0;
  static const fontTitle = 28.0;
  static const fontHeading = 20.0;
  static const fontBody = 17.0;
  static const fontLabel = 15.0;
  static const fontCaption = 13.0;
}

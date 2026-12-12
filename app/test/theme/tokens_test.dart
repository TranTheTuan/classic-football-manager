import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:cfm_app/theme/tokens.dart';
import 'package:flutter_test/flutter_test.dart';

Color hex(String s) => Color(int.parse('FF${s.substring(1)}', radix: 16));

void main() {
  final tokens = jsonDecode(File('../docs/design/design-system/tokens.json').readAsStringSync()) as Map<String, dynamic>;
  dynamic at(String path) {
    dynamic v = tokens;
    for (final k in path.split('.')) {
      v = v[k];
    }
    return v['\$value'];
  }

  double px(String path) => double.parse((at(path) as String).replaceAll('px', ''));

  test('every color token is mirrored in tokens.dart, and nothing extra', () {
    final json = <String, Color>{};
    (tokens['color'] as Map<String, dynamic>).forEach((g, v) {
      if (g.startsWith(r'$') || g == 'kit') return;
      (v as Map<String, dynamic>).forEach((k, o) {
        if (!k.startsWith(r'$')) json['color.$g.$k'] = hex(o[r'$value'] as String);
      });
    });
    expect(T.byPath, json);
  });

  test('kit palette equals tokens.json', () {
    final kits = (tokens['color']['kit'] as Map<String, dynamic>).entries.where((e) => !e.key.startsWith(r'$'));
    expect([for (final e in kits) hex(e.value[r'$value'] as String)], T.kit);
  });

  test('dimensions equal tokens.json', () {
    final dims = {
      'dimension.spacing.xs': T.spaceXs, 'dimension.spacing.sm': T.spaceSm, 'dimension.spacing.md': T.spaceMd,
      'dimension.spacing.lg': T.spaceLg, 'dimension.spacing.xl': T.spaceXl,
      'dimension.radius.sm': T.radiusSm, 'dimension.radius.md': T.radiusMd, 'dimension.radius.lg': T.radiusLg,
      'dimension.radius.pill': T.radiusPill,
      'dimension.size.touch-target': T.touchTarget, 'dimension.size.button-height': T.buttonHeight, 'dimension.size.button-height-compact': T.buttonHeightCompact,
      'dimension.size.nav-rail-width': T.navRailWidth, 'dimension.size.header-height': T.headerHeight,
      'dimension.size.row-height': T.rowHeight, 'dimension.size.design-width': T.designWidth,
      'dimension.size.design-height': T.designHeight,
      'font.size.display': T.fontDisplay, 'font.size.title': T.fontTitle, 'font.size.heading': T.fontHeading,
      'font.size.body': T.fontBody, 'font.size.label': T.fontLabel, 'font.size.caption': T.fontCaption,
    };
    dims.forEach((path, v) => expect(px(path), v, reason: path));
  });

  test('motion equals tokens.json', () {
    int ms(String path) => int.parse((at(path) as String).replaceAll('ms', ''));
    expect([ms('motion.duration.fast'), ms('motion.duration.base'), ms('motion.duration.slow')],
        [T.motionFast.inMilliseconds, T.motionBase.inMilliseconds, T.motionSlow.inMilliseconds]);
    for (final (path, c) in [('motion.curve.ease-out', T.easeOut), ('motion.curve.ease-in', T.easeIn)]) {
      expect(at(path), [c.a, c.b, c.c, c.d], reason: path);
    }
  });

  test('no color literals outside tokens.dart', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (f.path.endsWith('tokens.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('Color(0x') && !lines[i].contains('Color(0x00000000)') && !lines[i].contains('0x66000000')) {
          fail('${f.path}:${i + 1} uses a raw color: ${lines[i].trim()}');
        }
      }
    }
  });
}

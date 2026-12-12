import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';

ByteData _font(String path) => ByteData.sublistView(File(path).readAsBytesSync());

/// flutter_test renders with a boxy test font unless the app fonts are loaded explicitly.
Future<void> loadAppFonts() async {
  final barlow = FontLoader('Barlow Condensed');
  for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    barlow.addFont(Future.value(_font('assets/fonts/BarlowCondensed-$w.ttf')));
  }
  await barlow.load();
  final icons = '${Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/flutter'}'
      '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(_font(icons)))).load();
  }
}

/// Finds a Text by its content ignoring case (labels render uppercase).
Finder ft(String s) => find.byWidgetPredicate((w) => w is Text && w.data?.toLowerCase() == s.toLowerCase(), description: 'text "$s" (any case)');

/// Opens the header menu (the logo) and picks a tab.
Future<void> goTab(WidgetTester t, String label) async {
  await t.tap(find.bySemanticsLabel('Menu'));
  await t.pumpAndSettle(); // the menu slides in
  await t.tap(ft(label));
  await t.pumpAndSettle();
}

import 'dart:convert';

import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('data assets load and parse with the core', () async {
    final b = Balance.fromJson(jsonDecode(await rootBundle.loadString('assets/data/balance.json')));
    final n = NamePools.fromJson(jsonDecode(await rootBundle.loadString('assets/data/names.json')));
    expect(generateWorld(1, b, n).clubs.length, 16);
  });
}

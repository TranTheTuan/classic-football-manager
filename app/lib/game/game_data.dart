import 'dart:convert';

import 'package:cfm_core/cfm_core.dart';
import 'package:flutter/services.dart';

/// Constants, name pools and the training catalogue the core needs (loaded once at startup).
class GameData {
  final Balance balance;
  final NamePools names;
  final TrainingCatalogue training;
  const GameData(this.balance, this.names, [this.training = TrainingCatalogue.empty]);

  factory GameData.fromJson(Map<String, dynamic> balance, Map<String, dynamic> names,
          [Map<String, dynamic>? training]) =>
      GameData(Balance.fromJson(balance), NamePools.fromJson(names),
          training == null ? TrainingCatalogue.empty : TrainingCatalogue.fromJson(training));

  static Future<GameData> load([AssetBundle? bundle]) async {
    final b = bundle ?? rootBundle;
    Future<Map<String, dynamic>> read(String f) async =>
        jsonDecode(await b.loadString('assets/data/$f')) as Map<String, dynamic>;
    return GameData.fromJson(await read('balance.json'), await read('names.json'), await read('training.json'));
  }
}

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'game/game_controller.dart';
import 'game/game_data.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  final data = await GameData.load();
  // The only use of the clock: a fresh world each launch.
  final seed = DateTime.now().millisecondsSinceEpoch % 1000000;
  runApp(CfmApp(controller: GameController(data, seed: seed)));
}

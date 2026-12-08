import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'game/auto_save.dart';
import 'game/game_data.dart';
import 'game/save_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  final data = await GameData.load();
  // The web build is for development only and starts fresh every launch.
  final SaveStore store = kIsWeb ? MemorySaveStore() : FileSaveStore();
  final (game, notice) = await openGame(data, store, clock: () => DateTime.now().millisecondsSinceEpoch);
  final autoSave = AutoSave(game, store, showNotice);
  await autoSave.flush(); // a new game is saved at once, so the next launch continues it
  runApp(CfmApp(controller: game, autoSave: autoSave, notice: notice));
}

import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Where the one saved game lives.
abstract class SaveStore {
  /// The saved JSON, or null when there is no save.
  Future<String?> read();

  /// Replaces the save; a crash mid-write leaves the old save whole.
  Future<void> write(String json);

  /// Moves an unreadable save aside so it is never overwritten.
  Future<void> quarantine();
}

/// `save.json` in the app documents directory (data the app cannot recreate).
class FileSaveStore implements SaveStore {
  final Future<Directory> Function() _dir;
  final int Function() _now;
  FileSaveStore({Future<Directory> Function()? dir, int Function()? clock})
      : _dir = dir ?? getApplicationDocumentsDirectory,
        _now = clock ?? (() => DateTime.now().millisecondsSinceEpoch);

  Future<File> _file(String name) async => File('${(await _dir()).path}${Platform.pathSeparator}$name');

  @override
  Future<String?> read() async {
    final f = await _file('save.json');
    return await f.exists() ? f.readAsString() : null;
  }

  @override
  Future<void> write(String json) async {
    final tmp = await _file('save.json.tmp');
    await tmp.writeAsString(json, flush: true);
    await tmp.rename((await _file('save.json')).path);
  }

  @override
  Future<void> quarantine() async {
    final f = await _file('save.json');
    if (await f.exists()) await f.rename((await _file('save-corrupt-${_now()}.json')).path);
  }
}

/// No disk: the web build (development only) and tests.
class MemorySaveStore implements SaveStore {
  String? saved;
  final List<String> quarantined = [];
  int writes = 0;
  MemorySaveStore([this.saved]);

  @override
  Future<String?> read() async => saved;

  @override
  Future<void> write(String json) async {
    writes++;
    saved = json;
  }

  @override
  Future<void> quarantine() async {
    if (saved != null) quarantined.add(saved!);
    saved = null;
  }
}

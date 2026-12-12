import 'dart:convert';
import 'dart:io';

import 'package:cfm_app/game/auto_save.dart';
import 'package:cfm_app/game/game_controller.dart';
import 'package:cfm_app/game/game_data.dart';
import 'package:cfm_app/game/save_store.dart';
import 'package:cfm_core/cfm_core.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> j(String f) => jsonDecode(File('../data/$f').readAsStringSync());
final data = GameData.fromJson(j('balance.json'), j('names.json'), j('training.json'));
int clock() => 1700000000000;

void main() {
  test('a saved game restores state, lineup, tactics, profiles and dates', () {
    final g = GameController(data, seed: 5, clock: clock);
    g.setTactics(const Tactics(mentality: Mentality.attacking));
    g.setFormation(Formation.f433);
    g.playRound();
    g.updateClub(name: 'Hanam United', country: 'Vietnam', fanClub: 'Hanam Fans', city: 'Phu Ly');
    g.updateCoach(name: 'Tuan', country: 'Vietnam');
    g.setShirt(ShirtSlot.away, 4);
    final back = GameController.fromSave(data, jsonDecode(jsonEncode(g.toSave())) as Map<String, dynamic>, clock: clock);
    expect(jsonEncode(back.toSave()), jsonEncode(g.toSave()));
    expect([back.userClub.name, back.round, back.formation.name, back.tactics.mentality],
        ['Hanam United', 1, '4-3-3', Mentality.attacking]);
    expect([back.clubProfile.city, back.coachProfile.name, back.clubProfile.awayShirt], ['Phu Ly', 'Tuan', 4]);
  });

  test('new game defaults: England, "<club> Fans", coach Manager, created now', () {
    final g = GameController(data, seed: 5, clock: clock);
    expect([g.clubProfile.country, g.clubProfile.fanClub, g.clubProfile.city, g.coachProfile.name, g.createdMs],
        ['England', '${g.userClub.name} Fans', '', 'Manager', clock()]);
  });

  group('openGame', () {
    test('continues a save', () async {
      final g = GameController(data, seed: 5, clock: clock)..playRound();
      final store = MemorySaveStore(jsonEncode(g.toSave()));
      final (opened, notice) = await openGame(data, store, clock: clock);
      expect([opened.round, opened.seed, notice], [1, 5, null]);
    });

    test('an unreadable or unknown-version save is moved aside, never overwritten', () async {
      for (final bad in ['{not json', jsonEncode({'saveVersion': 99})]) {
        final store = MemorySaveStore(bad);
        final (opened, notice) = await openGame(data, store, clock: clock);
        expect([store.quarantined, store.saved, notice, opened.round], [
          [bad],
          null,
          unreadableSaveNotice,
          0
        ]);
      }
    });
  });

  testWidgets('auto-save writes once per burst of changes and skips unchanged saves', (t) async {
    {
      final g = GameController(data, seed: 5, clock: clock);
      final store = MemorySaveStore();
      final notices = <String>[];
      AutoSave(g, store, notices.add);
      g.setShirt(ShirtSlot.home, 2);
      g.setCrest(3);
      g.setShirt(ShirtSlot.away, 6);
      await t.pump(const Duration(milliseconds: 499));
      expect(store.writes, 0);
      await t.pump(const Duration(milliseconds: 2));
      expect(store.writes, 1);
      g.setCrest(3); // same value: notifies but the save does not change
      await t.pump(const Duration(seconds: 1));
      expect([store.writes, notices], [1, isEmpty]);
      expect((jsonDecode(store.saved!) as Map)['club']['crest'], 3);
    }
  });

  testWidgets('onSaved runs after each successful write and not after a failed one', (t) async {
    final g = GameController(data, seed: 5, clock: clock);
    final store = _FailingStore();
    var saved = 0;
    AutoSave(g, store, (_) {}, onSaved: () => saved++);
    g.setCrest(1);
    await t.pump(const Duration(seconds: 1));
    expect(saved, 0);

    final ok = MemorySaveStore();
    AutoSave(g, ok, (_) {}, onSaved: () => saved++);
    g.setCrest(2);
    await t.pump(const Duration(seconds: 1));
    expect(saved, 1);
  });

  testWidgets('a failed write shows the notice once and retries on the next change', (t) async {
    {
      final g = GameController(data, seed: 5, clock: clock);
      final store = _FailingStore();
      final notices = <String>[];
      AutoSave(g, store, notices.add);
      g.setCrest(1);
      await t.pump(const Duration(seconds: 1));
      g.setCrest(2);
      await t.pump(const Duration(seconds: 1));
      expect([store.attempts, notices], [2, [saveFailedNotice]]);
    }
  });

  test('file store: atomic write, read back, quarantine keeps the bad file', () async {
    final dir = await Directory.systemTemp.createTemp('cfm-save-');
    addTearDown(() => dir.delete(recursive: true));
    final store = FileSaveStore(dir: () async => dir, clock: clock);
    expect(await store.read(), isNull);
    await store.write('{"a":1}');
    await store.write('{"a":2}');
    expect(await store.read(), '{"a":2}');
    expect(File('${dir.path}/save.json.tmp').existsSync(), isFalse);
    await store.quarantine();
    expect(await store.read(), isNull);
    expect(File('${dir.path}/save-corrupt-${clock()}.json').readAsStringSync(), '{"a":2}');
  });
}

class _FailingStore implements SaveStore {
  int attempts = 0;
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String json) async {
    attempts++;
    throw const FileSystemException('disk full');
  }

  @override
  Future<void> quarantine() async {}
}

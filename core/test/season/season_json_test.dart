import 'dart:convert';

import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

import '../match/helpers.dart';

void main() {
  final b = loadBalance();
  SeasonState roundTrip(SeasonState s) =>
      SeasonState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
  String enc(SeasonState s) => jsonEncode(s.toJson());
  String sig(List<PlayedMatch> ms) => ms.map((m) => '${m.result.homeGoals}-${m.result.awayGoals}').join(',');

  var s = SeasonState.start(generateWorld(4, b, loadNames()).clubs, 4);
  final fresh = s;
  for (var r = 0; r < 10; r++) {
    s = playRound(s, 40, b).$1;
  }

  test('round trip is lossless at start, mid-season and season end', () {
    expect(enc(roundTrip(fresh)), enc(fresh));
    expect(enc(roundTrip(s)), enc(s));
    var done = s;
    while (!done.isOver) {
      done = playRound(done, 40, b).$1;
    }
    expect(enc(roundTrip(done)), enc(done));
  });

  test('restored state plays the next round identically', () {
    expect(sig(playRound(roundTrip(s), 40, b).$2), sig(playRound(s, 40, b).$2));
    expect(enc(playRound(roundTrip(s), 40, b).$1), enc(playRound(s, 40, b).$1));
  });

  test('rejects wrong version and malformed data', () {
    Map<String, dynamic> j() => jsonDecode(enc(s)) as Map<String, dynamic>;
    expect(() => SeasonState.fromJson(j()..['schemaVersion'] = 99), throwsFormatException);
    expect(() => SeasonState.fromJson(j()..remove('schemaVersion')), throwsFormatException);
    expect(() => SeasonState.fromJson(j()..remove('clubs')), throwsFormatException);
    expect(() => SeasonState.fromJson(j()..['round'] = 'x'), throwsFormatException);
    final bad = j();
    ((bad['clubs'] as List).first['players'] as List).first['primary'] = 'striker';
    expect(() => SeasonState.fromJson(bad), throwsFormatException);
  });
}

import 'package:cfm_core/cfm_core.dart';
import 'package:test/test.dart';

void main() {
  Mentality m(Tactics t, int own, int opp) => aiReact(t, own, opp).mentality;
  const bal = Tactics();

  test('trailing goes one step more attacking, leading one step more defensive, level unchanged', () {
    expect(m(bal, 0, 1), Mentality.attacking);
    expect(m(bal, 2, 1), Mentality.defensive);
    expect(m(bal, 1, 1), Mentality.balanced);
  });

  test('clamped at both ends and other fields kept', () {
    expect(m(const Tactics(mentality: Mentality.ultraAttacking), 0, 3), Mentality.ultraAttacking);
    expect(m(const Tactics(mentality: Mentality.ultraDefensive), 3, 0), Mentality.ultraDefensive);
    const t = Tactics(pressing: Level.high, tempo: Level.low);
    expect(aiReact(t, 0, 1).pressing, Level.high);
    expect(aiReact(t, 0, 1).tempo, Level.low);
  });
}

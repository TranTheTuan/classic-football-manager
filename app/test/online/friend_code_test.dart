import 'package:cfm_app/online/friend_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('input ignores case, spaces and dashes', () {
    expect(normaliseFriendCode(' n7tq-v6kr sh '), 'N7TQV6KRSH');
    expect(normaliseFriendCode('N7TQV6KRSH'), 'N7TQV6KRSH');
    expect(normaliseFriendCode(''), '');
  });

  test('display groups the stored code as 4-4-2', () {
    expect(formatFriendCode('N7TQV6KRSH'), 'N7TQ-V6KR-SH');
    expect(formatFriendCode('n7tq-v6kr-sh'), 'N7TQ-V6KR-SH');
    expect(formatFriendCode('AB'), 'AB');
  });
}

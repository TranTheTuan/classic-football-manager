import 'package:cfm_app/online/account_link.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('web returns to the app origin, Android to the deep link, other platforms nowhere', () {
    expect(authRedirect(web: true, origin: 'http://localhost:9090', platform: TargetPlatform.linux), 'http://localhost:9090');
    expect(authRedirect(web: false, origin: '', platform: TargetPlatform.android), 'io.cfm.app://login-callback');
    expect(authRedirect(web: false, origin: '', platform: TargetPlatform.linux), isNull);
  });
}

/// What a player types: letters and digits only, upper case (case, spaces and dashes are ignored).
String normaliseFriendCode(String input) => input.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();

/// A stored code in the groups people read aloud: `N7TQV6KRSH` -> `N7TQ-V6KR-SH`.
String formatFriendCode(String code) {
  final c = normaliseFriendCode(code);
  return [for (var i = 0; i < c.length; i += 4) c.substring(i, i + 4 > c.length ? c.length : i + 4)].join('-');
}

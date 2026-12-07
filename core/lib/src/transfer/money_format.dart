/// `5M`, `2.5M`, `1.25M`, `850K`, `999`. Millions keep up to 2 decimals (floored).
String formatMoney(int v) {
  if (v < 0) return '-${formatMoney(-v)}';
  if (v >= 1000000) {
    final whole = v ~/ 1000000, cents = v % 1000000 ~/ 10000;
    if (cents == 0) return '${whole}M';
    final d = cents.toString().padLeft(2, '0');
    return '$whole.${d.endsWith('0') ? d[0] : d}M';
  }
  if (v >= 1000) return '${v ~/ 1000}K';
  return '$v';
}

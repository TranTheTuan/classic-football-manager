// Prints match aggregates for balance tuning.
// Usage: dart run tool/match_stats.dart [matches] [awayBoost]
import '../test/match/helpers.dart';

void main(List<String> args) {
  final n = args.isNotEmpty ? int.parse(args[0]) : 2000;
  final boost = args.length > 1 ? int.parse(args[1]) : 0;
  final sw = Stopwatch()..start();
  final a = run(n, loadBalance(), loadNames(), awayBoost: boost);
  print('$a  ms/match=${(sw.elapsedMicroseconds / n / 1000).toStringAsFixed(2)}');
}

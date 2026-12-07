/// Deterministic xorshift32. Integer-only, 32-bit safe on VM and web.
/// Frozen: changing the algorithm invalidates golden vectors.
class Rng {
  static const _mask = 0xFFFFFFFF;
  int _s;

  Rng(int seed) : _s = _init(seed);

  static int _init(int seed) {
    var s = (seed & _mask) ^ 0x9E3779B9;
    if (s == 0) s = 1;
    for (var i = 0; i < 8; i++) {
      s = _step(s);
    }
    return s;
  }

  static int _step(int x) {
    x ^= (x << 13) & _mask;
    x ^= x >> 17;
    x ^= (x << 5) & _mask;
    return x & _mask;
  }

  /// Raw 32-bit output.
  int next() => _s = _step(_s);

  /// Uniform in [0, max). Uses high bits (24) so max must be <= 2^24.
  int nextInt(int max) {
    assert(max > 0 && max <= 0x1000000);
    return (next() >> 8) % max;
  }

  /// True with probability [perMille]/1000.
  bool chance(int perMille) => nextInt(1000) < perMille;

  T pick<T>(List<T> list) => list[nextInt(list.length)];

  /// In-place Fisher-Yates.
  void shuffle<T>(List<T> list) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final t = list[i];
      list[i] = list[j];
      list[j] = t;
    }
  }

  /// Independent sub-stream derived from current state and [label]; does not advance this stream.
  Rng fork(String label) {
    var s = _s;
    for (final c in label.codeUnits) {
      s = _step((s ^ c) & _mask);
      s = _step(s);
    }
    return Rng(s);
  }
}

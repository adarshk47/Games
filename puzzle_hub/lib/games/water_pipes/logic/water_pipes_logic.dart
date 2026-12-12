import 'dart:math' as math;

/// Water Connect: rotate pipe tiles so water from the tank reaches every tile
/// with no open ends. Each level is a random tree of pipes (so always
/// solvable) whose tiles are turned at random.
const int kWpLevels = 300;

/// Pipe openings, as bits.
const int kN = 1, kE = 2, kS = 4, kW = 8;

enum WpTier {
  easy(4),
  medium(6),
  hard(7),
  extreme(8);

  const WpTier(this.size);
  final int size;
}

/// Turns a tile's openings 90° clockwise [times] times.
int rotateMask(int m, [int times = 1]) {
  var x = m;
  for (var i = 0; i < times % 4; i++) {
    x = ((x << 1) | (x >> 3)) & 15;
  }
  return x;
}

class WpLevel {
  WpLevel(this.tier, this.level, this.solved, this.start, this.source);
  final WpTier tier;
  final int level;

  /// Openings of the solved board and of the scrambled start, row-major.
  final List<int> solved, start;
  final int source;

  int get size => tier.size;

  /// Fewest taps that can solve the board.
  int get minTaps {
    var n = 0;
    for (var i = 0; i < start.length; i++) {
      for (var k = 0; k < 4; k++) {
        if (rotateMask(start[i], k) == solved[i]) {
          n += k;
          break;
        }
      }
    }
    return n;
  }
}

final Map<String, WpLevel> _cache = {};

/// Deterministic level [level] (1..[kWpLevels]) of [tier].
WpLevel wpGenerate(WpTier tier, int level) {
  final n = level.clamp(1, kWpLevels);
  return _cache.putIfAbsent('${tier.name}-$n', () {
    final s = tier.size;
    final rng = math.Random(tier.index * 1000003 + n * 7919 + 31);
    final mask = List.filled(s * s, 0);
    final source = (s ~/ 2) * s + (s - 1) ~/ 2;
    // Random spanning tree grown from the tank (randomised Prim).
    final inTree = List.filled(s * s, false)..[source] = true;
    final frontier = <(int, int, int, int)>[]; // from, to, bitFrom, bitTo
    void addEdges(int i) {
      final r = i ~/ s, c = i % s;
      if (r > 0) frontier.add((i, i - s, kN, kS));
      if (c < s - 1) frontier.add((i, i + 1, kE, kW));
      if (r < s - 1) frontier.add((i, i + s, kS, kN));
      if (c > 0) frontier.add((i, i - 1, kW, kE));
    }

    addEdges(source);
    while (frontier.isNotEmpty) {
      final (a, b, ba, bb) = frontier.removeAt(rng.nextInt(frontier.length));
      if (inTree[b]) continue;
      // Avoid crosses (4 openings) so every tile still turns meaningfully.
      if (_bits(mask[a]) >= 3) continue;
      inTree[b] = true;
      mask[a] |= ba;
      mask[b] |= bb;
      addEdges(b);
    }
    // A cell missed because of the no-cross rule joins any tree neighbour.
    for (var i = 0; i < s * s; i++) {
      if (inTree[i]) continue;
      final r = i ~/ s, c = i % s;
      for (final (j, bi, bj) in [
        if (r > 0) (i - s, kN, kS),
        if (c < s - 1) (i + 1, kE, kW),
        if (r < s - 1) (i + s, kS, kN),
        if (c > 0) (i - 1, kW, kE),
      ]) {
        if (inTree[j]) {
          mask[i] |= bi;
          mask[j] |= bj;
          inTree[i] = true;
          break;
        }
      }
    }
    // Scramble: turn every tile; never leave the whole board solved.
    final start = [for (final m in mask) rotateMask(m, rng.nextInt(4))];
    if (wpSolved(s, start, source)) start[source == 0 ? 1 : 0] = rotateMask(start[source == 0 ? 1 : 0]);
    return WpLevel(tier, n, mask, start, source);
  });
}

int _bits(int m) => (m & 1) + (m >> 1 & 1) + (m >> 2 & 1) + (m >> 3 & 1);

/// Tiles water reaches from [source] through matching openings.
Set<int> wpWatered(int s, List<int> tiles, int source) {
  final seen = {source};
  final todo = [source];
  while (todo.isNotEmpty) {
    final i = todo.removeLast();
    final r = i ~/ s, c = i % s, m = tiles[i];
    for (final (bit, j, back, ok) in [
      (kN, i - s, kS, r > 0),
      (kE, i + 1, kW, c < s - 1),
      (kS, i + s, kN, r < s - 1),
      (kW, i - 1, kE, c > 0),
    ]) {
      if (ok && m & bit != 0 && tiles[j] & back != 0 && seen.add(j)) todo.add(j);
    }
  }
  return seen;
}

/// Solved when water reaches every tile and no opening leads nowhere.
bool wpSolved(int s, List<int> tiles, int source) {
  if (wpWatered(s, tiles, source).length != s * s) return false;
  for (var i = 0; i < s * s; i++) {
    final r = i ~/ s, c = i % s, m = tiles[i];
    if (m & kN != 0 && (r == 0 || tiles[i - s] & kS == 0)) return false;
    if (m & kE != 0 && (c == s - 1 || tiles[i + 1] & kW == 0)) return false;
    if (m & kS != 0 && (r == s - 1 || tiles[i + s] & kN == 0)) return false;
    if (m & kW != 0 && (c == 0 || tiles[i - 1] & kE == 0)) return false;
  }
  return true;
}

/// Stars from taps used vs the fewest possible.
int wpStars(int taps, int minTaps) => taps <= minTaps + 2 ? 3 : (taps <= minTaps * 1.5 + 4 ? 2 : 1);

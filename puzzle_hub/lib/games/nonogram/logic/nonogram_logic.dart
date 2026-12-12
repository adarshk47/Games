import 'dart:math' as math;

/// Nonogram (picture logic): number clues tell the runs of filled cells in
/// each row and column. Every level is a mirror-symmetric picture that can be
/// solved by line logic alone (no guessing).
const int kNgLevels = 300;

enum NgTier {
  easy(5, 0.6),
  medium(8, 0.58),
  hard(10, 0.55),
  extreme(12, 0.52);

  const NgTier(this.size, this.density);
  final int size;
  final double density;
}

class NgPuzzle {
  NgPuzzle(this.tier, this.level, this.solution)
      : size = tier.size,
        rows = [for (var r = 0; r < tier.size; r++) runsOf([for (var c = 0; c < tier.size; c++) solution[r * tier.size + c]])],
        cols = [for (var c = 0; c < tier.size; c++) runsOf([for (var r = 0; r < tier.size; r++) solution[r * tier.size + c]])];

  final NgTier tier;
  final int level;
  final int size;

  /// Filled cells, row-major.
  final List<bool> solution;
  final List<List<int>> rows, cols;

  bool filled(int r, int c) => solution[r * size + c];
  int get filledCount => solution.where((x) => x).length;
}

/// Runs of filled cells in a line ([0] for an empty line).
List<int> runsOf(List<bool> line) {
  final out = <int>[];
  var run = 0;
  for (final f in line) {
    if (f) {
      run++;
    } else if (run > 0) {
      out.add(run);
      run = 0;
    }
  }
  if (run > 0) out.add(run);
  return out.isEmpty ? const [0] : out;
}

final Map<String, NgPuzzle> _cache = {};

/// Deterministic, logic-solvable level [level] (1..[kNgLevels]) of [tier].
NgPuzzle ngGenerate(NgTier tier, int level) {
  final n = level.clamp(1, kNgLevels);
  return _cache.putIfAbsent('${tier.name}-$n', () {
    for (var attempt = 0; attempt < 400; attempt++) {
      final rng = math.Random(tier.index * 1000003 + n * 7919 + attempt * 104729);
      final grid = _symmetric(tier, rng);
      if (ngLineSolvable(tier.size, grid)) return NgPuzzle(tier, n, grid);
    }
    // Practically never reached: a full frame is always solvable.
    final s = tier.size;
    return NgPuzzle(tier, n, [for (var i = 0; i < s * s; i++) i ~/ s == 0 || i ~/ s == s - 1 || i % s == 0 || i % s == s - 1]);
  });
}

List<bool> _symmetric(NgTier tier, math.Random rng) {
  final s = tier.size;
  final g = List.filled(s * s, false);
  final half = (s + 1) ~/ 2;
  for (var r = 0; r < s; r++) {
    for (var c = 0; c < half; c++) {
      final v = rng.nextDouble() < tier.density;
      g[r * s + c] = v;
      g[r * s + (s - 1 - c)] = v;
    }
  }
  return g;
}

/// Whether repeated line solving fills the whole grid from the clues.
bool ngLineSolvable(int s, List<bool> solution) {
  final rows = [for (var r = 0; r < s; r++) runsOf([for (var c = 0; c < s; c++) solution[r * s + c]])];
  final cols = [for (var c = 0; c < s; c++) runsOf([for (var r = 0; r < s; r++) solution[r * s + c]])];
  // -1 unknown, 0 empty, 1 filled.
  final g = List.filled(s * s, -1);
  var changed = true;
  while (changed) {
    changed = false;
    for (var r = 0; r < s; r++) {
      final line = [for (var c = 0; c < s; c++) g[r * s + c]];
      final out = solveLine(line, rows[r]);
      if (out == null) return false;
      for (var c = 0; c < s; c++) {
        if (out[c] != g[r * s + c]) {
          g[r * s + c] = out[c];
          changed = true;
        }
      }
    }
    for (var c = 0; c < s; c++) {
      final line = [for (var r = 0; r < s; r++) g[r * s + c]];
      final out = solveLine(line, cols[c]);
      if (out == null) return false;
      for (var r = 0; r < s; r++) {
        if (out[r] != g[r * s + c]) {
          g[r * s + c] = out[r];
          changed = true;
        }
      }
    }
  }
  return !g.contains(-1);
}

/// Everything certain about [line] (-1 unknown, 0 empty, 1 filled) given its
/// [clue]: the cells that agree in every placement. Null if impossible.
List<int>? solveLine(List<int> line, List<int> clue) {
  final n = line.length;
  final runs = clue.length == 1 && clue.first == 0 ? const <int>[] : clue;
  List<int>? acc;
  final cur = List.filled(n, 0);
  void place(int i, int pos) {
    if (i == runs.length) {
      for (var k = pos; k < n; k++) {
        if (line[k] == 1) return;
      }
      if (acc == null) {
        acc = List.of(cur);
      } else {
        for (var k = 0; k < n; k++) {
          if (acc![k] != cur[k]) acc![k] = -1;
        }
      }
      return;
    }
    final len = runs[i];
    final rest = runs.skip(i + 1).fold<int>(0, (a, b) => a + b + 1);
    for (var start = pos; start + len + rest <= n; start++) {
      // Cells skipped before this run must not be filled.
      if (start > pos && line[start - 1] == 1) break;
      var ok = true;
      for (var k = start; k < start + len; k++) {
        if (line[k] == 0) {
          ok = false;
          break;
        }
      }
      if (ok && start + len < n && line[start + len] == 1) ok = false;
      if (ok) {
        for (var k = start; k < start + len; k++) {
          cur[k] = 1;
        }
        place(i + 1, start + len + 1);
        for (var k = start; k < start + len; k++) {
          cur[k] = 0;
        }
      }
    }
  }

  place(0, 0);
  final a = acc;
  if (a == null) return null;
  return [for (var k = 0; k < n; k++) line[k] != -1 ? line[k] : a[k]];
}

/// Stars: no hints and no wrong marks = 3.
int ngStars({required int hints, required int mistakes}) => hints == 0 && mistakes == 0 ? 3 : (hints + mistakes <= 2 ? 2 : 1);

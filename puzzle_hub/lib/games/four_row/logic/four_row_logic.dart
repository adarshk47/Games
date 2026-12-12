import 'dart:math' as math;

/// 4 in a Row: 7 columns × 6 rows, players drop discs into a column and the
/// first to line up four (row, column or diagonal) wins.
const int kFrCols = 7;
const int kFrRows = 6;

/// Computer strength per tier: search depth and the chance of a random move.
enum FrTier {
  easy(2, 0.35),
  medium(4, 0.1),
  hard(5, 0),
  extreme(7, 0);

  const FrTier(this.depth, this.randomness);
  final int depth;
  final double randomness;
}

class FrBoard {
  FrBoard() : cells = List.filled(kFrCols * kFrRows, 0);
  FrBoard._(this.cells);

  /// 0 empty, 1 first player (red), 2 second player (yellow). Index row * cols + col, row 0 = bottom.
  final List<int> cells;

  /// Columns played, in order (for undo and replays).
  final List<int> moves = [];

  FrBoard copy() => FrBoard._(List.of(cells))..moves.addAll(moves);

  int at(int col, int row) => cells[row * kFrCols + col];

  /// Player to move: 1 or 2.
  int get turn => moves.length.isEven ? 1 : 2;

  int height(int col) {
    for (var r = 0; r < kFrRows; r++) {
      if (at(col, r) == 0) return r;
    }
    return kFrRows;
  }

  bool canPlay(int col) => col >= 0 && col < kFrCols && height(col) < kFrRows;

  List<int> get legal => [for (var c = 0; c < kFrCols; c++) if (canPlay(c)) c];

  bool get full => moves.length >= kFrCols * kFrRows;

  /// Drops the current player's disc; returns the row it landed in.
  int play(int col) {
    final r = height(col);
    assert(r < kFrRows, 'column full');
    cells[r * kFrCols + col] = turn;
    moves.add(col);
    return r;
  }

  void undo() {
    if (moves.isEmpty) return;
    final col = moves.removeLast();
    cells[(height(col) - 1) * kFrCols + col] = 0;
  }

  static const _dirs = [(1, 0), (0, 1), (1, 1), (1, -1)];

  /// The four winning cells (col, row) if someone has won, else null.
  List<(int, int)>? winLine() {
    for (var r = 0; r < kFrRows; r++) {
      for (var c = 0; c < kFrCols; c++) {
        final p = at(c, r);
        if (p == 0) continue;
        for (final (dc, dr) in _dirs) {
          final line = [for (var k = 0; k < 4; k++) (c + dc * k, r + dr * k)];
          if (line.every((x) => x.$1 >= 0 && x.$1 < kFrCols && x.$2 >= 0 && x.$2 < kFrRows && at(x.$1, x.$2) == p)) return line;
        }
      }
    }
    return null;
  }

  /// 1 or 2 when that player has won, 0 otherwise.
  int get winner {
    final l = winLine();
    return l == null ? 0 : at(l.first.$1, l.first.$2);
  }

  bool get over => winner != 0 || full;
}

/// Whether dropping [player]'s disc in [col] makes four in a row.
bool frWinsWith(FrBoard b, int col, int player) {
  if (!b.canPlay(col)) return false;
  final t = b.copy();
  t.cells[t.height(col) * kFrCols + col] = player;
  return t.winner == player;
}

/// Isolate entry for [frBestMove]: (cells, moves, tier index).
int frBestMoveFor((List<int>, List<int>, int) args) {
  final b = FrBoard();
  for (final c in args.$2) {
    b.play(c);
  }
  return frBestMove(b, FrTier.values[args.$3]);
}

/// Picks the computer's column for the player to move.
int frBestMove(FrBoard b, FrTier tier, {math.Random? rng}) {
  final r = rng ?? math.Random();
  final legal = b.legal;
  if (legal.length == 1) return legal.first;
  final me = b.turn;
  // Always take a win, always block the opponent's win.
  final opp = me == 1 ? 2 : 1;
  for (final c in legal) {
    if (frWinsWith(b, c, me)) return c;
  }
  for (final c in legal) {
    if (frWinsWith(b, c, opp)) return c;
  }
  if (r.nextDouble() < tier.randomness) return legal[r.nextInt(legal.length)];
  var best = legal.first;
  var bestScore = -1 << 30;
  // Centre columns first: better pruning and better play.
  final order = [...legal]..sort((a, b) => (a - 3).abs().compareTo((b - 3).abs()));
  for (final c in order) {
    final t = b.copy()..play(c);
    final s = -_negamax(t, tier.depth - 1, -1 << 30, 1 << 30);
    if (s > bestScore) {
      bestScore = s;
      best = c;
    }
  }
  return best;
}

int _negamax(FrBoard b, int depth, int alpha, int beta) {
  final w = b.winner;
  if (w != 0) return -100000 - depth; // the player who just moved won
  if (b.full) return 0;
  if (depth <= 0) return _evaluate(b, b.turn);
  final order = b.legal..sort((a, c) => (a - 3).abs().compareTo((c - 3).abs()));
  var best = -1 << 30;
  for (final c in order) {
    b.play(c);
    final s = -_negamax(b, depth - 1, -beta, -alpha);
    b.undo();
    if (s > best) best = s;
    if (s > alpha) alpha = s;
    if (alpha >= beta) break;
  }
  return best;
}

/// Heuristic for [p]: centre discs and open windows of 2 / 3.
int _evaluate(FrBoard b, int p) {
  final o = p == 1 ? 2 : 1;
  var score = 0;
  for (var r = 0; r < kFrRows; r++) {
    if (b.at(3, r) == p) score += 6;
    if (b.at(3, r) == o) score -= 6;
  }
  for (var r = 0; r < kFrRows; r++) {
    for (var c = 0; c < kFrCols; c++) {
      for (final (dc, dr) in FrBoard._dirs) {
        final ec = c + dc * 3, er = r + dr * 3;
        if (ec < 0 || ec >= kFrCols || er < 0 || er >= kFrRows) continue;
        var mine = 0, theirs = 0;
        for (var k = 0; k < 4; k++) {
          final v = b.at(c + dc * k, r + dr * k);
          if (v == p) mine++;
          if (v == o) theirs++;
        }
        if (theirs == 0) score += const [0, 1, 8, 40, 0][mine];
        if (mine == 0) score -= const [0, 1, 9, 50, 0][theirs];
      }
    }
  }
  return score;
}

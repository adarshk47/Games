import 'dart:math' as math;

/// Klondike Solitaire. Cards are ints 0..51: suit = c ~/ 13 (0 ♠, 1 ♥, 2 ♦, 3 ♣),
/// rank = c % 13 + 1 (1 = A … 13 = K). Red suits are ♥ and ♦.
int cardSuit(int c) => c ~/ 13;
int cardRank(int c) => c % 13 + 1;
bool cardRed(int c) => cardSuit(c) == 1 || cardSuit(c) == 2;
const kSuitSymbols = ['♠', '♥', '♦', '♣'];
String rankLabel(int r) => switch (r) { 1 => 'A', 11 => 'J', 12 => 'Q', 13 => 'K', _ => '$r' };

/// Tiers: how many cards a draw turns over and how often the stock may be
/// gone through again (null = unlimited).
enum SolTier {
  easy(1, null),
  medium(1, 3),
  hard(3, null),
  extreme(3, 2);

  const SolTier(this.draw, this.redeals);
  final int draw;
  final int? redeals;
}

/// Where a card can sit: tableau column 0..6, foundation 0..3, or the waste.
enum PileKind { tableau, foundation, waste, stock }

class PileRef {
  const PileRef(this.kind, [this.index = 0]);
  final PileKind kind;
  final int index;

  @override
  bool operator ==(Object other) => other is PileRef && other.kind == kind && other.index == index;
  @override
  int get hashCode => kind.index * 10 + index;
}

class SolGame {
  SolGame(this.tier, int seed) {
    final deck = List.generate(52, (i) => i)..shuffle(math.Random(seed));
    var k = 0;
    for (var col = 0; col < 7; col++) {
      for (var i = 0; i <= col; i++) {
        tableau[col].add(deck[k++]);
      }
      faceUp[col] = col; // only the last card is face up
    }
    stock.addAll(deck.sublist(k));
  }

  SolGame._copy(this.tier);

  final SolTier tier;
  final List<List<int>> tableau = List.generate(7, (_) => <int>[]);

  /// Index of the first face-up card in each tableau column.
  final List<int> faceUp = List.filled(7, 0);
  final List<List<int>> foundations = List.generate(4, (_) => <int>[]);
  final List<int> stock = [];
  final List<int> waste = [];
  int redealsUsed = 0;
  int moves = 0;

  SolGame copy() {
    final g = SolGame._copy(tier);
    for (var i = 0; i < 7; i++) {
      g.tableau[i].addAll(tableau[i]);
      g.faceUp[i] = faceUp[i];
    }
    for (var i = 0; i < 4; i++) {
      g.foundations[i].addAll(foundations[i]);
    }
    g.stock.addAll(stock);
    g.waste.addAll(waste);
    g.redealsUsed = redealsUsed;
    g.moves = moves;
    return g;
  }

  bool get won => foundations.every((f) => f.length == 13);

  bool get canRedeal => stock.isEmpty && waste.isNotEmpty && (tier.redeals == null || redealsUsed < tier.redeals!);

  /// Turns over [tier.draw] cards, or puts the waste back as the stock.
  /// Returns false when nothing can be drawn.
  bool draw() {
    if (stock.isEmpty) {
      if (!canRedeal) return false;
      stock.addAll(waste.reversed);
      waste.clear();
      redealsUsed++;
      moves++;
      return true;
    }
    for (var i = 0; i < tier.draw && stock.isNotEmpty; i++) {
      waste.add(stock.removeLast());
    }
    moves++;
    return true;
  }

  bool canOnFoundation(int card, int f) {
    final pile = foundations[f];
    if (pile.isEmpty) return cardRank(card) == 1;
    return cardSuit(pile.last) == cardSuit(card) && cardRank(card) == cardRank(pile.last) + 1;
  }

  bool canOnTableau(int card, int col) {
    final pile = tableau[col];
    if (pile.isEmpty) return cardRank(card) == 13;
    final top = pile.last;
    return cardRed(top) != cardRed(card) && cardRank(card) == cardRank(top) - 1;
  }

  /// Cards that move together when picking [from] at [index] (a run).
  List<int> runFrom(PileRef from, int index) => switch (from.kind) {
        PileKind.tableau => tableau[from.index].sublist(index),
        PileKind.waste => waste.isEmpty ? const [] : [waste.last],
        PileKind.foundation => foundations[from.index].isEmpty ? const [] : [foundations[from.index].last],
        PileKind.stock => const [],
      };

  /// Moves the run starting at [index] of [from] to [to] if legal.
  bool move(PileRef from, int index, PileRef to) {
    final run = runFrom(from, index);
    if (run.isEmpty || from == to) return false;
    if (from.kind == PileKind.tableau && index < faceUp[from.index]) return false;
    final ok = switch (to.kind) {
      PileKind.foundation => run.length == 1 && canOnFoundation(run.first, to.index),
      PileKind.tableau => canOnTableau(run.first, to.index),
      _ => false,
    };
    if (!ok) return false;
    switch (from.kind) {
      case PileKind.tableau:
        final col = tableau[from.index];
        col.removeRange(index, col.length);
        // Turn the new top card face up.
        if (faceUp[from.index] >= col.length) faceUp[from.index] = col.isEmpty ? 0 : col.length - 1;
      case PileKind.waste:
        waste.removeLast();
      case PileKind.foundation:
        foundations[from.index].removeLast();
      case PileKind.stock:
        return false;
    }
    if (to.kind == PileKind.tableau) {
      if (tableau[to.index].isEmpty) faceUp[to.index] = 0;
      tableau[to.index].addAll(run);
    } else {
      foundations[to.index].addAll(run);
    }
    moves++;
    return true;
  }

  /// One-tap play: the best place for the card at [index] of [from]
  /// (foundation first for a single card, then a tableau column that is not
  /// an empty one when another fits). Null when it cannot move.
  PileRef? bestTarget(PileRef from, int index) {
    final run = runFrom(from, index);
    if (run.isEmpty) return null;
    if (from.kind == PileKind.tableau && index < faceUp[from.index]) return null;
    if (run.length == 1 && from.kind != PileKind.foundation) {
      for (var f = 0; f < 4; f++) {
        if (canOnFoundation(run.first, f)) return PileRef(PileKind.foundation, f);
      }
    }
    PileRef? empty;
    for (var c = 0; c < 7; c++) {
      if (from.kind == PileKind.tableau && from.index == c) continue;
      if (!canOnTableau(run.first, c)) continue;
      if (tableau[c].isEmpty) {
        // A king already at the bottom of its column gains nothing.
        if (from.kind == PileKind.tableau && index == 0) continue;
        empty ??= PileRef(PileKind.tableau, c);
        continue;
      }
      return PileRef(PileKind.tableau, c);
    }
    return empty;
  }

  /// All face-up and no stock or waste left: the rest can be played home.
  bool get canAutoFinish => stock.isEmpty && waste.isEmpty && [for (var c = 0; c < 7; c++) faceUp[c] == 0 || tableau[c].isEmpty].every((x) => x);

  /// Plays one card home (lowest first). False when none can go.
  bool autoStep() {
    var best = -1, bestRank = 99;
    for (var c = 0; c < 7; c++) {
      final col = tableau[c];
      if (col.isEmpty) continue;
      for (var f = 0; f < 4; f++) {
        if (canOnFoundation(col.last, f) && cardRank(col.last) < bestRank) {
          best = c;
          bestRank = cardRank(col.last);
        }
      }
    }
    if (best < 0) return false;
    final card = tableau[best].last;
    for (var f = 0; f < 4; f++) {
      if (canOnFoundation(card, f)) return move(PileRef(PileKind.tableau, best), tableau[best].length - 1, PileRef(PileKind.foundation, f));
    }
    return false;
  }

  /// Any move left at all (including drawing)?
  bool get hasAnyMove {
    if (stock.isNotEmpty || canRedeal) return true;
    if (waste.isNotEmpty && bestTarget(const PileRef(PileKind.waste), 0) != null) return true;
    for (var c = 0; c < 7; c++) {
      final col = tableau[c];
      for (var i = faceUp[c]; i < col.length; i++) {
        if (bestTarget(PileRef(PileKind.tableau, c), i) != null) return true;
      }
    }
    return false;
  }

  /// Stars: fewer moves is better (a typical win takes 120-200 moves).
  int stars() => moves <= 130 ? 3 : (moves <= 190 ? 2 : 1);
}

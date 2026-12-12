import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/rewards.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:puzzle_hub/games/solitaire/logic/solitaire_logic.dart';
import 'package:puzzle_hub/games/solitaire/solitaire_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('deal: 28 cards in 7 columns, 24 in stock, every card once', () {
    final g = SolGame(SolTier.easy, 42);
    expect([for (final c in g.tableau) c.length], [1, 2, 3, 4, 5, 6, 7]);
    expect(g.stock.length, 24);
    final all = {...g.stock, for (final c in g.tableau) ...c};
    expect(all.length, 52);
    expect(g.faceUp, [0, 1, 2, 3, 4, 5, 6]);
  });

  test('rules: alternate colours down, kings to empty, aces home', () {
    final g = SolGame(SolTier.easy, 1);
    for (var i = 0; i < 7; i++) {
      g.tableau[i].clear();
      g.faceUp[i] = 0;
    }
    g.stock.clear();
    g.tableau[0].add(12); // K♠
    g.tableau[1].add(13 + 11); // Q♥
    expect(g.canOnTableau(13 + 11, 0), isTrue);
    expect(g.canOnTableau(26 + 11, 0), isTrue); // Q♦
    expect(g.canOnTableau(39 + 11, 0), isFalse); // Q♣ same colour
    expect(g.canOnTableau(12, 2), isTrue); // king to empty
    expect(g.move(const PileRef(PileKind.tableau, 1), 0, const PileRef(PileKind.tableau, 0)), isTrue);
    expect(g.tableau[0].length, 2);
    g.waste.add(0); // A♠
    expect(g.bestTarget(const PileRef(PileKind.waste), 0), const PileRef(PileKind.foundation, 0));
  });

  test('draw 3 and limited passes', () {
    final g = SolGame(SolTier.extreme, 7);
    expect(g.draw(), isTrue);
    expect(g.waste.length, 3);
    while (g.stock.isNotEmpty) {
      g.draw();
    }
    expect(g.draw(), isTrue); // pass 1
    while (g.stock.isNotEmpty) {
      g.draw();
    }
    expect(g.draw(), isTrue); // pass 2
    while (g.stock.isNotEmpty) {
      g.draw();
    }
    expect(g.draw(), isFalse);
  });

  testWidgets('screen deals and draws', (t) async {
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
    Rewards.reload();
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: SolitaireScreen()));
    await t.tap(find.byKey(const ValueKey('sol_tier_easy')));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byKey(const ValueKey('sol_stock')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('sol_waste_top')), findsOneWidget);
    expect(find.text('1 moves'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });
}

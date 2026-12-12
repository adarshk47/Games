import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:puzzle_hub/core/rewards.dart';
import 'package:puzzle_hub/games/four_row/four_row_screen.dart';
import 'package:puzzle_hub/games/four_row/logic/four_row_logic.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('drops stack, four in a row wins, undo restores', () {
    final b = FrBoard();
    for (final c in [0, 1, 0, 1, 0, 1]) {
      b.play(c);
    }
    expect(b.winner, 0);
    b.play(0); // red: four in column 0
    expect(b.winner, 1);
    expect(b.winLine()!.length, 4);
    b.undo();
    expect(b.winner, 0);
    expect(b.height(0), 3);
  });

  test('computer takes a win and blocks a loss on every level', () {
    for (final t in FrTier.values) {
      // Yellow (computer) to move with three in column 6: must win there.
      final w = FrBoard();
      for (final c in [0, 6, 1, 6, 0, 6, 1]) {
        w.play(c);
      }
      expect(frBestMove(w, t, rng: math.Random(1)), 6, reason: '${t.name} win');
      // Red threatens 0-1-2 → computer must block column 3.
      final bl = FrBoard();
      for (final c in [0, 6, 1, 6, 2]) {
        bl.play(c);
      }
      expect(frBestMove(bl, t, rng: math.Random(1)), 3, reason: '${t.name} block');
    }
  });

  testWidgets('two players: red wins in a column', (t) async {
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
    Rewards.reload();
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: FourRowScreen()));
    await t.tap(find.byKey(const ValueKey('fr_friends')));
    await t.pump(const Duration(seconds: 1));
    for (final c in [3, 4, 3, 4, 3, 4, 3]) {
      await t.tap(find.byKey(ValueKey('fr_col_$c')));
      await t.pump(const Duration(milliseconds: 400));
    }
    await t.pump(const Duration(seconds: 2));
    // The result dialog covers the board; read the status line behind it.
    expect(t.widget<Text>(find.byKey(const ValueKey('fr_status'), skipOffstage: false)).data, 'Red wins!');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });
}

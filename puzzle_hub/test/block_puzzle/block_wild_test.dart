import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/rewards.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:puzzle_hub/games/block_puzzle/block_puzzle_screen.dart';
import 'package:puzzle_hub/games/block_puzzle/logic/block_logic.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

/// Medium board with no room for the 2x2 pieces: rows of single gaps.
BlockGame _stuck() {
  final grid = [
    for (var r = 0; r < 8; r++) [for (var c = 0; c < 8; c++) (r == 0 && c < 4) || (r > 0 && c == r) ? -1 : 1],
  ];
  final g = BlockGame.custom(Tier.medium, grid, rng: Random(5));
  final sq = Piece(const [(0, 0), (0, 1), (1, 0), (1, 1)], 2);
  g.tray = [sq, sq, sq];
  g.over = g.isGameOver;
  return g;
}

int _play(double assist, int seed) {
  final g = BlockGame(Tier.medium, rng: Random(seed), assist: assist);
  for (var i = 0; i < 400 && !g.over; i++) {
    final b = g.bestPlacement();
    if (b == null) break;
    g.place(b.$1, b.$2, b.$3);
  }
  return g.score;
}

void main() {
  test('wild card: one stroke of touching empty cells, once per game', () {
    final g = _stuck();
    expect(g.over && g.wildReady, isTrue);
    expect(g.playWild(const [(0, 0), (0, 2)]), isNull, reason: 'gap in the stroke');
    expect(g.playWild(const [(0, 4)]), isNull, reason: 'filled cell');
    expect(g.wildReady, isTrue, reason: 'a wrong stroke does not use it up');
    final res = g.playWild(const [(0, 0), (0, 1), (0, 2), (0, 3)])!;
    expect(res.rows, [0], reason: 'the drawn block completes the top row');
    expect(g.wildUsed, isTrue);
    expect(g.isGameOver, isFalse, reason: 'the game goes on');
    expect(g.playWild(const [(0, 0)]), isNull);
  });

  test('a stuck game with its wild card left survives save and load', () {
    final back = BlockGame.fromJson(Tier.medium, jsonDecode(jsonEncode(_stuck().toJson())) as Map<String, dynamic>)!;
    expect(back.wildReady, isTrue);
  });

  test('help: every fourth game is generous, weak runs get more', () {
    expect(BlockGame.assistFor([100, 100, 100], 1000, 8), greaterThan(BlockGame.assistFor([900, 800, 900], 1000, 8)));
    expect(BlockGame.assistFor([900, 800, 900], 1000, 11), 0.85);
    double avg(double a) => [for (var s = 0; s < 30; s++) _play(a, s)].reduce((x, y) => x + y) / 30;
    final none = avg(0), some = avg(0.3), lots = avg(0.85);
    // ignore: avoid_print
    print('AVG none=$none some=$some lots=$lots');
    expect(some, greaterThan(none));
    expect(lots, greaterThan(some));
  });

  testWidgets('drawing on the board plays the wild card', (t) async {
    SharedPreferences.setMockInitialValues({'block.medium.save': jsonEncode(_stuck().toJson())});
    await Storage.init();
    Storage.userPrefix = '';
    await Storage.setString('block.medium.save', jsonEncode(_stuck().toJson()));
    Rewards.reload();
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: BlockPuzzleScreen()));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Medium'));
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('bp_wild')), findsOneWidget);
    final o = t.getTopLeft(find.byKey(const ValueKey('bp_board')));
    final cell = (t.getSize(find.byKey(const ValueKey('bp_board'))).width - 12) / 8;
    Offset at(int r, int c) => o + Offset(6 + (c + 0.5) * cell, 6 + (r + 0.5) * cell);
    final f = await t.startGesture(at(0, 0));
    await f.moveTo(at(0, 3)); // one fast swipe must not skip cells
    await t.pump();
    expect(find.textContaining('4/9'), findsOneWidget);
    await f.up();
    await t.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('bp_wild')), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });
}

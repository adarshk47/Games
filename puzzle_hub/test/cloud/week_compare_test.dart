import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/cloud/leaderboard_screen.dart';
import 'package:puzzle_hub/core/cloud/leaderboard_service.dart';
import 'package:puzzle_hub/core/cloud/week_score.dart';
import 'package:puzzle_hub/core/i18n/i18n.dart';
import 'package:puzzle_hub/core/rewards.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
    Storage.userPrefix = 'u_';
    I18n.lang.value = AppLang.en;
  });

  test('the game played most this week', () {
    expect(WeekScore.topGame(), isNull);
    Rewards.onGameEnd('ludo', won: true);
    Rewards.onGameEnd('arrow_maze');
    Rewards.onGameEnd('arrow_maze');
    Rewards.onLevelComplete('sudoku', 'easy-1', stars: 3);
    expect(WeekScore.playsOf('arrow_maze'), 2);
    expect(WeekScore.topGame(), 'arrow_maze');
    expect(WeekScore.read().plays, 4);
    // Another player on the same phone has a card of their own.
    Storage.userPrefix = 'v_';
    expect(WeekScore.topGame(), isNull);
  });

  test('only clean game ids are stored', () {
    expect(entryData(name: 'A', score: 1, game: 'arrow_maze')['game'], 'arrow_maze');
    expect(entryData(name: 'A', score: 1, game: 'Bad Id!').containsKey('game'), isFalse);
    expect(entryData(name: 'A', score: 1).containsKey('game'), isFalse);
    expect(validGameId(5), isNull);
  });

  for (final rank in [1, 3]) {
    testWidgets('compare card when I am #$rank', (t) async {
      t.view.physicalSize = const Size(320, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      Rewards.onGameEnd('arrow_maze');
      final top = [
        const LeaderEntry(uid: 'a', name: 'Asha', score: 300, game: 'ludo'),
        const LeaderEntry(uid: 'b', name: 'Binod', score: 200, game: 'ludo'),
        const LeaderEntry(uid: 'c', name: 'Chetan', score: 100, game: 'sudoku'),
        const LeaderEntry(uid: 'd', name: 'Divya', score: 50),
      ];
      final me = top[rank - 1];
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: WeekCompare(page: LeaderboardPage(top: top, mine: me, myRank: rank), me: me.uid)),
        ),
      ));
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull);
      if (rank == 1) {
        expect(find.text('You lead Binod by 100 points'), findsOneWidget);
        expect(find.textContaining('100%'), findsOneWidget);
      } else {
        expect(find.text('101 more points to pass Binod'), findsOneWidget);
        expect(find.textContaining('33%'), findsOneWidget);
      }
      expect(find.textContaining('Arrow Maze'), findsOneWidget);
      expect(find.textContaining('Most played by these players: 🎲'), findsOneWidget);
    });
  }

  testWidgets('compare card fits in every language', (t) async {
    t.view.physicalSize = const Size(320, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Rewards.onGameEnd('raja_mantri');
    for (final l in AppLang.values) {
      I18n.lang.value = l;
      await t.pumpWidget(MaterialApp(
        key: ValueKey(l),
        home: Scaffold(
          body: SingleChildScrollView(
            child: WeekCompare(
              page: const LeaderboardPage(top: [
                LeaderEntry(uid: 'a', name: 'A very long player name', score: 999, game: 'business'),
                LeaderEntry(uid: 'm', name: 'Me', score: 10),
              ], mine: LeaderEntry(uid: 'm', name: 'Me', score: 10), myRank: 2),
              me: 'm',
            ),
          ),
        ),
      ));
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull, reason: l.code);
    }
  });
}

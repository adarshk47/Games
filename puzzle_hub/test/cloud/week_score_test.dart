import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/cloud/leaderboard_screen.dart';
import 'package:puzzle_hub/core/cloud/leaderboard_service.dart';
import 'package:puzzle_hub/core/cloud/sync_merge.dart';
import 'package:puzzle_hub/core/cloud/week_score.dart';
import 'package:puzzle_hub/core/i18n/i18n.dart';
import 'package:puzzle_hub/core/rewards.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
    Storage.userPrefix = '';
  });
  tearDown(() => WeekScore.clock = DateTime.now);

  // 21 Dec 2026 is a Monday; 00:00 in India = 18:30 UTC on Sunday.
  final monday = DateTime.utc(2026, 12, 20, 18, 30);

  test('a week runs from Monday 00:00 to Sunday 24:00, India time', () {
    final before = monday.subtract(const Duration(seconds: 1));
    expect(WeekScore.id(now: before), '20261214');
    expect(WeekScore.today(now: before), 6);
    expect(WeekScore.id(now: monday), '20261221');
    expect(WeekScore.today(now: monday), 0);
    expect(WeekScore.left(now: monday), const Duration(days: 7));
    expect(WeekScore.left(now: before), const Duration(seconds: 1));
    // Over the new year, and last week's board.
    expect(WeekScore.id(now: DateTime.utc(2027, 1, 2)), '20261228');
    expect(WeekScore.id(now: DateTime.utc(2027, 1, 5), offset: -1), '20261228');
  });

  test('games of every kind count, and Monday starts at 0', () {
    WeekScore.clock = () => monday.add(const Duration(hours: 5));
    Rewards.onGameEnd('ludo', won: true);
    Rewards.onGameEnd('game_2048', score: 900);
    Rewards.onLevelComplete('sudoku', 'sudoku.test.1', stars: 3);
    Rewards.onLevelComplete('sudoku', 'sudoku.test.1', stars: 3); // replay
    var w = WeekScore.read();
    expect(w.plays, 4);
    expect(w.wins, 3);
    expect(w.stars, 3);
    expect(w.points, 20 + 12 + 2 + 21 + 2);
    expect(w.dayCount, 1);

    WeekScore.clock = () => monday.add(const Duration(days: 2));
    Rewards.onGameEnd('ludo');
    w = WeekScore.read();
    expect(w.dayCount, 2);
    expect(w.playedOn(2), isTrue);

    WeekScore.clock = () => monday.add(const Duration(days: 7));
    expect(WeekScore.read().points, 0);
    expect(WeekScore.read(offset: -1).points, w.points);
    expect(weekBoard().id, 'weekly_20261228');
    expect(weekBoard(offset: -1).id, 'weekly_20261221');
  });

  test('two phones: highest values, all days, only the two newest weeks', () {
    final m = SyncMerge.merge(
      local: {'week.20261221.points': 50, 'week.20261221.days': 1, 'week.20261207.points': 9},
      remote: {'week.20261221.points': 80, 'week.20261221.days': 4, 'week.20261214.points': 7},
    ).values;
    expect(m, {'week.20261221.points': 80, 'week.20261221.days': 5, 'week.20261214.points': 7});
  });

  for (final lang in AppLang.values) {
    testWidgets('scorecard fits a small phone (${lang.name})', (t) async {
      t.view.physicalSize = const Size(320, 700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      I18n.lang.value = lang;
      addTearDown(() => I18n.lang.value = AppLang.values.first);
      expect(tr('cloud.week.days').split(' '), hasLength(7));
      WeekScore.clock = () => monday.add(const Duration(days: 3));
      WeekScore.record(won: true, stars: 3);
      await t.pumpWidget(const MaterialApp(home: LeaderboardScreen(week: true)));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('week_card')), findsOneWidget);
      expect(find.text('41'), findsOneWidget);
      expect(find.byKey(const ValueKey('lb_pick_board')), findsNothing);
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const ValueKey('lb_all_time')));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('lb_pick_board')), findsOneWidget);
      expect(find.byKey(const ValueKey('week_card')), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}

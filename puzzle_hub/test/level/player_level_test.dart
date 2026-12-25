import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/i18n/i18n.dart';
import 'package:puzzle_hub/core/level/level_ui.dart';
import 'package:puzzle_hub/core/level/player_level.dart';
import 'package:puzzle_hub/core/rewards.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fresh([Map<String, Object> prefs = const {}]) async {
  SharedPreferences.setMockInitialValues(prefs);
  await Storage.init();
  Storage.userPrefix = '';
  PlayerLevel.recheck();
}

void main() {
  setUp(() async {
    await _fresh();
    I18n.lang.value = AppLang.en;
  });

  test('the level curve grows and ends at 100', () {
    expect(PlayerLevel.totalFor(1), 0);
    for (var l = 2; l <= PlayerLevel.maxLevel; l++) {
      expect(PlayerLevel.totalFor(l), greaterThan(PlayerLevel.totalFor(l - 1)));
      expect(PlayerLevel.levelFor(PlayerLevel.totalFor(l)), l);
      expect(PlayerLevel.levelFor(PlayerLevel.totalFor(l) - 1), l - 1);
    }
    expect(PlayerLevel.levelFor(1 << 30), 100);
    // About 300 XP a day: level 10 within a week, 100 takes most of a year.
    expect(PlayerLevel.totalFor(10), inInclusiveRange(900, 2100));
    expect(PlayerLevel.totalFor(100), inInclusiveRange(60000, 100000));
    expect(PlayerLevel.titleFor(1).id, 'newbie');
    expect(PlayerLevel.titleFor(34).id, 'puzzle_master');
    expect(PlayerLevel.titleFor(100).id, 'master_g');
    expect(PlayerLevel.nextTitle(100), isNull);
  });

  test('XP per game; a new level pays coins once', () {
    expect(PlayerLevel.xpFor(won: false), 10);
    expect(PlayerLevel.xpFor(won: true, stars: 3), 40);
    expect(PlayerLevel.xpFor(won: true, stars: 3, replay: true), 25);
    final c0 = Rewards.coins.value;
    final ups = <LevelUp>[];
    final sub = PlayerLevel.levelUps.listen(ups.add);
    Rewards.onGameEnd('ludo', won: true); // 10 + 15 + 20 (first of the day)
    expect(PlayerLevel.xp, 45);
    Rewards.onGameEnd('ludo');
    expect(PlayerLevel.xp, 55, reason: 'the day bonus only once');
    while (PlayerLevel.level < 3) {
      Rewards.onLevelComplete('sudoku', 'easy-${PlayerLevel.xp}', stars: 3);
    }
    expect(PlayerLevel.level, 3);
    expect(Storage.getInt('player.level'), 3);
    return Future<void>.delayed(Duration.zero, () {
      expect([for (final u in ups) u.level], [2, 3]);
      expect(ups.first.coins, PlayerLevel.coinsFor(2));
      expect(Rewards.coins.value - c0, greaterThanOrEqualTo(PlayerLevel.coinsFor(2) + PlayerLevel.coinsFor(3)));
      sub.cancel();
    });
  });

  test('old records count, without coins; deleting records never lowers XP', () async {
    await _fresh({'rec.ludo.plays': 100, 'rec.ludo.wins': 40, 'rec.ludo.t.easy.plays': 99, 'sudoku.stars.easy-1': 3, 'name': 'x'});
    expect(PlayerLevel.historyXp(), 100 * 10 + 40 * 15 + 3 * 5);
    expect(PlayerLevel.xp, 1615);
    expect(Storage.getInt('player.level'), PlayerLevel.level, reason: 'those levels are already seen');
    final ups = <LevelUp>[];
    final sub = PlayerLevel.levelUps.listen(ups.add);
    await Rewards.resetRecords('ludo');
    PlayerLevel.recheck();
    expect(PlayerLevel.xp, 1615);
    // Records arriving from the cloud raise it again.
    await Storage.setInt('rec.chess.plays', 500);
    expect(PlayerLevel.xp, 1615, reason: 'checked once per session');
    PlayerLevel.recheck();
    expect(PlayerLevel.xp, PlayerLevel.historyXp());
    await Future<void>.delayed(Duration.zero);
    expect(ups, isEmpty);
    await sub.cancel();
  });

  test('every player on the phone has their own level', () async {
    Storage.userPrefix = 'a_';
    Rewards.onGameEnd('ludo', won: true);
    Storage.userPrefix = 'b_';
    expect(PlayerLevel.xp, 0);
    Storage.userPrefix = 'a_';
    expect(PlayerLevel.xp, 45);
  });

  testWidgets('level card, chip and screen fit in every language', (t) async {
    await _fresh({'rec.ludo.plays': 3000, 'rec.ludo.wins': 1200});
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final l in AppLang.values) {
      I18n.lang.value = l;
      await t.pumpWidget(MaterialApp(
        key: ValueKey(l),
        builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: w!),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: Column(children: [
              LevelCard(),
              Row(children: [Expanded(child: Text('Welcome back, a long player name')), Flexible(child: LevelChip())]),
            ]),
          ),
        ),
      ));
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull, reason: l.code);
      await t.pumpWidget(MaterialApp(key: ValueKey('s$l'), home: const LevelScreen()));
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull, reason: 'screen ${l.code}');
      expect(tr('level.title.guru'), isNot('level.title.guru'));
    }
    I18n.lang.value = AppLang.en;
    await t.pumpWidget(const MaterialApp(home: LevelScreen()));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('🏆 Champion'), findsOneWidget);
    expect(find.text('Level 76'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });
}

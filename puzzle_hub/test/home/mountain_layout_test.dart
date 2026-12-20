import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/i18n/i18n.dart';
import 'package:puzzle_hub/core/release_stage.dart';
import 'package:puzzle_hub/core/rewards.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:puzzle_hub/core/ui/app_layout.dart';
import 'package:puzzle_hub/core/ui/app_theme.dart';
import 'package:puzzle_hub/games/registry.dart';
import 'package:puzzle_hub/home/mountain_layout.dart';
import 'package:puzzle_hub/home/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _setup([Map<String, Object> prefs = const {}]) async {
  SharedPreferences.setMockInitialValues({...prefs});
  await Storage.init();
  Storage.userPrefix = '';
  await AppThemeController.init();
  Rewards.reload();
}

Future<void> _pumpHome(WidgetTester t, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  await t.pumpWidget(const MaterialApp(home: HomeScreen()));
  await t.pump(const Duration(seconds: 2));
  t.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) => r.isFirst);
  await t.pump(const Duration(milliseconds: 500));
}

void main() {
  tearDown(() => I18n.lang.value = AppLang.en);

  test('everybody moves to the Mountain home once, then their choice stays', () async {
    for (final old in [null, 'arcade', 'classic', 'galaxy']) {
      await _setup({'set.layout': ?old, 'set.layout.arcade': true});
      expect(AppLayoutController.layout, AppLayout.mountain, reason: '$old');
    }
    await AppLayoutController.select(AppLayout.classic);
    await AppThemeController.init();
    expect(AppLayoutController.layout, AppLayout.classic);
    expect(AppLayout.picker.first, AppLayout.mountain);
    expect(AppLayout.picker.toSet(), AppLayout.values.toSet());
  });

  test('the sign shows the game played last, never the one on the peak', () async {
    if (kStage < 3) return; // the games below are all open in stage 3
    await _setup();
    final hero = games.first;
    expect(hero.id, 'raja_mantri');
    expect(MountainHome.lastPlayed(games, hero), isNull);
    for (final (id, at) in [('snakes', 100), ('sudoku', 300), ('raja_mantri', 400)]) {
      await Storage.setInt('rec.$id.plays', 1);
      await Storage.setInt('rec.$id.last', at);
    }
    expect(MountainHome.lastPlayed(games, hero)!.id, 'sudoku');
  });

  testWidgets('birds stand still when the phone asks for no animations', (t) async {
    await t.pumpWidget(const MediaQuery(data: MediaQueryData(disableAnimations: true), child: FlyingBirds()));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('first screen shows a few games, the rest by scrolling', (t) async {
    await _setup();
    await _pumpHome(t, const Size(390, 844));
    const bottom = 844 - kNavBarHeight;
    var visible = 0;
    for (final g in games) {
      final f = find.byKey(ValueKey('game_${g.id}'));
      expect(f, findsOneWidget, reason: g.id);
      if (t.getCenter(f).dy < bottom) visible++;
    }
    expect(visible, lessThanOrEqualTo(3));
    expect(t.getBottomLeft(find.byKey(const ValueKey('mountain_week'))).dy, lessThan(bottom));
    await t.ensureVisible(find.byKey(ValueKey('game_${games.last.id}')));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  for (final lang in AppLang.values) {
    testWidgets('fits every screen in ${lang.code}', (t) async {
      await _setup();
      I18n.lang.value = lang;
      for (final size in const [Size(320, 480), Size(360, 740), Size(1024, 1366)]) {
        await _pumpHome(t, size);
        expect(find.byKey(const ValueKey('mountain_layout')), findsOneWidget);
        expect(t.takeException(), isNull, reason: '$size');
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 2));
      }
    });
  }
}

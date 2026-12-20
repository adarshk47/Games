import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/i18n/i18n.dart';
import 'package:puzzle_hub/core/rewards.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:puzzle_hub/core/ui/app_theme.dart';
import 'package:puzzle_hub/games/registry.dart';
import 'package:puzzle_hub/home/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpHome(WidgetTester t, Size size) async {
  SharedPreferences.setMockInitialValues({'set.layout.mountain': true, 'set.layout': 'travel'});
  await Storage.init();
  Storage.userPrefix = '';
  await AppThemeController.init();
  Rewards.reload();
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

  testWidgets('every game rides along once', (t) async {
    await _pumpHome(t, const Size(390, 4000));
    for (final g in games) {
      expect(find.byKey(ValueKey('game_${g.id}')), findsOneWidget, reason: g.id);
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('the last scene reaches the end of the screen', (t) async {
    await _pumpHome(t, const Size(390, 844));
    final list = t.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('travel_layout')), matching: find.byType(Scrollable)).first);
    for (var i = 0; i < 6; i++) {
      list.position.jumpTo(list.position.maxScrollExtent);
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.getBottomLeft(find.byKey(const ValueKey('travel_end'))).dy, greaterThanOrEqualTo(843.5));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  for (final lang in AppLang.values) {
    testWidgets('fits every screen in ${lang.code}', (t) async {
      I18n.lang.value = lang;
      for (final size in const [Size(320, 480), Size(360, 4000), Size(1024, 2600)]) {
        await _pumpHome(t, size);
        expect(find.byKey(const ValueKey('travel_layout')), findsOneWidget);
        expect(t.takeException(), isNull, reason: '$size');
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 2));
      }
    });
  }
}

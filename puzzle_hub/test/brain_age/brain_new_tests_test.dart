import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/i18n/i18n.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:puzzle_hub/games/brain_age/brain_age_screen.dart';
import 'package:puzzle_hub/games/brain_age/brain_tests.dart';
import 'package:puzzle_hub/games/brain_age/logic/brain_age_logic.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
    Storage.userPrefix = '';
  });

  test('daily check: five different tests, all twelve within three days', () {
    for (var d = 0; d < 400; d++) {
      final seen = <BrainTest>{};
      for (var k = 0; k < 3; k++) {
        final day = dailyBrainTests(DateTime(2026, 1, 1 + d + k));
        expect(day.toSet().length, 5);
        seen.addAll(day);
      }
      expect(seen, BrainTest.values.toSet());
    }
    expect(dailyBrainTests(DateTime(2026, 5, 1, 1)), dailyBrainTests(DateTime(2026, 5, 1, 23)));
  });

  test('two back: the answer matches the stream, both answers come up', () {
    final s = NBackStream(math.Random(3));
    var same = 0;
    for (var i = 0; i < 500; i++) {
      final l = s.items;
      expect(s.same, l[l.length - 1] == l[l.length - 3]);
      if (s.same) same++;
      s.advance();
    }
    expect(same, inInclusiveRange(150, 250));
  });

  test('arrows and mirror letters: balanced answers', () {
    final r = math.Random(5);
    var left = 0, mirrored = 0;
    for (var i = 0; i < 1000; i++) {
      final a = ArrowsQ.make(r, i);
      expect(a.text.split(' ')[2], a.left ? '←' : '→');
      if (a.left) left++;
      final m = MirrorQ.make(r, i);
      expect(m.eighths, inInclusiveRange(-1, 7));
      if (m.mirrored) mirrored++;
    }
    expect(left, inInclusiveRange(430, 570));
    expect(mirrored, inInclusiveRange(430, 570));
  });

  testWidgets('the new tests fit a small phone in every language and report a score', (t) async {
    final old = brainTestDuration;
    brainTestDuration = (_) => const Duration(milliseconds: 50);
    addTearDown(() => brainTestDuration = old);
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    for (final l in AppLang.values) {
      I18n.lang.value = l;
      for (final make in <Widget Function(void Function(double))>[
        (d) => ArrowsTest(onDone: d, random: math.Random(1)),
        (d) => NBackTest(onDone: d, random: math.Random(1)),
        (d) => MirrorTest(onDone: d, random: math.Random(1)),
      ]) {
        double? score;
        await t.pumpWidget(MaterialApp(key: UniqueKey(), home: Scaffold(body: make((v) => score = v))));
        await t.pump(const Duration(milliseconds: 200));
        final ready = find.byKey(const ValueKey('nback_ready'));
        if (ready.evaluate().isNotEmpty) {
          await t.tap(ready);
          await t.pump(const Duration(milliseconds: 250));
        }
        expect(t.takeException(), isNull, reason: l.code);
        // The stopwatch runs in real time.
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 150));
        expect(score, isNotNull, reason: l.code);
      }
    }
    I18n.lang.value = AppLang.en;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('Daily Check starts with five tests', (t) async {
    await BrainStore.setGroup(AgeGroup.a21);
    await t.pumpWidget(const MaterialApp(home: BrainAgeScreen()));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const ValueKey('brain_start')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text(tr('brain.step', {'n': 1, 'total': 5})), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });
}

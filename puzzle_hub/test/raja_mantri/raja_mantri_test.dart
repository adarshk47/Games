import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/i18n/i18n.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:puzzle_hub/games/raja_mantri/logic/raja_mantri_logic.dart';
import 'package:puzzle_hub/games/raja_mantri/raja_mantri_screen.dart';
import 'package:puzzle_hub/games/registry.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _round(RmGame g, math.Random r, {RmFace Function(RmRole)? face}) {
  while (g.phase == RmPhase.pick) {
    final free = [for (var i = 0; i < 4; i++) if (!g.chitOf.contains(i)) i];
    expect(g.pick(free[r.nextInt(free.length)]), isTrue);
  }
  if (g.phase == RmPhase.face) g.showFace(face?.call(g.roleOf(0)!) ?? RmFace.values[r.nextInt(3)]);
  expect(g.accuse(g.isBot(g.mantri) ? g.botAccuse() : g.suspects[r.nextInt(2)]), isTrue);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
    Storage.userPrefix = '';
    RajaMantriPlayScreen.botDelay = const Duration(milliseconds: 20);
  });

  test('every round: four different roles, 2300 points, right scoring', () {
    final r = math.Random(1);
    for (var seed = 0; seed < 60; seed++) {
      for (var humans = 1; humans <= 4; humans++) {
        final g = RmGame(humans: humans, rounds: 5, level: RmLevel.values[seed % 3], rng: math.Random(seed));
        while (g.phase != RmPhase.over) {
          _round(g, r);
          expect({for (var s = 0; s < 4; s++) g.roleOf(s)}, RmRole.values.toSet());
          expect(g.gained.reduce((a, b) => a + b), 2300);
          expect(g.gained[g.mantri], g.caught ? 800 : 0);
          expect(g.gained[g.seatOf(RmRole.chor)], g.caught ? 0 : 800);
          expect(g.next(), isTrue);
        }
        expect(g.round, 5);
        expect(g.scores.reduce((a, b) => a + b), 2300 * 5);
        expect(g.scores[g.ranking.first], g.scores.reduce(math.max));
      }
    }
  });

  test('illegal moves are refused', () {
    final g = RmGame(humans: 2, rng: math.Random(2));
    expect(g.accuse(0), isFalse);
    expect(g.next(), isFalse);
    expect(g.pick(1), isTrue);
    expect(g.pick(1), isFalse, reason: 'chit already taken');
    expect(g.pick(2), isTrue);
    expect(g.phase, RmPhase.guess);
    expect(g.accuse(g.raja), isFalse);
  });

  test('a hard computer Mantri learns an honest face; a bluffer gets away', () {
    double caughtRate(RmLevel level, RmFace Function(RmRole) face) {
      var caught = 0, n = 0;
      for (var seed = 0; seed < 40; seed++) {
        final r = math.Random(seed);
        final g = RmGame(rounds: 60, level: level, rng: math.Random(seed + 100));
        while (g.phase != RmPhase.over) {
          _round(g, r, face: face);
          if (g.roleOf(0) == RmRole.chor) {
            n++;
            if (g.caught) caught++;
          }
          g.next();
        }
      }
      return caught / n;
    }

    RmFace honest(RmRole r) => r == RmRole.chor ? RmFace.nervous : RmFace.calm;
    expect(caughtRate(RmLevel.hard, honest), greaterThan(0.75));
    expect(caughtRate(RmLevel.easy, honest), inInclusiveRange(0.42, 0.58));
  });

  test('first games on Home', () => expect([for (final g in games.take(3)) g.id], ['arrow_maze', 'maze_escape', 'raja_mantri']));

  testWidgets('menu builds on a small phone in every language', (t) async {
    t.view.physicalSize = const Size(320, 600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final l in AppLang.values) {
      I18n.lang.value = l;
      await t.pumpWidget(MaterialApp(key: ValueKey(l), home: const RajaMantriScreen()));
      await t.pump(const Duration(milliseconds: 400));
      expect(t.takeException(), isNull, reason: l.code);
    }
    I18n.lang.value = AppLang.en;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  for (final (humans, size, lang) in const [(1, Size(320, 568), AppLang.ta), (1, Size(412, 892), AppLang.en), (4, Size(360, 640), AppLang.hi), (2, Size(800, 1200), AppLang.en)]) {
    testWidgets('a whole game: $humans people at $size', (t) async {
      I18n.lang.value = lang;
      addTearDown(() => I18n.lang.value = AppLang.en);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final g = RmGame(humans: humans, rounds: 5, rng: math.Random(7));
      await t.pumpWidget(MaterialApp(home: RajaMantriPlayScreen(game: g)));
      Future<void> tapKey(String k) async {
        await t.tap(find.byKey(ValueKey(k)), warnIfMissed: true);
        await t.pump(const Duration(milliseconds: 100));
      }

      for (var i = 0; i < 200 && g.phase != RmPhase.over; i++) {
        await t.pump(const Duration(milliseconds: 700));
        expect(t.takeException(), isNull);
        if (find.byKey(const ValueKey('rm_hide')).evaluate().isNotEmpty) {
          await tapKey('rm_hide');
        } else if (g.phase == RmPhase.pick) {
          await tapKey('rm_chit_${[0, 1, 2, 3].firstWhere((c) => !g.chitOf.contains(c))}');
        } else if (g.phase == RmPhase.face) {
          await tapKey('rm_face_calm');
        } else if (g.phase == RmPhase.guess && !g.isBot(g.mantri)) {
          await tapKey('rm_seat_${g.suspects.first}');
        } else if (g.phase == RmPhase.result) {
          await tapKey('rm_next');
        }
      }
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('rm_winner')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    });
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/release_stage.dart';
import 'package:puzzle_hub/core/ui/app_theme.dart';

void main() {
  tearDown(() => ReleaseStage.debugSet(ReleaseStage.fallback));

  String on(int y, int m, int d) => AppThemeController.seasonalId(DateTime(y, m, d, 12));

  test('usual dates without any Firestore value', () {
    ReleaseStage.debugSet(3);
    expect(on(2026, 12, 25), 'newyear');
    expect(on(2027, 1, 5), 'newyear');
    expect(on(2027, 1, 6), 'kites');
    expect(on(2027, 1, 17), 'kites');
    expect(on(2027, 1, 18), 'tiranga');
    expect(on(2027, 1, 31), 'tiranga');
    expect(on(2027, 2, 1), 'newyear');
  });

  test('kitesFrom starts Makar Sankranti early or late', () {
    ReleaseStage.debugSet(3, themes: {'kitesFrom': '2026-12-28'});
    expect(on(2026, 12, 27), 'newyear');
    expect(on(2026, 12, 28), 'kites');
    expect(on(2027, 1, 10), 'kites');
    expect(on(2027, 1, 18), 'tiranga');
    expect(on(2027, 2, 1), 'newyear');
    ReleaseStage.debugSet(3, themes: {'kitesFrom': '2027-01-12'});
    expect(on(2027, 1, 8), 'newyear');
    expect(on(2027, 1, 12), 'kites');
    // Left over next year: the usual dates again.
    expect(on(2028, 1, 4), 'newyear');
    expect(on(2028, 1, 7), 'kites');
  });

  test('tirangaFrom, a fixed theme, wrong values, earlier stages', () {
    ReleaseStage.debugSet(3, themes: {'tirangaFrom': '2027-01-24'});
    expect(on(2027, 1, 7), 'kites');
    expect(on(2027, 1, 23), 'kites');
    expect(on(2027, 1, 24), 'tiranga');
    ReleaseStage.debugSet(3, themes: {'theme': 'kites'});
    expect(on(2026, 12, 20), 'kites');
    ReleaseStage.debugSet(3, themes: {'theme': 'nonsense', 'kitesFrom': 'abc'});
    expect(on(2026, 12, 20), 'newyear');
    expect(on(2027, 1, 7), 'kites');
    ReleaseStage.debugSet(1, themes: {'theme': 'kites'});
    expect(on(2027, 1, 7), 'neon');
  });
}

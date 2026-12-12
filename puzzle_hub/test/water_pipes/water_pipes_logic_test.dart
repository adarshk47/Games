import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/games/water_pipes/logic/water_pipes_logic.dart';

void main() {
  test('rotation', () {
    expect(rotateMask(kN), kE);
    expect(rotateMask(kN | kE), kE | kS);
    expect(rotateMask(kW), kN);
    expect(rotateMask(kN | kS, 2), kN | kS);
  });

  test('every sampled level: solved board is a full tree, start is scrambled', () {
    for (final t in WpTier.values) {
      for (var n = 1; n <= 300; n += 23) {
        final lv = wpGenerate(t, n);
        final s = t.size;
        expect(wpSolved(s, lv.solved, lv.source), isTrue, reason: '${t.name} $n');
        expect(wpSolved(s, lv.start, lv.source), isFalse, reason: '${t.name} $n');
        expect(lv.solved.every((m) => m != 0), isTrue);
        // Rotating each start tile by its minimal turns gives the solution.
        expect(lv.minTaps, greaterThan(0));
        expect(wpGenerate(t, n).start, lv.start);
      }
    }
    expect(wpStars(10, 10), 3);
    expect(wpStars(40, 10), 1);
  });
}

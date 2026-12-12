import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/games/nonogram/logic/nonogram_logic.dart';

void main() {
  test('line solver', () {
    expect(solveLine([-1, -1, -1, -1, -1], [5]), [1, 1, 1, 1, 1]);
    expect(solveLine([-1, -1, -1, -1, -1], [0]), [0, 0, 0, 0, 0]);
    expect(solveLine([-1, -1, -1, -1, -1], [3]), [-1, -1, 1, -1, -1]);
    expect(solveLine([-1, -1, -1, -1, -1], [2, 2]), [1, 1, 0, 1, 1]);
    expect(solveLine([1, -1, -1, -1, -1], [2]), [1, 1, 0, 0, 0]);
    expect(solveLine([0, 0, 0, 0, 0], [1]), isNull);
  });

  test('levels are deterministic, symmetric and logic-solvable', () {
    for (final t in NgTier.values) {
      for (final n in [1, 2, 50, 150, 300]) {
        final p = ngGenerate(t, n);
        expect(p.size, t.size);
        expect(ngLineSolvable(t.size, p.solution), isTrue, reason: '${t.name} $n');
        for (var r = 0; r < p.size; r++) {
          for (var c = 0; c < p.size; c++) {
            expect(p.filled(r, c), p.filled(r, p.size - 1 - c));
          }
        }
        expect(ngGenerate(t, n).solution, p.solution);
      }
    }
    expect(ngGenerate(NgTier.easy, 1).solution, isNot(ngGenerate(NgTier.easy, 2).solution));
  });
}

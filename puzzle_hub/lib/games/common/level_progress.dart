import 'package:flutter/material.dart';

import '../../core/i18n/i18n.dart';
import '../../core/storage.dart';
import '../../core/ui/ui.dart';

/// Stars and unlock state of a numbered-level game, per tier
/// (keys `<game>.<tier>.stars.<n>` and `<game>.<tier>.unlocked`).
class LevelProgress {
  const LevelProgress(this.game, this.levels);
  final String game;
  final int levels;

  String _k(String tier, String what) => '$game.$tier.$what';

  int stars(String tier, int n) => Storage.getInt(_k(tier, 'stars.$n'));

  /// Highest level that may be played (the one after the last cleared in a row).
  int unlocked(String tier) => Storage.getInt(_k(tier, 'unlocked'), 1).clamp(1, levels);

  int cleared(String tier) => Storage.getInt(_k(tier, 'cleared'));

  int totalStars(String tier) => Storage.getInt(_k(tier, 'totalStars'));

  /// Saves a win of level [n] with [s] stars; returns true on the first clear.
  Future<bool> win(String tier, int n, int s) async {
    final old = stars(tier, n);
    if (s > old) {
      await Storage.setInt(_k(tier, 'stars.$n'), s);
      await Storage.setInt(_k(tier, 'totalStars'), totalStars(tier) + s - old);
    }
    if (old == 0) await Storage.setInt(_k(tier, 'cleared'), cleared(tier) + 1);
    var u = unlocked(tier);
    while (u < levels && stars(tier, u) > 0) {
      u++;
    }
    await Storage.setInt(_k(tier, 'unlocked'), u);
    return old == 0;
  }
}

/// Grid of level buttons 1..[count]: cleared ones show stars, locked ones a lock.
class LevelGrid extends StatelessWidget {
  const LevelGrid({
    super.key,
    required this.count,
    required this.unlocked,
    required this.starsOf,
    required this.onTap,
    required this.color,
    required this.keyPrefix,
  });

  final int count;
  final int unlocked;
  final int Function(int level) starsOf;
  final ValueChanged<int> onTap;
  final Color color;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) => GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, mainAxisSpacing: 10, crossAxisSpacing: 10),
        itemCount: count,
        itemBuilder: (context, i) {
          final n = i + 1;
          final open = n <= unlocked;
          final s = starsOf(n);
          return Pressable(
            key: ValueKey('${keyPrefix}_$n'),
            onTap: open ? () => onTap(n) : () {},
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: open ? Pal.accent(s > 0 ? color : Color.lerp(color, Colors.black, 0.35)!) : null,
                color: open ? null : Colors.white.withValues(alpha: 0.06),
                border: Border.all(color: n == unlocked ? Pal.gold : Pal.glassBorder, width: n == unlocked ? 2 : 1),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                open
                    ? Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16))
                    : const Icon(Icons.lock_rounded, color: Pal.textDim, size: 18),
                if (s > 0) Text('★' * s, style: const TextStyle(color: Pal.gold, fontSize: 10, height: 1.1)),
              ]),
            ),
          );
        },
      );
}

/// "Level 12" title line used by the level games.
String levelTitle(String game, String tier, int n) => '${tr('$game.title')} · ${tr('common.tier.$tier')} ${tr('common.level_n', {'n': n})}';

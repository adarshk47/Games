import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../storage.dart';

/// One rank of the title ladder: from [from] on the player is called [id]
/// (`level.title.<id>`) and their badge gets this frame [color].
@immutable
class LevelTitle {
  const LevelTitle(this.from, this.id, this.emoji, this.color);
  final int from;
  final String id;
  final String emoji;
  final Color color;
}

/// A level reached (shown as a toast, paid in coins).
@immutable
class LevelUp {
  const LevelUp(this.level, this.coins, {this.newTitle});
  final int level;
  final int coins;

  /// Set when this level starts a new title.
  final LevelTitle? newTitle;
}

/// Player Level: one level for all games together, from 1 to [maxLevel].
///
/// Every finished game gives XP: [perGame] for playing, [perWin] more for a
/// win, [perStar] per star of a first clear, and the first game of each day
/// [perDay] more. XP only grows (`player.xp`, merged with max when syncing).
/// XP is never below what the player's records are worth
/// ([historyXp]): players who played before levels existed, or whose old
/// records arrive later from the cloud, do not start again at level 1.
class PlayerLevel {
  PlayerLevel._();

  static const maxLevel = 100;
  static const perGame = 10, perWin = 15, perStar = 5, perDay = 20;

  static const _kXp = 'player.xp';
  static const _kSeen = 'player.level';
  static const _kDay = 'player.xp.today';

  /// Changes whenever XP changes (for badges on screen).
  static final ValueNotifier<int> changes = ValueNotifier(0);
  static final StreamController<LevelUp> _ups = StreamController.broadcast();
  static Stream<LevelUp> get levelUps => _ups.stream;

  static const titles = [
    LevelTitle(1, 'newbie', '🌱', Color(0xFF94A3B8)),
    LevelTitle(5, 'fan', '🎈', Color(0xFF60A5FA)),
    LevelTitle(10, 'rising', '⚡', Color(0xFF34D399)),
    LevelTitle(15, 'sharp', '🧠', Color(0xFFA78BFA)),
    LevelTitle(20, 'clever', '🦊', Color(0xFFF97316)),
    LevelTitle(30, 'puzzle_master', '🧩', Color(0xFF2DD4BF)),
    LevelTitle(40, 'brain_king', '👑', Color(0xFFFBBF24)),
    LevelTitle(50, 'guru', '🎓', Color(0xFFF472B6)),
    LevelTitle(60, 'grand_guru', '🏵️', Color(0xFFE879F9)),
    LevelTitle(75, 'champion', '🏆', Color(0xFFFACC15)),
    LevelTitle(90, 'legend', '💎', Color(0xFF7DD3FC)),
    LevelTitle(100, 'master_g', '🌠', Color(0xFFFFD369)),
  ];

  /// XP needed in total to be at [level] (level 1 = 0 XP).
  static int totalFor(int level) => level <= 1 ? 0 : (25 * math.pow(level - 1, 1.75)).round();

  static int levelFor(int xp) {
    var l = 1;
    while (l < maxLevel && xp >= totalFor(l + 1)) {
      l++;
    }
    return l;
  }

  static LevelTitle titleFor(int level) => titles.lastWhere((t) => level >= t.from);

  /// The next title above [level] (null at the top).
  static LevelTitle? nextTitle(int level) {
    for (final t in titles) {
      if (t.from > level) return t;
    }
    return null;
  }

  static int get xp {
    _raise();
    return Storage.getInt(_kXp);
  }

  static String? _raisedFor;

  /// Call before a finished game is written to the records, so that game is
  /// not counted twice (once in the records, once as its own XP).
  static void beforeGame() => _raise();

  /// Records may have changed (cloud sync, login): check them again.
  static void recheck() {
    _raisedFor = null;
    changes.value++;
  }

  /// Raises XP to [historyXp] once per player and session (and after
  /// [recheck]). Those levels pay no coins; only levels reached by playing
  /// from now on do.
  static void _raise() {
    if (_raisedFor == Storage.userPrefix) return;
    _raisedFor = Storage.userPrefix;
    final h = historyXp();
    if (h > Storage.getInt(_kXp)) Storage.setInt(_kXp, h);
    final l = levelFor(Storage.getInt(_kXp));
    if (l > Storage.getInt(_kSeen)) Storage.setInt(_kSeen, l);
  }
  static int get level => levelFor(xp);
  static LevelTitle get title => titleFor(level);

  /// XP into this level and the XP this level needs in all.
  static (int, int) get progress {
    final l = level;
    if (l >= maxLevel) return (1, 1);
    return (xp - totalFor(l), totalFor(l + 1) - totalFor(l));
  }

  /// Coins for reaching [level].
  static int coinsFor(int level) => 20 + 2 * level;

  /// XP for one finished game (pure, for the screen and tests).
  static int xpFor({required bool won, int stars = 0, bool replay = false, bool firstToday = false}) =>
      perGame + (won ? perWin : 0) + (replay ? 0 : perStar * stars.clamp(0, 3)) + (firstToday ? perDay : 0);

  /// What the player's records are worth: every game played and won, every
  /// star.
  static int historyXp() {
    var plays = 0, wins = 0, stars = 0;
    final rec = RegExp(r'^rec\.[^.]+\.(plays|wins)$');
    for (final k in Storage.keysStartingWith('')) {
      final m = rec.firstMatch(k);
      int v() {
        try {
          return Storage.getInt(k);
        } catch (_) {
          return 0; // not a number
        }
      }

      if (m != null) {
        m.group(1) == 'plays' ? plays += v() : wins += v();
      } else if (k.contains('.stars.') || k.endsWith('.stars')) {
        final s = v();
        if (s > 0) stars += s;
      }
    }
    return plays * perGame + wins * perWin + stars * perStar;
  }

  static int _dayNumber() {
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  }

  /// A game ended: adds its XP. Returns the levels reached by it (normally
  /// none, sometimes one), each already counted as seen; the caller pays
  /// their coins.
  static List<LevelUp> onGame({required bool won, int stars = 0, bool replay = false}) {
    _raise();
    final today = _dayNumber();
    final first = Storage.getInt(_kDay) != today;
    if (first) Storage.setInt(_kDay, today);
    final before = level;
    Storage.setInt(_kXp, xp + xpFor(won: won, stars: stars, replay: replay, firstToday: first));
    changes.value++;
    final now = level;
    final seen = Storage.getInt(_kSeen);
    if (now <= seen || now <= before) {
      if (now > seen) Storage.setInt(_kSeen, now);
      return const [];
    }
    Storage.setInt(_kSeen, now);
    final ups = [
      for (var l = math.max(before, seen) + 1; l <= now; l++)
        LevelUp(l, coinsFor(l), newTitle: titles.where((t) => t.from == l).firstOrNull),
    ];
    for (final u in ups) {
      _ups.add(u);
    }
    return ups;
  }
}

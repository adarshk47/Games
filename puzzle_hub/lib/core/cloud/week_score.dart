import 'package:flutter/foundation.dart';

import '../storage.dart';

/// The player's scorecard for this week. A new card starts every Monday at
/// 00:00 India time, the same moment for every player, so that everybody is
/// on the same board (and firestore.rules can check the week).
///
/// Stored per week as `week.<yyyymmdd of Monday>.points|plays|wins|starsum|days`,
/// and games played per game as `week.<yyyymmdd>.g.<gameId>`.
@immutable
class WeekScore {
  const WeekScore({this.points = 0, this.plays = 0, this.wins = 0, this.stars = 0, this.days = 0});
  final int points;
  final int plays;
  final int wins;
  final int stars;

  /// Days played: bit 0 = Monday … bit 6 = Sunday.
  final int days;

  bool playedOn(int day) => days & (1 << day) != 0;
  int get dayCount => [for (var d = 0; d < 7; d++) if (playedOn(d)) d].length;

  static const perPlay = 2, perWin = 10, perStar = 3, perDay = 20;

  /// Highest score a board accepts; must match firestore.rules.
  static const maxPoints = 100000;

  static const _india = Duration(hours: 5, minutes: 30);

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// Monday 00:00 India time of the week [offset] weeks from now, in UTC.
  static DateTime start({int offset = 0, DateTime? now}) {
    final t = (now ?? clock()).toUtc().add(_india);
    return DateTime.utc(t.year, t.month, t.day - (t.weekday - 1) + 7 * offset).subtract(_india);
  }

  /// `20261221`: the Monday the week starts on.
  static String id({int offset = 0, DateTime? now}) {
    final d = start(offset: offset, now: now).add(_india);
    return '${d.year}${'${d.month}'.padLeft(2, '0')}${'${d.day}'.padLeft(2, '0')}';
  }

  /// 0 = Monday … 6 = Sunday.
  static int today({DateTime? now}) => (now ?? clock()).toUtc().add(_india).weekday - 1;

  /// Time left until the next Monday.
  static Duration left({DateTime? now}) => start(offset: 1, now: now).difference((now ?? clock()).toUtc());

  static WeekScore read({int offset = 0}) {
    final p = 'week.${id(offset: offset)}';
    return WeekScore(
      points: Storage.getInt('$p.points'),
      plays: Storage.getInt('$p.plays'),
      wins: Storage.getInt('$p.wins'),
      stars: Storage.getInt('$p.starsum'),
      days: Storage.getInt('$p.days'),
    );
  }

  /// Points for one finished game. Replaying a level that is already done
  /// only counts as a game played, so easy levels cannot be farmed.
  static int pointsFor({required bool won, int stars = 0, bool replay = false}) =>
      perPlay + (won && !replay ? perWin + perStar * stars.clamp(0, 3) : 0);

  /// How often [game] was played this week.
  static int playsOf(String game) => Storage.getInt('week.${id()}.g.$game');

  /// The game played most this week (null before the first game).
  static String? topGame() {
    final p = 'week.${id()}.g.';
    String? best;
    var most = 0;
    for (final k in Storage.keysStartingWith(p).toList()..sort()) {
      final n = Storage.getInt(k);
      if (n > most) {
        most = n;
        best = k.substring(p.length);
      }
    }
    return best;
  }

  static void record({required bool won, int stars = 0, bool replay = false, String? game}) {
    final old = read();
    final p = 'week.${id()}';
    final day = today();
    final pts = old.points + pointsFor(won: won, stars: stars, replay: replay) + (old.playedOn(day) ? 0 : perDay);
    Storage.setInt('$p.points', pts > maxPoints ? maxPoints : pts);
    Storage.setInt('$p.plays', old.plays + 1);
    if (won) Storage.setInt('$p.wins', old.wins + 1);
    if (stars > 0 && !replay) Storage.setInt('$p.starsum', old.stars + stars.clamp(0, 3));
    Storage.setInt('$p.days', old.days | (1 << day));
    if (game != null) Storage.setInt('$p.g.$game', Storage.getInt('$p.g.$game') + 1);
  }
}

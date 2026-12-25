import 'dart:convert';
import 'cloud/analytics.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'ads/ads_service.dart';
import 'audio.dart';
import 'i18n/i18n.dart';
import 'level/player_level.dart';
import 'cloud/week_score.dart';
import 'storage.dart';
import 'store/app_store.dart';
import 'ui/palette.dart';
import 'cheer.dart';
import 'cloud/game_stats.dart';

/// Coins + per-game records for the signed-in user. All data goes through
/// [Storage], so it is automatically per-account.
///
/// Games call:
///   Rewards.onLevelComplete('sudoku', 'easy', stars: 3);   // coins + record a win
///   Rewards.onGameEnd('focus_color', score: 120, won: true); // record only (+ small coins if won)
/// Ads call Rewards.addCoins(n, label: 'Ad reward').
///
/// Broadcast to listeners (daily quests, achievements, leaderboard, referral).
class RewardEvent {
  const RewardEvent({
    required this.gameId,
    required this.type,
    this.levelKey,
    this.stars = 0,
    this.score,
    this.won = false,
    this.firstTime = false,
  });
  final String gameId;

  /// 'level' (onLevelComplete) or 'run' (onGameEnd).
  final String type;
  final String? levelKey;
  final int stars;
  final int? score;
  final bool won;
  final bool firstTime;
}

class Rewards {
  Rewards._();

  static final StreamController<RewardEvent> _events =
      StreamController<RewardEvent>.broadcast();

  /// Every completed level / finished run, after records and coins are updated.
  static Stream<RewardEvent> get events => _events.stream;

  /// Wire this to MaterialApp.navigatorKey so toasts can show above any screen.
  static final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

  static final ValueNotifier<int> coins = ValueNotifier<int>(0);

  // ---- Coin ledger ----------------------------------------------------------
  // 'coins'        current balance (kept for backwards compatibility)
  // 'coins.earned' monotonic total ever earned
  // 'coins.spent'  monotonic total ever spent
  // Invariant: coins == coins.earned - coins.spent. Both totals only grow, so a
  // cloud merge can simply take the max of each and recompute the balance.
  static const kBalance = 'coins';
  static const kEarned = 'coins.earned';
  static const kSpent = 'coins.spent';

  /// Reward amounts (kept low so coins feel earned).
  static const firstClearBase = 3;
  static const firstClearPerStar = 1;
  static const replayReward = 1;
  static const runWinReward = 2;

  /// Coins for a finished run: 1 per 250 points (1..10) plus [runWinReward] for a win.
  static int runReward({int? score, bool won = false}) {
    final fromScore = (score == null || score <= 0)
        ? 0
        : (score ~/ 250).clamp(1, 10);
    return fromScore + (won ? runWinReward : 0);
  }

  static int get earned => Storage.getInt(kEarned);
  static int get spent => Storage.getInt(kSpent);
  static int get balance => Storage.getInt(kBalance);

  /// Coins earned while ads were off (approved grant, coupon or pass). They
  /// can be spent on anything except ad-free passes, and are used up first by
  /// other purchases.
  static const kAdFreeLocked = 'coins.adfree_locked';
  static int get adFreeLocked {
    final l = Storage.getInt(kAdFreeLocked);
    final b = balance;
    return l < 0 ? 0 : (l > b ? b : l);
  }

  /// Balance usable for an ad-free pass.
  static int get spendableForAdFree => balance - adFreeLocked;

  static bool get _adsOffNow {
    try {
      return AdsService.adFree;
    } catch (_) {
      return false;
    }
  }

  /// Call after login (and after lock/unlock) to load the user's balance.
  /// Also repairs / migrates the ledger so balance == earned - spent.
  static void reload() {
    _normalizeLedger();
    coins.value = Storage.getInt(kBalance);
  }

  static void _normalizeLedger() {
    final bal = Storage.getInt(kBalance).clamp(0, 1 << 31);
    final sp = Storage.getInt(kSpent).clamp(0, 1 << 31);
    final storedEarned = Storage.getInt(kEarned, -1);
    // Missing earned (old installs) -> derive it; otherwise never shrink it.
    final e = storedEarned < 0
        ? bal + sp
        : (storedEarned > bal + sp ? storedEarned : bal + sp);
    _writeLedger(e, e - bal);
  }

  static void _writeLedger(int earnedTotal, int spentTotal) {
    Storage.setInt(kEarned, earnedTotal);
    Storage.setInt(kSpent, spentTotal);
    Storage.setInt(kBalance, earnedTotal - spentTotal);
  }

  /// Merge totals coming from another device / the cloud: takes the max of
  /// each monotonic counter and recomputes the balance.
  static void mergeLedger({required int earned, required int spent}) {
    _normalizeLedger();
    final e = earned > Rewards.earned ? earned : Rewards.earned;
    var s = spent > Rewards.spent ? spent : Rewards.spent;
    if (s > e) s = e;
    _writeLedger(e, s);
    coins.value = e - s;
  }

  /// [source] says where coins came from ('game', 'ad', 'daily', 'quest',
  /// 'achievement', 'invite', ...); [gameId] credits a specific game. Both feed
  /// the coin history screen.
  static Future<void> addCoins(
    int n, {
    String? label,
    bool playSound = true,
    String source = 'other',
    String? gameId,
  }) async {
    if (n <= 0) return;
    if (playSound) AppAudio.play(Sound.coin);
    _normalizeLedger();
    final e = earned + n;
    final s = spent;
    _writeLedger(e, s);
    coins.value = e - s;
    if (_adsOffNow) {
      Storage.setInt(kAdFreeLocked, adFreeLocked + n);
    }
    CoinHistory.record(n, source: source, gameId: gameId);
    _toast('+$n 🪙${label == null ? '' : '  $label'}');
  }

  /// Returns false (and spends nothing) if the user cannot afford it.
  /// [reason] says what the coins were spent on ('hint', 'undo', 'extraLife',
  /// 'skip', 'theme', 'adfree', ...) for the coin history screen.
  static Future<bool> spend(
    int n, {
    String reason = 'other',
    String? gameId,
  }) async {
    if (n < 0) return false;
    _normalizeLedger();
    final e = earned;
    final s = spent;
    if (n > e - s) return false;
    final locked = adFreeLocked;
    if (reason == 'adfree' && n > e - s - locked) return false;
    if (n == 0) return true;
    if (reason != 'adfree' && locked > 0) {
      Storage.setInt(kAdFreeLocked, locked > n ? locked - n : 0);
    }
    _writeLedger(e, s + n);
    coins.value = e - s - n;
    CoinHistory.record(-n, source: reason, gameId: gameId);
    return true;
  }

  /// Coins paid for a level completion (pure, for UI / tests).
  static int levelReward({required bool firstTime, int stars = 0}) => firstTime
      ? firstClearBase + firstClearPerStar * stars.clamp(0, 3)
      : replayReward;

  /// A level / puzzle was completed. First completion of [levelKey] pays
  /// 3 + 1 per star; replays pay 1. Also updates the game's record.
  /// Returns the coins awarded.
  static int onLevelComplete(
    String gameId,
    String levelKey, {
    int stars = 0,
    int? score,
    String? tier,
  }) {
    PlayerLevel.beforeGame();
    final done = 'rec.$gameId.done.$levelKey';
    final first = !Storage.getBool(done);
    if (first) Storage.setBool(done, true);
    final reward = levelReward(firstTime: first, stars: stars);
    _record(gameId, won: true, score: score, level: first ? 1 : 0);
    _recordTier(gameId, tier, won: true, score: score);
    unawaited(_afterWin(gameId));
    AppAudio.play(Sound.levelup);
    Cheer.win();
    addCoins(
      reward,
      label: first ? tr('common.level_complete') : null,
      playSound: false,
      source: 'game',
      gameId: gameId,
    );
    WeekScore.record(won: true, stars: stars, replay: !first, game: gameId);
    _addXp(won: true, stars: stars, replay: !first);
    _events.add(
      RewardEvent(
        gameId: gameId,
        type: 'level',
        levelKey: levelKey,
        stars: stars,
        score: score,
        won: true,
        firstTime: first,
      ),
    );
    try {
      AdsService.onLevelCompleted(gameId: gameId);
    } catch (_) {}
    Analytics.levelComplete(gameId, stars);
    return reward;
  }

  /// A run ended (score based games). Winning pays 2 coins.
  static void onGameEnd(
    String gameId, {
    int? score,
    bool won = false,
    String? tier,
  }) {
    PlayerLevel.beforeGame();
    _record(gameId, won: won, score: score);
    _recordTier(gameId, tier, won: won, score: score);
    if (won) unawaited(_afterWin(gameId));
    final pay = runReward(score: score, won: won);
    if (pay > 0) addCoins(pay, source: 'game', gameId: gameId);
    if (won) AppAudio.play(Sound.celebrate);
    won ? Cheer.win() : Cheer.lose();
    Analytics.gameEnd(gameId, won: won);
    try {
      AdsService.onLevelCompleted(gameId: gameId);
    } catch (_) {}
    WeekScore.record(won: won, game: gameId);
    _addXp(won: won);
    _events.add(
      RewardEvent(gameId: gameId, type: 'run', score: score, won: won),
    );
  }

  /// Player Level XP for a finished game; a new level pays coins.
  static void _addXp({required bool won, int stars = 0, bool replay = false}) {
    for (final u in PlayerLevel.onGame(won: won, stars: stars, replay: replay)) {
      unawaited(addCoins(u.coins, label: tr('level.lv', {'n': u.level}), playSound: false, source: 'achievement'));
    }
  }

  /// Per-difficulty records for category leaderboards (`rec.<game>.t.<tier>.*`).
  static void _recordTier(
    String gameId,
    String? tier, {
    required bool won,
    int? score,
  }) {
    if (tier == null) return;
    final p = 'rec.$gameId.t.$tier';
    if (won) Storage.setInt('$p.wins', Storage.getInt('$p.wins') + 1);
    if (score != null) Storage.setBest('$p.best', score);
  }

  static int bestIn(String g, String tier) =>
      Storage.getInt('rec.$g.t.$tier.best');
  static int winsIn(String g, String tier) =>
      Storage.getInt('rec.$g.t.$tier.wins');

  static void _record(
    String gameId, {
    required bool won,
    int? score,
    int level = 0,
  }) {
    final p = 'rec.$gameId';
    Storage.setInt('$p.plays', Storage.getInt('$p.plays') + 1);
    if (won) Storage.setInt('$p.wins', Storage.getInt('$p.wins') + 1);
    if (level > 0) Storage.setInt('$p.levels', Storage.getInt('$p.levels') + 1);
    if (score != null) Storage.setBest('$p.best', score);
    Storage.setInt('$p.last', DateTime.now().millisecondsSinceEpoch ~/ 1000);
  }

  static int plays(String g) => Storage.getInt('rec.$g.plays');
  static int wins(String g) => Storage.getInt('rec.$g.wins');
  static int levels(String g) => Storage.getInt('rec.$g.levels');
  static int best(String g) => Storage.getInt('rec.$g.best');

  /// Now and then after a win: rate the app, or (if not) rate this game.
  static Future<void> _afterWin(String gameId) async {
    try {
      if (!await AppStore.onWin()) await GameStats.maybeAskAfterWin(gameId);
    } catch (_) {}
  }

  /// Deletes every record of [gameId] (plays, wins, bests, per-difficulty
  /// records). The `recreset.*` marker makes the deletion win over older
  /// records on the cloud copy / other phones.
  static Future<void> resetRecords(String gameId) async {
    await Storage.clearPrefix('${Storage.userPrefix}rec.$gameId.');
    await Storage.setInt(
      'recreset.$gameId.last',
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  static OverlayEntry? _entry;

  static void _toast(String text) {
    final overlay = navKey.currentState?.overlay;
    if (overlay == null) return;
    _entry?.remove();
    final e = OverlayEntry(
      builder: (_) => Positioned(
        top: MediaQuery.of(overlay.context).padding.top + 70,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: Center(
            child:
                Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: Pal.accent(Pal.goldDeep),
                        borderRadius: BorderRadius.circular(40),
                        boxShadow: [
                          BoxShadow(
                            color: Pal.goldDeep.withValues(alpha: 0.6),
                            blurRadius: 24,
                          ),
                        ],
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        text,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 17,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    )
                    .animate()
                    .fadeIn(duration: 250.ms)
                    .slideY(
                      begin: -0.6,
                      end: 0,
                      curve: Curves.easeOutBack,
                      duration: 450.ms,
                    )
                    .then(delay: 1500.ms)
                    .fadeOut(duration: 350.ms),
          ),
        ),
      ),
    );
    _entry = e;
    overlay.insert(e);
    Future.delayed(const Duration(milliseconds: 2400), () {
      if (_entry == e) {
        e.remove();
        _entry = null;
      }
    });
  }
}

/// Small gold coin pill showing the live balance.
class CoinPill extends StatelessWidget {
  const CoinPill({super.key, this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = ValueListenableBuilder<int>(
      valueListenable: Rewards.coins,
      builder: (_, v, _) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Pal.gold.withValues(alpha: 0.7)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🪙', style: TextStyle(fontSize: 16)),
            const SizedBox(width: 6),
            Text(
              '$v',
              style: const TextStyle(
                color: Pal.gold,
                fontWeight: FontWeight.w900,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
    return onTap == null ? pill : GestureDetector(onTap: onTap, child: pill);
  }
}

/// Per-game / per-source coin totals plus a capped log of recent transactions.
/// Everything is stored through [Storage], so it is per account and synced.
class CoinHistory {
  CoinHistory._();

  static const _log = 'coins.log';
  static const maxLog = 200;

  static void record(int amount, {required String source, String? gameId}) {
    if (amount == 0) return;
    if (amount > 0) {
      Storage.setInt(
        'coins.src.$source',
        Storage.getInt('coins.src.$source') + amount,
      );
      if (gameId != null) {
        Storage.setInt(
          'coins.game.$gameId',
          Storage.getInt('coins.game.$gameId') + amount,
        );
      }
    } else {
      Storage.setInt(
        'coins.use.$source',
        Storage.getInt('coins.use.$source') - amount,
      );
    }
    final list = entries();
    list.insert(0, CoinTx(DateTime.now(), amount, source, gameId));
    if (list.length > maxLog) list.removeRange(maxLog, list.length);
    Storage.setString(_log, jsonEncode([for (final t in list) t.toJson()]));
  }

  /// Coins earned from one game (levels + runs).
  static int earnedFromGame(String gameId) =>
      Storage.getInt('coins.game.$gameId');

  /// Coins earned from a source ('game', 'ad', 'daily', ...).
  static int earnedFrom(String source) => Storage.getInt('coins.src.$source');

  /// Coins spent on a reason ('hint', 'skip', 'theme', ...).
  static int spentOn(String reason) => Storage.getInt('coins.use.$reason');

  static List<CoinTx> entries() {
    final raw = Storage.getString(_log);
    if (raw == null || raw.isEmpty) return [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          CoinTx.fromJson(e as Map<String, dynamic>),
      ];
    } catch (_) {
      return [];
    }
  }
}

class CoinTx {
  CoinTx(this.time, this.amount, this.source, this.gameId);
  final DateTime time;
  final int amount;
  final String source;
  final String? gameId;

  Map<String, dynamic> toJson() => {
    't': time.millisecondsSinceEpoch,
    'a': amount,
    's': source,
    if (gameId != null) 'g': gameId,
  };

  factory CoinTx.fromJson(Map<String, dynamic> j) => CoinTx(
    DateTime.fromMillisecondsSinceEpoch(j['t'] as int),
    j['a'] as int,
    j['s'] as String,
    j['g'] as String?,
  );
}

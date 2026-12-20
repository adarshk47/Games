import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/cloud/leaderboard_screen.dart';
import '../core/cloud/week_score.dart';
import '../core/game_info.dart';
import '../core/i18n/i18n.dart';
import '../core/release_stage.dart';
import '../core/rewards.dart';
import '../core/storage.dart';
import '../core/ui/app_theme.dart';
import '../core/ui/ui.dart';
import 'theme_styles.dart';

/// The default home (3.3.0): the first screen has one big game, four quick
/// ones, the game of the day and this week's points. Every other game waits
/// below, in one panel per category.
class FreshHome extends StatelessWidget {
  const FreshHome({
    super.key,
    required this.header,
    required this.games,
    required this.gameOfDay,
    required this.popular,
    required this.categories,
    required this.onOpen,
    this.bottomInset = 0,
  });

  final Widget header;
  final List<GameInfo> games;
  final GameInfo gameOfDay;

  /// Ids of the games most players play (may be empty).
  final List<String> popular;

  /// (label, emoji, game ids) per panel.
  final List<(String, String, List<String>)> categories;
  final ValueChanged<GameInfo> onOpen;
  final double bottomInset;

  static const quickCount = 4;
  static const _starters = ['ludo', 'block_puzzle', 'chess', 'sudoku', 'game_2048', 'brain_age'];

  /// The player's latest games first, then popular ones. The bool says
  /// whether any of them has been played.
  static (List<GameInfo>, bool) quick(List<GameInfo> games, GameInfo hero, List<String> popular) {
    final open = [for (final g in games) if (!g.comingSoon && g != hero) g];
    int last(GameInfo g) => Storage.getInt('rec.${g.id}.last');
    final played = [for (final g in open) if (Rewards.plays(g.id) > 0) g]..sort((a, b) => last(b).compareTo(last(a)));
    final byId = {for (final g in open) g.id: g};
    final all = <GameInfo>{...played, for (final id in popular.followedBy(_starters)) ?byId[id], ...open};
    return (all.take(quickCount).toList(), played.isNotEmpty);
  }

  @override
  Widget build(BuildContext context) {
    if (games.isEmpty) return header;
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 360 ? 12.0 : 16.0;
    final hero = games.firstWhere((g) => !g.comingSoon, orElse: () => games.first);
    final (quickGames, played) = quick(games, hero, popular);
    final listed = {for (final c in categories) ...c.$3};
    final byId = {for (final g in games) g.id: g};
    final panels = [
      for (final (title, emoji, ids) in categories) (title, emoji, [for (final id in ids) ?byId[id]]),
      (tr('home.shelf.more'), '✨', [for (final g in games) if (!listed.contains(g.id)) g]),
    ].where((p) => p.$3.isNotEmpty).toList();
    final greeting = ThemeStyle.greeting();

    return SingleChildScrollView(
      key: const ValueKey('fresh_layout'),
      padding: EdgeInsets.fromLTRB(pad, 14, pad, bottomInset + 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              const SizedBox(height: 14),
              _Hero(g: hero, onTap: () => onOpen(hero)).animate().fadeIn(duration: 350.ms).scale(begin: const Offset(0.96, 0.96)),
              const SizedBox(height: 16),
              _Title(played ? '▶️' : '🔥', tr(played ? 'home.journey.continue' : 'home.shelf.top')),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final g in quickGames)
                    Expanded(child: _GameIcon(key: ValueKey('fresh_quick_${g.id}'), g: g, round: true, onTap: () => onOpen(g))),
                ],
              ),
              const SizedBox(height: 14),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _MiniCard(
                        key: const ValueKey('fresh_day'),
                        emoji: gameOfDay.emoji ?? '⭐',
                        label: tr('home.game_of_the_day'),
                        value: gameOfDay.title,
                        color: gameOfDay.color,
                        onTap: () => onOpen(gameOfDay),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MiniCard(
                        key: const ValueKey('fresh_week'),
                        emoji: '🏆',
                        label: tr('cloud.week.title'),
                        value: '${WeekScore.read().points}',
                        color: AppThemeController.theme.accent,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const LeaderboardScreen(week: true)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (greeting != null) ...[const SizedBox(height: 16), greeting],
              for (final (title, emoji, list) in panels) ...[
                const SizedBox(height: 16),
                _Panel(title: title, emoji: emoji, games: list, onOpen: onOpen),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.emoji, this.text, {this.count});
  final String emoji, text;
  final int? count;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Pal.text, fontSize: 17, fontWeight: FontWeight.w900)),
          ),
          if (count != null) Text('$count', style: const TextStyle(color: Pal.textDim, fontWeight: FontWeight.w800)),
        ],
      );
}

/// Picture of a game: its emoji, or its icon.
Widget _art(GameInfo g, double size) => g.emoji != null
    ? Text(g.emoji!, textScaler: TextScaler.noScaling, style: TextStyle(fontSize: size, height: 1.1))
    : Icon(g.icon, color: Colors.white, size: size);

bool _isNew(GameInfo g) => !g.comingSoon && kStageNewGames.contains(g.id);

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: const Color(0xFF15803D), borderRadius: BorderRadius.circular(10)),
        child: Text(text,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
      );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.g, required this.onTap});
  final GameInfo g;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final art = math.min(MediaQuery.sizeOf(context).width * 0.28, 130.0);
    return ThemeStyle.frame(
      radius: 30,
      Pressable(
        key: const ValueKey('fresh_hero'),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 168),
          padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(g.color, Colors.black, 0.2)!, Color.lerp(g.color, Colors.black, 0.62)!],
            ),
            boxShadow: [BoxShadow(color: g.color.withValues(alpha: 0.4), blurRadius: 22, offset: const Offset(0, 8))],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isNew(g)) ...[_Badge(tr('home.new_badge')), const SizedBox(height: 8)],
                    Text(g.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900, height: 1.2)),
                    const SizedBox(height: 4),
                    Text(g.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: 13, height: 1.3)),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(10, 7, 16, 7),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.play_arrow_rounded, color: Color.lerp(g.color, Colors.black, 0.5), size: 20),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(tr('home.play_now'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Color.lerp(g.color, Colors.black, 0.6), fontWeight: FontWeight.w900, fontSize: 14)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Transform.rotate(angle: 0.12, child: _art(g, art)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small card: picture, a label and one value.
class _MiniCard extends StatelessWidget {
  const _MiniCard({super.key, required this.emoji, required this.label, required this.value, required this.color, required this.onTap});
  final String emoji, label, value;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: Color.alphaBlend(color.withValues(alpha: 0.3), AppThemeController.theme.bg1),
            border: Border.all(color: color.withValues(alpha: 0.6)),
          ),
          child: Row(
            children: [
              Text(emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Pal.text, fontSize: 11, fontWeight: FontWeight.w700)),
                    Text(value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// All games of one category, like a folder of app icons.
class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.emoji, required this.games, required this.onOpen});
  final String title, emoji;
  final List<GameInfo> games;
  final ValueChanged<GameInfo> onOpen;

  @override
  Widget build(BuildContext context) {
    final t = AppThemeController.theme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: Color.alphaBlend(Colors.white.withValues(alpha: 0.05), t.bg1.withValues(alpha: 0.75)),
        border: Border.all(color: Pal.glassBorder),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final cols = math.max(3, c.maxWidth ~/ 130);
          return Column(
            children: [
              Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: _Title(emoji, title, count: games.length)),
              const SizedBox(height: 12),
              for (var i = 0; i < games.length; i += cols)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var j = i; j < i + cols; j++)
                        Expanded(
                          child: j < games.length
                              ? _GameIcon(key: ValueKey('game_${games[j].id}'), g: games[j], onTap: () => onOpen(games[j]))
                              : const SizedBox(),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One game as an app icon with its name under it.
class _GameIcon extends StatelessWidget {
  const _GameIcon({super.key, required this.g, required this.onTap, this.round = false});
  final GameInfo g;
  final VoidCallback onTap;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final size = round ? 60.0 : 66.0;
    return Semantics(
      button: true,
      child: Pressable(
        onTap: onTap,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Opacity(
                  opacity: g.comingSoon ? 0.5 : 1,
                  child: Container(
                    width: size,
                    height: size,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(round ? size / 2 : 20),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color.lerp(g.color, Colors.white, 0.22)!, Color.lerp(g.color, Colors.black, 0.3)!],
                      ),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.5),
                      boxShadow: [BoxShadow(color: g.color.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))],
                    ),
                    child: _art(g, size * 0.5),
                  ),
                ),
                if (g.comingSoon)
                  const Positioned(right: -4, top: -4, child: Text('🔒', style: TextStyle(fontSize: 16)))
                else if (!round && _isNew(g))
                  Positioned(right: -10, top: -6, child: _Badge(tr('home.new_badge'))),
              ],
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                g.title,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Pal.text, fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio.dart';
import '../cloud/sync_service.dart';
import '../daily/daily_toast.dart';
import '../i18n/i18n.dart';
import '../ui/ui.dart';
import 'player_level.dart';

String levelTitleText(LevelTitle t) => '${t.emoji} ${tr('level.title.${t.id}')}';

/// Round badge: the level number in a frame of the title's colour, with a
/// ring that fills up towards the next level.
class LevelBadge extends StatelessWidget {
  const LevelBadge({super.key, this.size = 56, this.level, this.fill});
  final double size;

  /// Defaults: the player's own level and progress.
  final int? level;
  final double? fill;

  @override
  Widget build(BuildContext context) {
    final l = level ?? PlayerLevel.level;
    final t = PlayerLevel.titleFor(l);
    final (a, b) = PlayerLevel.progress;
    final f = fill ?? (level == null ? a / b : 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: f.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(
          painter: _RingPainter(v, t.color),
          child: Padding(
            padding: EdgeInsets.all(size * 0.11),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [Color.lerp(t.color, Colors.white, 0.25)!, Color.lerp(t.color, Colors.black, 0.45)!]),
                boxShadow: [BoxShadow(color: t.color.withValues(alpha: 0.5), blurRadius: size * 0.25)],
              ),
              child: Center(
                child: FittedBox(
                  child: Padding(
                    padding: EdgeInsets.all(size * 0.06),
                    child: Text(
                      '$l',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(color: Colors.white, fontSize: size * 0.36, fontWeight: FontWeight.w900, shadows: const [Shadow(blurRadius: 4)]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fill, this.color);
  final double fill;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * 0.07;
    final r = Rect.fromLTWH(w / 2, w / 2, size.width - w, size.height - w);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = Colors.white.withValues(alpha: 0.12));
    if (fill <= 0) return;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * fill, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [Color.lerp(color, Colors.white, 0.5)!, color],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(r));
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fill != fill || old.color != color;
}

/// XP bar with "120 / 300 XP".
class XpBar extends StatelessWidget {
  const XpBar({super.key});

  @override
  Widget build(BuildContext context) {
    final (a, b) = PlayerLevel.progress;
    final top = PlayerLevel.level >= PlayerLevel.maxLevel;
    final c = PlayerLevel.title.color;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: a / b),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 10, color: c, backgroundColor: Colors.white.withValues(alpha: 0.1)),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        top ? tr('level.max') : tr('level.xp', {'a': a, 'b': b}),
        key: const ValueKey('level_xp'),
        textAlign: TextAlign.end,
        style: const TextStyle(color: Pal.textDim, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    ]);
  }
}

/// Small "level + title" chip for the home header.
class LevelChip extends StatelessWidget {
  const LevelChip({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: PlayerLevel.changes,
        builder: (context, _, _) {
          final t = PlayerLevel.title;
          return GlassCard(
            key: const ValueKey('level_chip'),
            blur: 0,
            radius: 20,
            glow: t.color.withValues(alpha: 0.5),
            padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
            onTap: () => LevelScreen.open(context),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const LevelBadge(size: 34),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  tr('level.title.${t.id}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.color, fontSize: 13, fontWeight: FontWeight.w900),
                ),
              ),
            ]),
          );
        },
      );
}

/// Profile card: badge, title, XP bar and the next title.
class LevelCard extends StatelessWidget {
  const LevelCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: PlayerLevel.changes,
        builder: (context, _, _) {
          final l = PlayerLevel.level;
          final t = PlayerLevel.title;
          final next = PlayerLevel.nextTitle(l);
          return GlassCard(
            key: const ValueKey('level_card'),
            blur: 0,
            glow: t.color,
            onTap: () => LevelScreen.open(context),
            child: Row(children: [
              const LevelBadge(size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('level.lv', {'n': l}), style: const TextStyle(color: Pal.textDim, fontSize: 12, fontWeight: FontWeight.w800)),
                  Text(levelTitleText(t), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.color, fontSize: 18, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  const XpBar(),
                  if (next != null)
                    Text(
                      tr('level.next_title', {'title': levelTitleText(next), 'n': next.from}),
                      maxLines: 2,
                      style: const TextStyle(color: Pal.textDim, fontSize: 12),
                    ),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Pal.textDim),
            ]),
          );
        },
      );
}

/// Everything about levels: the player's badge, how XP is earned and the
/// ladder of titles.
class LevelScreen extends StatelessWidget {
  const LevelScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LevelScreen()));

  @override
  Widget build(BuildContext context) {
    final l = PlayerLevel.level;
    final t = PlayerLevel.title;
    Widget how(String emoji, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SizedBox(width: 30, child: Text(emoji, style: const TextStyle(fontSize: 18))),
            Expanded(child: Text(text, style: const TextStyle(color: Pal.text, fontSize: 14, fontWeight: FontWeight.w600))),
          ]),
        );
    return GameScaffold(
      title: tr('level.screen'),
      tint: t.color,
      body: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 28), children: [
        Center(child: const LevelBadge(size: 132)),
        const SizedBox(height: 10),
        Text(levelTitleText(t),
            key: const ValueKey('level_title'), textAlign: TextAlign.center, style: TextStyle(color: t.color, fontSize: 24, fontWeight: FontWeight.w900)),
        Text(tr('level.lv', {'n': l}), textAlign: TextAlign.center, style: const TextStyle(color: Pal.textDim, fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        const XpBar(),
        const SizedBox(height: 18),
        GlassCard(
          blur: 0,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('level.how'), style: const TextStyle(color: Pal.text, fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            how('🎮', tr('level.how_game', {'n': PlayerLevel.perGame})),
            how('🏆', tr('level.how_win', {'n': PlayerLevel.perWin})),
            how('⭐', tr('level.how_star', {'n': PlayerLevel.perStar})),
            how('☀️', tr('level.how_day', {'n': PlayerLevel.perDay})),
            how('🪙', tr('level.how_coins', {'n': PlayerLevel.coinsFor(l + 1)})),
          ]),
        ),
        const SizedBox(height: 18),
        Text(tr('level.titles'), style: const TextStyle(color: Pal.text, fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        for (final x in PlayerLevel.titles)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Opacity(
              opacity: l >= x.from ? 1 : 0.5,
              child: GlassCard(
                key: ValueKey('level_rank_${x.id}'),
                blur: 0,
                glow: x == t ? x.color : null,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(children: [
                  LevelBadge(size: 40, level: x.from, fill: l >= x.from ? 1 : 0),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(levelTitleText(x),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: x.color, fontSize: 15, fontWeight: FontWeight.w900)),
                  ),
                  Text(tr('level.from', {'n': x.from}), style: const TextStyle(color: Pal.textDim, fontSize: 12)),
                  const SizedBox(width: 6),
                  Icon(l >= x.from ? Icons.check_circle_rounded : Icons.lock_rounded, color: l >= x.from ? x.color : Pal.textDim, size: 20),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// A small celebration when a new level is reached (wired up once at start).
StreamSubscription<LevelUp>? _levelToasts;
void installLevelUpToast() {
  // Records from the cloud can raise the level (no coins for those).
  SyncService.I.lastSynced.addListener(PlayerLevel.recheck);
  _levelToasts ??= PlayerLevel.levelUps.listen((u) {
    AppAudio.play(Sound.levelup);
    final t = u.newTitle ?? PlayerLevel.titleFor(u.level);
    showDailyToast(
      emoji: t.emoji,
      color: t.color,
      title: tr('level.up', {'n': u.level}),
      subtitle: u.newTitle != null ? tr('level.new_title', {'title': tr('level.title.${t.id}')}) : tr('level.coins', {'n': u.coins}),
    );
  });
}

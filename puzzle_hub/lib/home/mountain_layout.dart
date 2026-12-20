import 'dart:math' as math;

import 'package:flutter/material.dart';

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

/// The default home (3.3.0): a walk down a mountain. The first screen is the
/// snowy peak with the top game on its summit and birds flying below it; a
/// trail then leads down through rock, forest, meadow and lake, one part per
/// category, past every other game.
class MountainHome extends StatelessWidget {
  const MountainHome({
    super.key,
    required this.header,
    required this.games,
    required this.gameOfDay,
    required this.categories,
    required this.onOpen,
    this.bottomInset = 0,
  });

  final Widget header;
  final List<GameInfo> games;
  final GameInfo gameOfDay;

  /// (label, emoji, game ids) per part of the trail.
  final List<(String, String, List<String>)> categories;
  final ValueChanged<GameInfo> onOpen;
  final double bottomInset;

  /// The game played last (not [hero]), or null for a new player.
  static GameInfo? lastPlayed(List<GameInfo> games, GameInfo hero) {
    GameInfo? best;
    var at = -1;
    for (final g in games) {
      if (g.comingSoon || g == hero || Rewards.plays(g.id) == 0) continue;
      final t = Storage.getInt('rec.${g.id}.last');
      if (t > at) (best, at) = (g, t);
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    if (games.isEmpty) return header;
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 360 ? 12.0 : 16.0;
    final hero = games.firstWhere((g) => !g.comingSoon, orElse: () => games.first);
    final last = lastPlayed(games, hero);
    final listed = {for (final c in categories) ...c.$3};
    final byId = {for (final g in games) g.id: g};
    final zones = [
      for (final (title, emoji, ids) in categories) (title, emoji, [for (final id in ids) ?byId[id]]),
      (tr('home.shelf.more'), '✨', [for (final g in games) if (!listed.contains(g.id)) g]),
    ].where((z) => z.$3.isNotEmpty).toList();
    final season = ThemeStyle.greetingLine();
    final next = last ?? gameOfDay;

    return SingleChildScrollView(
      key: const ValueKey('mountain_layout'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(padding: EdgeInsets.fromLTRB(pad, 14, pad, 0), child: header),
          if (season != null)
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 8, pad, 0),
              child: Text(season,
                  key: const ValueKey('mountain_season'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppThemeController.theme.highlight, fontSize: 14, fontWeight: FontWeight.w900)),
            ),
          _Peak(
            hero: hero,
            onHero: () => onOpen(hero),
            signs: Padding(
              padding: EdgeInsets.symmetric(horizontal: pad),
              child: Row(
                children: [
                  Expanded(
                    child: _Sign(
                      key: const ValueKey('mountain_next'),
                      emoji: next.emoji ?? '⭐',
                      label: tr(last != null ? 'home.journey.continue' : 'home.game_of_the_day'),
                      value: next.title,
                      onTap: () => onOpen(next),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Sign(
                      key: const ValueKey('mountain_week'),
                      emoji: '🏆',
                      label: tr('cloud.week.title'),
                      value: '${WeekScore.read().points}',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const LeaderboardScreen(week: true)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (final (i, (title, emoji, list)) in zones.indexed)
            _Zone(
              index: i,
              title: title,
              emoji: emoji,
              games: list,
              onOpen: onOpen,
              bottom: i == zones.length - 1 ? bottomInset + 10 : 0,
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ colours

/// Colours of one part of the mountain (ridge at its top, ground below).
class _Ground {
  const _Ground(this.top, this.bottom, this.kind);
  final Color top, bottom;
  final _Kind kind;
}

enum _Kind { rock, forest, meadow, lake }

const _grounds = [
  _Ground(Color(0xFF5C6DA6), Color(0xFF3A4878), _Kind.rock),
  _Ground(Color(0xFF2C6A5C), Color(0xFF184438), _Kind.forest),
  _Ground(Color(0xFF4F8A3C), Color(0xFF2B5C2A), _Kind.meadow),
  _Ground(Color(0xFF2480A0), Color(0xFF124B68), _Kind.lake),
];

/// The mountain takes a little of the theme's colour.
_Ground _ground(int i) {
  final g = _grounds[i % _grounds.length];
  final tint = AppThemeController.theme.bg1;
  return _Ground(Color.lerp(g.top, tint, 0.14)!, Color.lerp(g.bottom, tint, 0.2)!, g.kind);
}

// --------------------------------------------------------------------- peak

class _Peak extends StatelessWidget {
  const _Peak({required this.hero, required this.onHero, required this.signs});
  final GameInfo hero;
  final VoidCallback onHero;
  final Widget signs;

  static const height = 402.0;

  /// Summit of the big mountain, from the top of the scene.
  static const summit = 84.0;

  @override
  Widget build(BuildContext context) {
    final t = AppThemeController.theme;
    final w = MediaQuery.sizeOf(context).width;
    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _PeakPainter(glow: Color.lerp(const Color(0xFFFF9E5E), t.orb2, 0.35)!, ground: _ground(0))),
            ),
          ),
          // Birds below the summit, in front of the rock.
          const Positioned.fill(child: FlyingBirds()),
          // The top game sits on the summit.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: Pressable(
                key: const ValueKey('mountain_hero'),
                onTap: onHero,
                child: SizedBox(
                  width: math.min(w * 0.72, 320),
                  height: 290,
                  child: Column(
                    children: [
                      SizedBox(height: summit + 10, child: Align(alignment: Alignment.bottomCenter, child: _art(hero, 80))),
                      const SizedBox(height: 60),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: math.min(w * 0.6, 260)),
                            child: Column(
                              children: [
                                Text(
                                  hero.title,
                                  maxLines: 2,
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 23,
                                    height: 1.15,
                                    fontWeight: FontWeight.w900,
                                    shadows: [Shadow(color: Color(0xCC1B2347), blurRadius: 8)],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_isNew(hero)) ...[_Badge(tr('home.new_badge')), const SizedBox(width: 8)],
                                    Flexible(child: _PlayPill(color: hero.color)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(left: 0, right: 0, bottom: 14, child: signs),
        ],
      ),
    );
  }
}

class _PlayPill extends StatelessWidget {
  const _PlayPill({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ink = Color.lerp(color, Colors.black, 0.55)!;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 16, 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.play_arrow_rounded, color: ink, size: 20),
          const SizedBox(width: 4),
          Flexible(
            child: Text(tr('home.play_now'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 14)),
          ),
        ],
      ),
    );
  }
}

class _PeakPainter extends CustomPainter {
  const _PeakPainter({required this.glow, required this.ground});
  final Color glow;
  final _Ground ground;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..isAntiAlias = true;
    final w = s.width, h = s.height, cx = w / 2;
    // Warm sky near the horizon; the theme's own sky shows above it.
    p.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [glow.withValues(alpha: 0), glow.withValues(alpha: 0.75)],
      stops: const [0, 0.75],
    ).createShader(Offset.zero & s);
    canvas.drawRect(Offset.zero & s, p);

    // Sun behind the left ridge.
    final sun = Offset(w * 0.15, 112);
    p.shader = RadialGradient(colors: [const Color(0xFFFFE9A8).withValues(alpha: 0.75), const Color(0x00FFE9A8)])
        .createShader(Rect.fromCircle(center: sun, radius: 92));
    canvas.drawCircle(sun, 92, p);
    p.shader = null;
    p.color = const Color(0xFFFFEDB5);
    canvas.drawCircle(sun, 25, p);

    // Far range.
    void range(List<Offset> pts, Color c) {
      final path = Path()..moveTo(0, h);
      for (final o in pts) {
        path.lineTo(o.dx * w, o.dy);
      }
      path
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(path, Paint()..color = c);
    }

    range(const [
      Offset(0, 190), Offset(0.1, 150), Offset(0.2, 196), Offset(0.3, 160), Offset(0.45, 220), Offset(0.62, 176), //
      Offset(0.76, 138), Offset(0.88, 186), Offset(1, 146),
    ], Color.lerp(ground.top, glow, 0.5)!);

    // The big mountain: light side, dark side, snow.
    const top = _Peak.summit;
    final base = h;
    final half = math.max(w * 0.62, 260.0);
    final light = Color.lerp(ground.top, Colors.white, 0.16)!;
    final dark = Color.lerp(ground.top, Colors.black, 0.28)!;
    double lx(double y) => cx - half * math.pow((y - top) / (base - top), 0.86);
    double rx(double y) => cx + half * math.pow((y - top) / (base - top), 0.86);
    final left = Path()..moveTo(cx, top);
    final right = Path()..moveTo(cx, top);
    for (var i = 1; i <= 24; i++) {
      final y = top + (base - top) * i / 24;
      final j = i.isEven ? 4.0 : -4.0; // a rough outline
      left.lineTo(lx(y) + j, y);
      right.lineTo(rx(y) + j, y);
    }
    final fold = Path()
      ..moveTo(cx, top)
      ..lineTo(cx + 16, top + 60)
      ..lineTo(cx - 6, top + 120)
      ..lineTo(cx + 30, top + 200)
      ..lineTo(cx + 8, base);
    Path side(Path outline, double corner) => Path()
      ..addPath(outline, Offset.zero)
      ..lineTo(corner, base)
      ..lineTo(cx + 8, base)
      ..lineTo(cx + 30, top + 200)
      ..lineTo(cx - 6, top + 120)
      ..lineTo(cx + 16, top + 60)
      ..close();
    final bounds = Rect.fromLTRB(0, top, w, base);
    canvas.drawPath(
      side(left, lx(base)),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light, ground.top]).createShader(bounds),
    );
    canvas.drawPath(
      side(right, rx(base)),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [dark, ground.top]).createShader(bounds),
    );
    canvas.drawPath(
      fold,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.black.withValues(alpha: 0.12),
    );
    // Snow cap with a jagged lower edge.
    const snow = 56.0;
    final cap = Path()..moveTo(cx, top - 2);
    for (final d in const [14.0, 28, 42, snow]) {
      cap.lineTo(rx(top + d) + 1, top + d);
    }
    final l = lx(top + snow), r = rx(top + snow);
    for (var i = 1; i < 8; i++) {
      cap.lineTo(r + (l - r) * i / 8, top + snow + (i.isOdd ? 15 : -11));
    }
    for (final d in const [snow, 42.0, 28, 14]) {
      cap.lineTo(lx(top + d) - 1, top + d);
    }
    cap.close();
    canvas.drawPath(cap, Paint()..color = const Color(0xFFF4F8FF));
    canvas.save();
    canvas.clipPath(cap);
    canvas.drawRect(Rect.fromLTRB(cx + 5, top - 4, w, top + snow + 20), Paint()..color = const Color(0xFF8FA6D8).withValues(alpha: 0.5));
    canvas.restore();

    // Lower slopes in front, down to the colour the trail starts on.
    final front = Path()..moveTo(0, h - 96);
    for (final o in const [Offset(0.12, 112), Offset(0.28, 84), Offset(0.5, 98), Offset(0.7, 80), Offset(0.86, 108), Offset(1, 90)]) {
      front.lineTo(o.dx * w, h - o.dy);
    }
    front
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      front,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(ground.top, Colors.black, 0.1)!, ground.top])
            .createShader(Rect.fromLTRB(0, h - 112, w, h)),
    );
  }

  @override
  bool shouldRepaint(_PeakPainter old) => old.glow != glow || old.ground.top != ground.top;
}

// -------------------------------------------------------------------- birds

/// A big bird and a small flock crossing the valley, and slow clouds.
class FlyingBirds extends StatefulWidget {
  const FlyingBirds({super.key, this.low = false});

  /// Further down the trail: only a few small birds.
  final bool low;

  @override
  State<FlyingBirds> createState() => _FlyingBirdsState();
}

class _FlyingBirdsState extends State<FlyingBirds> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(seconds: widget.low ? 19 : 24));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Remove animations" in the phone's settings: the birds stand still.
    if (MediaQuery.disableAnimationsOf(context)) {
      _c
        ..stop()
        ..value = 0.22;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _BirdPainter(_c, widget.low))),
      );
}

class _BirdPainter extends CustomPainter {
  _BirdPainter(this.t, this.low) : super(repaint: t);
  final Animation<double> t;
  final bool low;

  /// (start, height, size) of the flock's birds around its leader.
  static const _flock = [Offset(0, 0), Offset(-26, 11), Offset(-24, -13), Offset(-50, 20), Offset(-48, -22)];

  @override
  void paint(Canvas canvas, Size s) {
    canvas.clipRect(Offset.zero & s);
    final v = t.value, w = s.width;
    double across(double phase) => -80 + (w + 160) * ((v + phase) % 1);
    if (low) {
      for (final (i, o) in _flock.take(3).indexed) {
        _bird(canvas, Offset(across(0.35) + o.dx, 26 + o.dy * 0.7 + 5 * math.sin(v * math.pi * 6)), 0.62, v * 46 + i * 0.3, false);
      }
      return;
    }
    // Clouds drift at the mountain's sides.
    for (final (phase, y, k) in const [(0.05, 150.0, 1.0), (0.6, 206.0, 0.75)]) {
      final x = across(phase);
      final p = Paint()..color = Colors.white.withValues(alpha: 0.2);
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 92 * k, height: 20 * k), p);
      canvas.drawOval(Rect.fromCenter(center: Offset(x - 12 * k, y - 9 * k), width: 46 * k, height: 24 * k), p);
    }
    // The flock flies to the right, high; the big bird to the left, below the peak.
    for (final (i, o) in _flock.indexed) {
      _bird(canvas, Offset(across(0.02) + o.dx, 138 + o.dy + 7 * math.sin(v * math.pi * 4)), 0.6, v * 54 + i * 0.35, false);
    }
    final x = w + 80 - (w + 160) * ((v * 2 + 0.3) % 1);
    _bird(canvas, Offset(x, 302 + 9 * math.sin(v * math.pi * 8)), 1.5, v * 40, true);
  }

  /// One bird with beating wings. [flap] counts wing beats.
  void _bird(Canvas canvas, Offset at, double k, double flap, bool toLeft) {
    final up = math.sin(flap * math.pi * 2); // 1 = wings up
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(toLeft ? -k : k, k);
    final body = Paint()..color = Colors.white;
    final wing = Paint()..color = const Color(0xFFDCE6FA);
    final tip = -17 * up + 2;
    // Far wing, body, near wing.
    canvas.drawPath(
      Path()
        ..moveTo(5, 0)
        ..quadraticBezierTo(3, tip * 0.7 - 4, -7, tip - 3)
        ..quadraticBezierTo(-5, tip * 0.3, -5, 1)
        ..close(),
      wing,
    );
    canvas.drawPath(
      Path()
        ..moveTo(17, -2)
        ..quadraticBezierTo(8, -6, -4, -2)
        ..lineTo(-17, -4)
        ..lineTo(-14, 1)
        ..quadraticBezierTo(2, 7, 13, 1)
        ..close(),
      body,
    );
    canvas.drawPath(
      Path()
        ..moveTo(7, 0)
        ..quadraticBezierTo(9, tip * 0.8 - 2, -1, tip)
        ..quadraticBezierTo(-3, tip * 0.35 + 2, -6, 2)
        ..close(),
      body,
    );
    // Beak and eye.
    canvas.drawPath(
      Path()
        ..moveTo(16, -3)
        ..lineTo(23, -1)
        ..lineTo(15, 0)
        ..close(),
      Paint()..color = const Color(0xFFFFA726),
    );
    canvas.drawCircle(const Offset(12.5, -2.4), 1, Paint()..color = const Color(0xFF263159));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BirdPainter old) => old.low != low || old.t != t;
}

// -------------------------------------------------------------------- trail

/// One category: its ridge, its sign and its games along the trail.
class _Zone extends StatelessWidget {
  const _Zone({required this.index, required this.title, required this.emoji, required this.games, required this.onOpen, required this.bottom});
  final int index;
  final String title, emoji;
  final List<GameInfo> games;
  final ValueChanged<GameInfo> onOpen;
  final double bottom;

  static const _first = 92.0, _step = 76.0, _tail = 74.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth, cx = w / 2;
          final dx = math.min(w * 0.26, 150.0);
          final stops = [for (var i = 0; i < games.length; i++) Offset(cx + (i.isEven ? -dx : dx), _first + 34 + i * _step)];
          final h = _first + games.length * _step + _tail + bottom;
          final slot = math.min(w * 0.46, 190.0);
          return SizedBox(
            height: h,
            child: Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _ZonePainter(index: index, ground: _ground(index), above: index == 0 ? null : _ground(index - 1), stops: stops)),
                  ),
                ),
                if (index.isOdd) const Positioned(left: 0, right: 0, top: 0, height: 64, child: FlyingBirds(low: true)),
                Positioned(
                  left: 24,
                  right: 24,
                  top: index == 0 ? 6 : 40,
                  child: Center(child: _Plank('$emoji  $title')),
                ),
                for (final (i, g) in games.indexed)
                  Positioned(
                    left: stops[i].dx - slot / 2,
                    top: stops[i].dy - 34,
                    width: slot,
                    child: _Stop(key: ValueKey('game_${g.id}'), g: g, onTap: () => onOpen(g)),
                  ),
              ],
            ),
          );
        },
      );
}

class _ZonePainter extends CustomPainter {
  const _ZonePainter({required this.index, required this.ground, required this.above, required this.stops});
  final int index;
  final _Ground ground;
  final _Ground? above;
  final List<Offset> stops;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, rng = math.Random(index * 7 + 3);
    // The ground above reaches down to this ridge.
    if (above != null) canvas.drawRect(Rect.fromLTWH(0, -1, w, 71), Paint()..color = above!.bottom);
    final fill = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ground.top, ground.bottom]).createShader(Offset.zero & s);
    final ridge = Path();
    if (above == null) {
      ridge.addRect(Offset.zero & s);
    } else {
      final soft = ground.kind == _Kind.meadow || ground.kind == _Kind.lake;
      ridge.moveTo(0, 46);
      const n = 6;
      for (var i = 1; i <= n; i++) {
        final x = w * i / n, y = i.isOdd ? 12 + rng.nextDouble() * 12 : 40 + rng.nextDouble() * 14;
        if (soft) {
          ridge.quadraticBezierTo(w * (i - 0.5) / n, i.isOdd ? y - 8 : y + 6, x, y);
        } else {
          ridge.lineTo(x, y);
        }
      }
      ridge
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(ridge.shift(const Offset(0, -7)), Paint()..color = Color.lerp(ground.top, Colors.white, 0.22)!);
    }
    canvas.drawPath(ridge, fill);
    _decor(canvas, s, rng);
    _trail(canvas, s);
  }

  void _trail(Canvas canvas, Size s) {
    final cx = s.width / 2;
    final path = Path()..moveTo(cx, 0);
    var from = Offset(cx, 0);
    for (final to in [...stops, Offset(cx, s.height)]) {
      final my = (from.dy + to.dy) / 2;
      path.cubicTo(from.dx, my, to.dx, my, to.dx, to.dy);
      from = to;
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 15
        ..strokeCap = StrokeCap.round
        ..color = Colors.black.withValues(alpha: 0.16),
    );
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFE7B3).withValues(alpha: 0.85);
    for (final m in path.computeMetrics()) {
      for (var d = 6.0; d < m.length; d += 17) {
        canvas.drawPath(m.extractPath(d, math.min(d + 8, m.length)), dash);
      }
    }
  }

  void _decor(Canvas canvas, Size s, math.Random rng) {
    final w = s.width;
    final p = Paint();
    // Things stand at the far side of each stop, where the trail is not.
    for (final (i, stop) in stops.indexed) {
      final left = stop.dx > w / 2;
      for (var k = 0; k < 3; k++) {
        final x = (left ? 0.03 : 0.75) * w + rng.nextDouble() * w * 0.22;
        final y = stop.dy - 2 + rng.nextDouble() * 16 + k * 3;
        final size = 0.75 + rng.nextDouble() * 0.5;
        switch (ground.kind) {
          case _Kind.rock:
            if (k < 2) _rock(canvas, Offset(x, y), size);
          case _Kind.forest:
            _pine(canvas, Offset(x, y), size * 1.15);
          case _Kind.meadow:
            if (k == 0 && i.isOdd) {
              _pine(canvas, Offset(x, y), size * 0.8);
            } else {
              p.color = const [Color(0xFFFFD54F), Color(0xFFFF8A80), Color(0xFFFFFFFF)][rng.nextInt(3)].withValues(alpha: 0.85);
              for (var f = 0; f < 4; f++) {
                canvas.drawCircle(Offset(x + rng.nextDouble() * 34, y + rng.nextDouble() * 22), 2.4, p);
              }
            }
          case _Kind.lake:
            p
              ..color = Colors.white.withValues(alpha: 0.22)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..strokeCap = StrokeCap.round;
            canvas.drawPath(
              Path()
                ..moveTo(x, y)
                ..quadraticBezierTo(x + 9, y - 6, x + 18, y)
                ..quadraticBezierTo(x + 27, y + 6, x + 36, y),
              p,
            );
            if (k == 0 && i == 1) _boat(canvas, Offset(x + 10, y - 6));
        }
      }
    }
  }

  void _rock(Canvas canvas, Offset o, double k) {
    final path = Path()
      ..moveTo(o.dx, o.dy + 20 * k)
      ..lineTo(o.dx + 15 * k, o.dy - 8 * k)
      ..lineTo(o.dx + 32 * k, o.dy + 20 * k)
      ..close();
    canvas.drawPath(path, Paint()..color = Color.lerp(ground.bottom, Colors.black, 0.18)!);
    canvas.drawPath(
      Path()
        ..moveTo(o.dx + 15 * k, o.dy - 8 * k)
        ..lineTo(o.dx + 21 * k, o.dy + 2 * k)
        ..lineTo(o.dx + 16 * k, o.dy - 1 * k)
        ..lineTo(o.dx + 10 * k, o.dy + 3 * k)
        ..close(),
      Paint()..color = const Color(0xFFF4F8FF),
    );
  }

  void _pine(Canvas canvas, Offset o, double k) {
    canvas.drawRect(Rect.fromLTWH(o.dx - 2 * k, o.dy + 16 * k, 4 * k, 8 * k), Paint()..color = const Color(0xFF5D4037));
    final green = Paint()..color = Color.lerp(const Color(0xFF0F3D2E), ground.top, 0.25)!;
    for (var i = 0; i < 3; i++) {
      final y = o.dy - 14 * k + i * 10 * k, half = (8 + i * 4) * k;
      canvas.drawPath(
        Path()
          ..moveTo(o.dx, y - 8 * k)
          ..lineTo(o.dx + half, y + 11 * k)
          ..lineTo(o.dx - half, y + 11 * k)
          ..close(),
        green,
      );
    }
  }

  void _boat(Canvas canvas, Offset o) {
    canvas.drawPath(
      Path()
        ..moveTo(o.dx - 18, o.dy)
        ..lineTo(o.dx + 18, o.dy)
        ..lineTo(o.dx + 11, o.dy + 9)
        ..lineTo(o.dx - 11, o.dy + 9)
        ..close(),
      Paint()..color = const Color(0xFF8D5A34),
    );
    canvas.drawPath(
      Path()
        ..moveTo(o.dx, o.dy - 28)
        ..lineTo(o.dx + 15, o.dy - 4)
        ..lineTo(o.dx, o.dy - 4)
        ..close(),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_ZonePainter old) => old.ground.top != ground.top || old.stops.length != stops.length || old.stops.first != stops.first;
}

// ------------------------------------------------------------------ widgets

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
        decoration: BoxDecoration(color: const Color(0xFFB91C1C), borderRadius: BorderRadius.circular(10)),
        child: Text(text,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
      );
}

BoxDecoration _wood(double radius) => BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8A5A33), Color(0xFF5F3A1E)]),
      border: Border.all(color: const Color(0xFFD9A873), width: 1.5),
      boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 10, offset: Offset(0, 4))],
    );

/// Wooden sign with a category's name.
class _Plank extends StatelessWidget {
  const _Plank(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        decoration: _wood(12),
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
      );
}

/// Wooden card: picture, a label and one value.
class _Sign extends StatelessWidget {
  const _Sign({super.key, required this.emoji, required this.label, required this.value, required this.onTap});
  final String emoji, label, value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: _wood(16),
          child: Row(
            children: [
              Text(emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFFFFE7B3), fontSize: 11, fontWeight: FontWeight.w700)),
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

/// One game on the trail: a round badge with its name below.
class _Stop extends StatelessWidget {
  const _Stop({super.key, required this.g, required this.onTap});
  final GameInfo g;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Pressable(
          onTap: onTap,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Opacity(
                    opacity: g.comingSoon ? 0.55 : 1,
                    child: Container(
                      width: 68,
                      height: 68,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color.lerp(g.color, Colors.white, 0.25)!, Color.lerp(g.color, Colors.black, 0.3)!],
                        ),
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 10, offset: Offset(0, 5))],
                      ),
                      child: _art(g, 33),
                    ),
                  ),
                  if (g.comingSoon)
                    const Positioned(right: -2, top: -2, child: Text('🔒', style: TextStyle(fontSize: 17)))
                  else if (_isNew(g))
                    Positioned(right: -12, top: -3, child: _Badge(tr('home.new_badge'))),
                ],
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFF101634).withValues(alpha: 0.62), borderRadius: BorderRadius.circular(11)),
                child: Text(
                  g.title,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800, height: 1.2),
                ),
              ),
            ],
          ),
        ),
      );
}

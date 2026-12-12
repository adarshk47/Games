import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/game_info.dart';
import '../core/i18n/i18n.dart';
import '../core/ui/app_theme.dart';
import '../core/ui/ui.dart';
import 'theme_styles.dart';

/// "Galaxy Orbit" home: the game of the day glows as the sun in the middle,
/// the other games circle it as planets on three orbits (slowly, and the
/// player can spin them with a swipe). Games that do not fit are listed below.
class GalaxyHome extends StatefulWidget {
  const GalaxyHome({
    super.key,
    required this.header,
    required this.games,
    required this.sun,
    required this.onOpen,
    this.bottomInset = 0,
  });

  final Widget header;
  final List<GameInfo> games;

  /// The game in the middle (game of the day).
  final GameInfo sun;
  final ValueChanged<GameInfo> onOpen;
  final double bottomInset;

  /// Planets per orbit, inner to outer.
  static const orbitSizes = [6, 9, 12];

  /// Orbit radii as a share of half the galaxy width, inner to outer.
  static const orbitRadii = [0.46, 0.68, 0.9];

  @override
  State<GalaxyHome> createState() => _GalaxyHomeState();
}

class _GalaxyHomeState extends State<GalaxyHome> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 90))..repeat();

  /// Extra turn added by the player's swipes (radians).
  double _drag = 0;

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < 360 ? 12.0 : 16.0;
    final side = width - hPad * 2;
    final others = [for (final g in widget.games) if (g.id != widget.sun.id) g];
    final orbits = <List<GameInfo>>[];
    var i = 0;
    for (final n in GalaxyHome.orbitSizes) {
      orbits.add(others.skip(i).take(n).toList());
      i += n;
    }
    final rest = others.skip(i).toList();
    final t = AppThemeController.theme;

    return CustomScrollView(
      key: const ValueKey('galaxy_layout'),
      slivers: [
        SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 4), child: widget.header)),
        if (ThemeStyle.greeting() case final greet?)
          SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 0), child: greet)),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 0),
            child: GestureDetector(
              // Swipe sideways to spin the planets.
              onHorizontalDragUpdate: (d) => setState(() => _drag += d.delta.dx / (side / 2)),
              child: SizedBox(
                width: side,
                height: side,
                child: AnimatedBuilder(
                  animation: _spin,
                  builder: (context, _) {
                    final base = _spin.value * 2 * math.pi + _drag;
                    return Stack(clipBehavior: Clip.none, children: [
                      Positioned.fill(child: CustomPaint(painter: _OrbitsPainter(accent: t.accent, glow: t.highlight, t: _spin.value))),
                      for (final (o, ring) in orbits.indexed)
                        for (final (k, g) in ring.indexed)
                          _planet(g, side, o, k, ring.length, base),
                      Center(child: _Sun(g: widget.sun, size: side * 0.24, onTap: () => widget.onOpen(widget.sun))),
                    ]);
                  },
                ),
              ),
            ),
          ),
        ),
        if (rest.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad + 4, 18, hPad, 8),
              child: Text('✨ ${tr('home.shelf.more')}', style: const TextStyle(color: Pal.text, fontSize: 16, fontWeight: FontWeight.w900)),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            sliver: SliverToBoxAdapter(
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                for (final g in rest) _Planet(key: ValueKey('game_${g.id}'), g: g, size: (side - 30) / 4, onTap: () => widget.onOpen(g)),
              ]),
            ),
          ),
        ],
        SliverToBoxAdapter(child: SizedBox(height: widget.bottomInset + 24)),
      ],
    );
  }

  /// Planet [k] of [n] on orbit [o]; inner orbits turn faster.
  Widget _planet(GameInfo g, double side, int o, int k, int n, double base) {
    final radius = side / 2 * GalaxyHome.orbitRadii[o];
    final speed = [1.6, 1.0, 0.65][o];
    final dir = o.isEven ? 1.0 : -1.0;
    final a = base * speed * dir + 2 * math.pi * k / n + o * 0.4;
    final size = side * [0.12, 0.115, 0.11][o];
    final c = Offset(side / 2 + math.cos(a) * radius, side / 2 + math.sin(a) * radius);
    return Positioned(
      key: ValueKey('game_${g.id}'),
      left: c.dx - size / 2,
      top: c.dy - size / 2 - 1,
      child: _Planet(g: g, size: size, onTap: () => widget.onOpen(g), compact: true),
    );
  }
}

class _Sun extends StatelessWidget {
  const _Sun({required this.g, required this.size, required this.onTap});
  final GameInfo g;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppThemeController.theme;
    return Pressable(
      key: const ValueKey('galaxy_sun'),
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [t.highlight, t.accent, Color.lerp(t.accent, Colors.black, 0.35)!]),
          boxShadow: [BoxShadow(color: t.accent.withValues(alpha: 0.7), blurRadius: 30, spreadRadius: 4)],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          g.emoji != null ? Text(g.emoji!, style: TextStyle(fontSize: size * 0.3)) : Icon(g.icon, color: Colors.white, size: size * 0.3),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 14),
              Flexible(
                child: Text(tr('home.play_now'), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Planet extends StatelessWidget {
  const _Planet({super.key, required this.g, required this.size, required this.onTap, this.compact = false});
  final GameInfo g;
  final double size;
  final VoidCallback onTap;

  /// On an orbit: round planet with a tiny name below. Below the galaxy: a
  /// tile with the full name.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = g.color;
    final ball = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [Color.lerp(c, Colors.white, 0.45)!, c, Color.lerp(c, Colors.black, 0.5)!],
        ),
        boxShadow: [BoxShadow(color: c.withValues(alpha: 0.55), blurRadius: 10)],
      ),
      child: Stack(alignment: Alignment.center, children: [
        g.emoji != null ? Text(g.emoji!, style: TextStyle(fontSize: size * 0.48)) : Icon(g.icon, color: Colors.white, size: size * 0.48),
        if (g.comingSoon) Positioned(right: 0, top: 0, child: Text('🔒', style: TextStyle(fontSize: size * 0.24))),
      ]),
    );
    return Pressable(
      onTap: onTap,
      child: SizedBox(
        width: compact ? size : size,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ball,
          const SizedBox(height: 2),
          Text(g.title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: TextStyle(color: Pal.text, fontSize: compact ? 8.5 : 11, fontWeight: FontWeight.w800, height: 1.1)),
        ]),
      ),
    );
  }
}

/// Faint orbit rings and twinkling stars behind the planets.
class _OrbitsPainter extends CustomPainter {
  _OrbitsPainter({required this.accent, required this.glow, required this.t});
  final Color accent, glow;
  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var o = 0; o < 3; o++) {
      ring.color = Color.lerp(accent, glow, o / 2)!.withValues(alpha: 0.28);
      canvas.drawCircle(c, s.width / 2 * GalaxyHome.orbitRadii[o], ring);
    }
    final star = Paint();
    for (var i = 0; i < 40; i++) {
      final seed = (i * 0.6180339) % 1.0;
      final tw = 0.5 + 0.5 * math.sin(2 * math.pi * (t * 6 + seed));
      star.color = Colors.white.withValues(alpha: 0.15 + 0.45 * tw);
      canvas.drawCircle(Offset(s.width * ((i * 0.377) % 1.0), s.height * seed), 1 + (i % 3) * 0.5, star);
    }
  }

  @override
  bool shouldRepaint(_OrbitsPainter o) => o.t != t || o.accent != accent;
}

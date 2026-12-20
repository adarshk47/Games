import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/cloud/leaderboard_screen.dart';
import '../core/cloud/week_score.dart';
import '../core/game_info.dart';
import '../core/i18n/i18n.dart';
import '../core/release_stage.dart';
import '../core/ui/app_theme.dart';
import '../core/ui/ui.dart';
import 'mountain_layout.dart' show MountainHome;
import 'theme_styles.dart';

/// "Travel" home: a plane with the top game's boarding pass first, then the
/// games ride along – in train coaches, trucks on a highway, on motorbikes
/// and in sailing boats. The vehicles stay in place and the scenery rushes
/// past, so every game can be tapped while it is "running".
class TravelHome extends StatefulWidget {
  const TravelHome({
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

  /// (label, emoji, game ids) per vehicle kind.
  final List<(String, String, List<String>)> categories;
  final ValueChanged<GameInfo> onOpen;
  final double bottomInset;

  @override
  State<TravelHome> createState() => _TravelHomeState();
}

class _TravelHomeState extends State<TravelHome> with SingleTickerProviderStateMixin {
  /// One loop of all scenery; every movement below repeats a whole number of
  /// times in it, so the loop has no jump.
  late final AnimationController _t = AnimationController(vsync: this, duration: const Duration(seconds: 12));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Remove animations" in the phone's settings: everything is parked.
    if (MediaQuery.disableAnimationsOf(context)) {
      _t.stop();
    } else if (!_t.isAnimating) {
      _t.repeat();
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final games = widget.games;
    if (games.isEmpty) return widget.header;
    final width = MediaQuery.sizeOf(context).width;
    final pad = width < 360 ? 12.0 : 16.0;
    final hero = games.firstWhere((g) => !g.comingSoon, orElse: () => games.first);
    final last = MountainHome.lastPlayed(games, hero);
    final next = last ?? widget.gameOfDay;
    final listed = {for (final c in widget.categories) ...c.$3};
    final byId = {for (final g in games) g.id: g};
    final parts = [
      for (final (title, _, ids) in widget.categories) (title, [for (final id in ids) ?byId[id]]),
      (tr('home.shelf.more'), [for (final g in games) if (!listed.contains(g.id)) g]),
    ].where((p) => p.$2.isNotEmpty).toList();
    final season = ThemeStyle.greetingLine();

    return ListView(
      key: const ValueKey('travel_layout'),
      padding: EdgeInsets.zero,
      children: [
        Padding(padding: EdgeInsets.fromLTRB(pad, 14, pad, 0), child: widget.header),
        if (season != null)
          Padding(
            padding: EdgeInsets.fromLTRB(pad, 8, pad, 0),
            child: Text(season,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppThemeController.theme.highlight, fontSize: 14, fontWeight: FontWeight.w900)),
          ),
        _Flight(
          t: _t,
          hero: hero,
          onHero: () => widget.onOpen(hero),
          pad: pad,
          tickets: [
            _SmallTicket(
              key: const ValueKey('travel_next'),
              emoji: next.emoji ?? '⭐',
              label: tr(last != null ? 'home.journey.continue' : 'home.game_of_the_day'),
              value: next.title,
              onTap: () => widget.onOpen(next),
            ),
            _SmallTicket(
              key: const ValueKey('travel_week'),
              emoji: '🏆',
              label: tr('cloud.week.title'),
              value: '${WeekScore.read().points}',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const LeaderboardScreen(week: true)),
              ),
            ),
          ],
        ),
        for (final (i, (title, list)) in parts.indexed) ...[
          _SignStrip(t: _t, way: _Way.values[i % _Way.values.length], title: title),
          ..._rows(_Way.values[i % _Way.values.length], list, width),
        ],
        // The last scene goes on behind the bottom bar.
        _Strip(
          key: const ValueKey('travel_end'),
          t: _t,
          way: _Way.values[(parts.length - 1) % _Way.values.length],
          height: widget.bottomInset + 10,
          lane: false,
          child: const SizedBox.expand(),
        ),
      ],
    );
  }

  List<Widget> _rows(_Way way, List<GameInfo> list, double width) {
    final wide = math.max(1, width ~/ 620 + (width >= 620 ? 1 : 0));
    final cols = (way == _Way.road ? 2 : 3) * wide;
    // The train starts with its engine.
    final items = <GameInfo?>[if (way == _Way.rail) null, ...list];
    return [
      for (var i = 0; i < items.length; i += cols)
        _Strip(
          t: _t,
          way: way,
          height: switch (way) { _Way.rail => 138, _Way.road => 128, _Way.bike => 146, _Way.sea => 150 },
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var j = i; j < i + cols; j++)
                Expanded(
                  child: j >= items.length
                      ? const SizedBox()
                      : items[j] == null
                          ? CustomPaint(size: const Size(double.infinity, 138), painter: _EnginePainter(_t))
                          : _Ride(key: ValueKey('game_${items[j]!.id}'), t: _t, way: way, g: items[j]!, seat: j, onTap: () => widget.onOpen(items[j]!)),
                ),
            ],
          ),
        ),
    ];
  }
}

/// How the games travel, one kind per category.
enum _Way {
  rail('🚂'),
  road('🚚'),
  bike('🏍️'),
  sea('⛵');

  const _Way(this.emoji);
  final String emoji;
}

// ------------------------------------------------------------------- flight

class _Flight extends StatelessWidget {
  const _Flight({required this.t, required this.hero, required this.onHero, required this.tickets, required this.pad});
  final Animation<double> t;
  final GameInfo hero;
  final VoidCallback onHero;
  final List<Widget> tickets;
  final double pad;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _SkyPainter(t, Color.lerp(const Color(0xFF3B86D6), AppThemeController.theme.orb, 0.2)!)),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(pad, 132, pad, 46),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: [
                    _BoardingPass(g: hero, onTap: onHero),
                    const SizedBox(height: 12),
                    Row(children: [Expanded(child: tickets[0]), const SizedBox(width: 12), Expanded(child: tickets[1])]),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
}

/// Sky, passing clouds, the plane and a city far below.
class _SkyPainter extends CustomPainter {
  _SkyPainter(this.t, this.blue) : super(repaint: t);
  final Animation<double> t;
  final Color blue;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, v = t.value;
    canvas.clipRect(Offset.zero & s);
    canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [blue.withValues(alpha: 0), blue, const Color(0xFFFFC08A)],
          stops: const [0, 0.3, 1],
        ).createShader(Offset.zero & s),
    );
    // Clouds fly past from left to right: the plane heads left.
    void cloud(double phase, double y, double k, int laps, double alpha) {
      final x = -90 * k + (w + 180 * k) * ((v * laps + phase) % 1);
      final p = Paint()..color = Colors.white.withValues(alpha: alpha);
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 120 * k, height: 26 * k), p);
      canvas.drawOval(Rect.fromCenter(center: Offset(x - 16 * k, y - 12 * k), width: 56 * k, height: 34 * k), p);
      canvas.drawOval(Rect.fromCenter(center: Offset(x + 22 * k, y - 9 * k), width: 44 * k, height: 26 * k), p);
    }

    cloud(0.1, 40, 0.6, 2, 0.35);
    cloud(0.55, 96, 0.9, 3, 0.45);
    // City skyline, slow.
    final rng = math.Random(5);
    const block = 30.0;
    final n = (w / block).ceil() + 1;
    final shift = v * n * block;
    for (var i = 0; i < n; i++) {
      final bh = 26 + rng.nextDouble() * 52;
      final x = (i * block + shift) % (n * block) - block;
      canvas.drawRect(Rect.fromLTWH(x, h - bh, block + 0.5, bh), Paint()..color = const Color(0xFF6B5B8C).withValues(alpha: 0.75));
      for (var k = 0; k < 3; k++) {
        canvas.drawRect(Rect.fromLTWH(x + 6 + (k % 2) * 11, h - bh + 8 + k * 11, 5, 5), Paint()..color = const Color(0xFFFFE9A8).withValues(alpha: 0.85));
      }
    }
    _plane(canvas, Offset(w / 2, 72 + 5 * math.sin(v * math.pi * 6)), math.min(w / 390, 1.25));
    cloud(0.85, 118, 0.7, 4, 0.8);
  }

  void _plane(Canvas canvas, Offset c, double k) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(0.05 + 0.02 * math.sin(t.value * math.pi * 4));
    canvas.scale(k);
    // Drawn with the nose to the left.
    final red = Paint()..color = const Color(0xFFE53935);
    // Tail fin.
    canvas.drawPath(
      Path()
        ..moveTo(88, -12)
        ..lineTo(124, -54)
        ..lineTo(140, -54)
        ..lineTo(130, -8)
        ..close(),
      red,
    );
    // Far wing.
    canvas.drawPath(
      Path()
        ..moveTo(-12, -14)
        ..lineTo(40, -50)
        ..lineTo(56, -50)
        ..lineTo(30, -12)
        ..close(),
      Paint()..color = const Color(0xFFB7C4DC),
    );
    final body = Path()
      ..moveTo(-136, 6)
      ..cubicTo(-128, -20, -92, -25, -60, -25)
      ..lineTo(92, -22)
      ..quadraticBezierTo(130, -20, 144, -8)
      ..quadraticBezierTo(110, 16, 62, 22)
      ..lineTo(-86, 24)
      ..quadraticBezierTo(-126, 24, -136, 6)
      ..close();
    canvas.drawShadow(body, Colors.black, 6, false);
    canvas.drawPath(body, Paint()..color = const Color(0xFFF7FAFF));
    canvas.save();
    canvas.clipPath(body);
    canvas.drawRect(const Rect.fromLTRB(-140, 8, 150, 13), red);
    canvas.restore();
    // Cockpit and windows.
    canvas.drawPath(
      Path()
        ..moveTo(-124, -6)
        ..quadraticBezierTo(-114, -17, -98, -18)
        ..lineTo(-96, -6)
        ..close(),
      Paint()..color = const Color(0xFF29406B),
    );
    for (var i = 0; i < 11; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(-80 + i * 15, -13, 8, 11), const Radius.circular(4)),
        Paint()..color = const Color(0xFF4F7BC0),
      );
    }
    // Near wing and engine.
    canvas.drawPath(
      Path()
        ..moveTo(-20, 8)
        ..lineTo(60, 52)
        ..lineTo(80, 52)
        ..lineTo(38, 8)
        ..close(),
      Paint()..color = const Color(0xFFD3DDEF),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-10, 24, 38, 16), const Radius.circular(8)), red);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.blue != blue || old.t != t;
}

const _ink = Color(0xFF1F2A44);

/// The top game as a boarding pass with a tear-off part.
class _BoardingPass extends StatelessWidget {
  const _BoardingPass({required this.g, required this.onTap});
  final GameInfo g;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final deep = Color.lerp(g.color, Colors.black, 0.4)!;
    return Pressable(
      key: const ValueKey('travel_hero'),
      onTap: onTap,
      child: PhysicalShape(
        clipper: const _TicketClipper(),
        color: const Color(0xFFFFFDF6),
        elevation: 10,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 10, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          const Text('✈️', style: TextStyle(fontSize: 14)),
                          const SizedBox(width: 6),
                          const Flexible(
                            child: Text('MASTER G  ·  27A',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Color(0xFF5B6784), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
                          ),
                          if (_isNew(g)) ...[const SizedBox(width: 8), _NewBadge(tr('home.new_badge'))],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(g.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _ink, fontSize: 21, height: 1.2, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.fromLTRB(10, 7, 16, 7),
                        decoration: BoxDecoration(color: deep, borderRadius: BorderRadius.circular(20)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(tr('home.play_now'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                width: _TicketClipper.stub,
                color: g.color.withValues(alpha: 0.25),
                alignment: Alignment.center,
                child: _art(g, 62),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded ticket with a bite at the top and bottom of the tear line.
class _TicketClipper extends CustomClipper<Path> {
  const _TicketClipper();
  static const stub = 106.0;

  @override
  Path getClip(Size s) {
    final x = s.width - stub;
    return Path.combine(
      PathOperation.difference,
      Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(18))),
      Path()
        ..addOval(Rect.fromCircle(center: Offset(x, 0), radius: 10))
        ..addOval(Rect.fromCircle(center: Offset(x, s.height), radius: 10)),
    );
  }

  @override
  bool shouldReclip(_TicketClipper old) => false;
}

class _SmallTicket extends StatelessWidget {
  const _SmallTicket({super.key, required this.emoji, required this.label, required this.value, required this.onTap});
  final String emoji, label, value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFDF6),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, 4))],
          ),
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
                        style: const TextStyle(color: Color(0xFF5B6784), fontSize: 11, fontWeight: FontWeight.w700)),
                    Text(value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

// ------------------------------------------------------------------ scenery

/// A band of moving scenery with vehicles on it.
class _Strip extends StatelessWidget {
  const _Strip({super.key, required this.t, required this.way, required this.height, required this.child, this.lane = true});
  final Animation<double> t;
  final _Way way;
  final double height;
  final Widget child;
  final bool lane;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _StripPainter(t, way, lane: lane)))),
            Positioned.fill(child: child),
          ],
        ),
      );
}

/// Start of a part: horizon of its landscape and a road sign with its name.
class _SignStrip extends StatelessWidget {
  const _SignStrip({required this.t, required this.way, required this.title});
  final Animation<double> t;
  final _Way way;
  final String title;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 78,
        child: Stack(
          children: [
            Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _HorizonPainter(t, way)))),
            Positioned(
              left: 20,
              right: 20,
              bottom: 8,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B6B3A),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 2.5),
                    boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 10, offset: Offset(0, 4))],
                  ),
                  child: Text('${way.emoji}  $title',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                ),
              ),
            ),
          ],
        ),
      );
}

(Color, Color) _land(_Way way) => switch (way) {
      _Way.rail => (const Color(0xFF4E9A5B), const Color(0xFF3B7F4A)),
      _Way.road => (const Color(0xFF3D434F), const Color(0xFF343A45)),
      _Way.bike => (const Color(0xFFC97B42), const Color(0xFFB2652F)),
      _Way.sea => (const Color(0xFF1E88B4), const Color(0xFF14709A)),
    };

class _HorizonPainter extends CustomPainter {
  _HorizonPainter(this.t, this.way) : super(repaint: t);
  final Animation<double> t;
  final _Way way;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    canvas.clipRect(Offset.zero & s);
    canvas.drawRect(
      Offset(0, -1) & Size(w, h + 1),
      Paint()
        ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5AA9E0), Color(0xFFCDE9F5)])
            .createShader(Offset.zero & s),
    );
    final land = Paint()..color = _land(way).$1;
    // Hills (or city blocks) pass slowly; one lap per loop.
    const step = 92.0;
    final n = (w / step).ceil() + 2;
    final off = t.value * step * 2;
    final far = Paint()
      ..color = switch (way) {
        _Way.rail => const Color(0xFF7DBB84),
        _Way.road => const Color(0xFF7C88A3),
        _Way.bike => const Color(0xFFE3A56B),
        _Way.sea => const Color(0xFF8FC6DC),
      };
    for (var i = -2; i < n; i++) {
      final x = i * step + off;
      final odd = i.isOdd;
      if (way == _Way.road) {
        canvas.drawRect(Rect.fromLTWH(x, h - (odd ? 66 : 48), 40, 70), far);
        canvas.drawRect(Rect.fromLTWH(x + 46, h - (odd ? 42 : 60), 34, 70), far);
      } else {
        canvas.drawOval(Rect.fromCenter(center: Offset(x, h + 2), width: 150, height: odd ? 108 : 78), far);
      }
    }
    canvas.drawRect(Rect.fromLTWH(0, h - 22, w, 23), land);
  }

  @override
  bool shouldRepaint(_HorizonPainter old) => old.way != way || old.t != t;
}

class _StripPainter extends CustomPainter {
  _StripPainter(this.t, this.way, {required this.lane}) : super(repaint: t);
  final Animation<double> t;
  final _Way way;
  final bool lane;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, v = t.value;
    final (top, low) = _land(way);
    canvas.clipRect(Rect.fromLTWH(0, -1, w, h + 1));
    canvas.drawRect(
      Rect.fromLTWH(0, -1, w, h + 1),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, lane ? low : top]).createShader(Offset.zero & s),
    );

    /// Calls [draw] for things every [gap] px, moving [laps] gaps per loop.
    void pass(double gap, int laps, void Function(double x, int i) draw) {
      final off = v * laps * gap;
      final first = -(off / gap).floor() - 2;
      for (var i = first; i * gap + off < w + gap; i++) {
        draw(i * gap + off, i);
      }
    }

    final p = Paint();
    switch (way) {
      case _Way.rail:
        // Poles and bushes behind the train, then the track.
        pass(170, 6, (x, i) {
          canvas.drawRect(Rect.fromLTWH(x, 2, 4, h - 24), p..color = const Color(0xFF5D4A3A));
          canvas.drawRect(Rect.fromLTWH(x - 12, 8, 28, 4), p);
          canvas.drawCircle(Offset(x + 84, h - 26), 15, p..color = const Color(0xFF2F6B3D));
          canvas.drawCircle(Offset(x + 102, h - 22), 11, p);
        });
        if (!lane) return;
        canvas.drawRect(Rect.fromLTWH(0, h - 18, w, 18), p..color = const Color(0xFF8C8175));
        pass(22, 46, (x, _) => canvas.drawRect(Rect.fromLTWH(x, h - 13, 12, 11), p..color = const Color(0xFF5A3D28)));
        canvas.drawRect(Rect.fromLTWH(0, h - 14, w, 3), p..color = const Color(0xFFD7DCE4));
        canvas.drawRect(Rect.fromLTWH(0, h - 6, w, 3), p);
      case _Way.road:
        pass(56, 22, (x, _) {
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, h - 5, 30, 4), const Radius.circular(2)), p..color = Colors.white.withValues(alpha: 0.8));
        });
      case _Way.bike:
        pass(130, 7, (x, i) {
          if (i.isEven) {
            // Cactus.
            p.color = const Color(0xFF3E7C46);
            RRect r(double l, double t, double ww, double hh) => RRect.fromRectAndRadius(Rect.fromLTWH(l, t, ww, hh), const Radius.circular(5));
            canvas.drawRRect(r(x, 14, 9, 44), p);
            canvas.drawRRect(r(x - 11, 24, 7, 17), p);
            canvas.drawRRect(r(x - 11, 35, 16, 7), p);
            canvas.drawRRect(r(x + 13, 19, 7, 15), p);
            canvas.drawRRect(r(x + 4, 28, 16, 7), p);
          } else {
            canvas.drawOval(Rect.fromLTWH(x - 14, 40, 40, 18), p..color = const Color(0xFF9A5526));
          }
        });
        if (!lane) return;
        canvas.drawRect(Rect.fromLTWH(0, h - 46, w, 16), p..color = const Color(0xFF6F4A2F));
        pass(38, 34, (x, i) => canvas.drawRect(Rect.fromLTWH(x, h - 40 + (i.isEven ? 0 : 5), 13, 2.5), p..color = const Color(0xFFB58863)));
      case _Way.sea:
        for (final (y, laps, a) in [(26.0, 5, 0.18), (74.0, 8, 0.22), lane ? (h - 34, 13, 0.34) : (112.0, 13, 0.2)]) {
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = Colors.white.withValues(alpha: a);
          final path = Path();
          pass(44, laps, (x, _) {
            path
              ..moveTo(x, y)
              ..quadraticBezierTo(x + 8, y - 7, x + 16, y)
              ..quadraticBezierTo(x + 24, y + 7, x + 32, y);
          });
          canvas.drawPath(path, p);
        }
    }
  }

  @override
  bool shouldRepaint(_StripPainter old) => old.way != way || old.lane != lane || old.t != t;
}

// ----------------------------------------------------------------- vehicles

void _wheel(Canvas canvas, Offset c, double r, double turn, {Color rim = const Color(0xFFCBD3E1)}) {
  canvas.drawCircle(c, r, Paint()..color = const Color(0xFF20242E));
  canvas.drawCircle(c, r * 0.62, Paint()..color = rim);
  final p = Paint()
    ..color = const Color(0xFF4A5163)
    ..strokeWidth = r * 0.16;
  for (var i = 0; i < 3; i++) {
    final d = Offset.fromDirection(-turn * math.pi * 2 + i * math.pi / 3, r * 0.6);
    canvas.drawLine(c - d, c + d, p);
  }
  canvas.drawCircle(c, r * 0.2, Paint()..color = const Color(0xFF20242E));
}

/// Steam engine at the head of the train, heading left.
class _EnginePainter extends CustomPainter {
  _EnginePainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size s) {
    final v = t.value;
    canvas.save();
    // Drawn 124 wide; stands on the rail 12 px above the strip's end.
    final k = math.min(s.width / 124, 1.0);
    canvas.translate(s.width - 124 * k, s.height - 12);
    canvas.scale(k);
    // Steam.
    for (var i = 0; i < 4; i++) {
      final a = (v * 10 + i / 4) % 1;
      canvas.drawCircle(Offset(30 + 46 * a, -82 - 26 * a), 5 + 10 * a, Paint()..color = Colors.white.withValues(alpha: 0.75 * (1 - a)));
    }
    canvas.translate(0, math.sin(v * math.pi * 2 * 24));
    final red = Paint()..color = const Color(0xFFC62828);
    final dark = Paint()..color = const Color(0xFF2B2F3A);
    canvas.drawRect(const Rect.fromLTWH(22, -80, 15, 22), dark); // chimney
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(18, -84, 23, 7), const Radius.circular(3)), red);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(10, -60, 72, 36), const Radius.circular(14)), Paint()..color = const Color(0xFF1565C0));
    canvas.drawRect(const Rect.fromLTWH(44, -60, 5, 36), Paint()..color = const Color(0xFFFFCA28));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(74, -84, 44, 62), const Radius.circular(6)), red); // cab
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(70, -90, 52, 8), const Radius.circular(4)), dark);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(84, -76, 24, 20), const Radius.circular(4)), Paint()..color = const Color(0xFFBFE6FF));
    canvas.drawCircle(const Offset(12, -42), 6, Paint()..color = const Color(0xFFFFF3C4)); // lamp
    canvas.drawRect(const Rect.fromLTWH(8, -26, 116, 9), dark);
    canvas.drawPath(
      Path()
        ..moveTo(10, -22)
        ..lineTo(-4, -3)
        ..lineTo(16, -3)
        ..close(),
      red,
    );
    final turn = v * 30;
    for (final x in const [30.0, 58.0]) {
      _wheel(canvas, Offset(x, -10), 10, turn, rim: const Color(0xFFFFCA28));
    }
    _wheel(canvas, const Offset(96, -14), 14, turn, rim: const Color(0xFFFFCA28));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EnginePainter old) => old.t != t;
}

/// Moving parts under / behind one game: wheels, cab, bike, hull.
class _RidePainter extends CustomPainter {
  _RidePainter(this.t, this.way, this.color) : super(repaint: t);
  final Animation<double> t;
  final _Way way;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, v = t.value;
    final deep = Color.lerp(color, Colors.black, 0.35)!;
    final dark = Paint()..color = const Color(0xFF2B2F3A);
    switch (way) {
      case _Way.rail:
        canvas.drawRect(Rect.fromLTWH(0, h - 30, w, 6), dark); // coupling
        for (final x in [w * 0.25, w * 0.75]) {
          _wheel(canvas, Offset(x, h - 21), 9, v * 34);
        }
      case _Way.road:
        // Cab in front (left), the box is a widget.
        final cab = Path()
          ..moveTo(6, h - 22)
          ..lineTo(6, h - 46)
          ..lineTo(16, h - 70)
          ..lineTo(42, h - 70)
          ..lineTo(42, h - 22)
          ..close();
        canvas.drawPath(cab, Paint()..color = deep);
        canvas.drawPath(
          Path()
            ..moveTo(12, h - 47)
            ..lineTo(19, h - 64)
            ..lineTo(34, h - 64)
            ..lineTo(34, h - 47)
            ..close(),
          Paint()..color = const Color(0xFFBFE6FF),
        );
        canvas.drawCircle(Offset(8, h - 32), 4, Paint()..color = const Color(0xFFFFF3C4));
        canvas.drawRect(Rect.fromLTWH(6, h - 27, w - 14, 7), dark);
        for (final x in [24.0, w - 56, w - 30]) {
          _wheel(canvas, Offset(x, h - 19), 11, v * 36);
        }
      case _Way.bike:
        final y = h - 50, l = w / 2 - 30, r = w / 2 + 30;
        final pipe = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5
          ..color = const Color(0xFF2B2F3A);
        canvas.drawLine(Offset(l, y), Offset(l + 12, y - 34), pipe); // fork
        canvas.drawLine(Offset(l + 12, y - 34), Offset(l + 22, y - 38), pipe); // handlebar
        canvas.drawLine(Offset(l + 10, y - 22), Offset(r, y), pipe);
        canvas.drawPath(
          Path()
            ..moveTo(l + 8, y - 26)
            ..quadraticBezierTo(w / 2, y - 34, r + 12, y - 24)
            ..lineTo(r - 8, y - 8)
            ..lineTo(l + 22, y - 6)
            ..close(),
          Paint()..color = deep,
        );
        canvas.drawCircle(Offset(l + 5, y - 28), 5, Paint()..color = const Color(0xFFFFF3C4));
        for (var i = 0; i < 3; i++) {
          final a = (v * 12 + i / 3) % 1; // exhaust
          canvas.drawCircle(Offset(r + 16 + 18 * a, y + 2 - 5 * a), 2 + 4 * a, Paint()..color = Colors.white.withValues(alpha: 0.5 * (1 - a)));
        }
        _wheel(canvas, Offset(l, y), 14, v * 30);
        _wheel(canvas, Offset(r, y), 14, v * 30);
      case _Way.sea:
        canvas.drawRect(Rect.fromLTWH(w / 2 + 22, 8, 4, h - 48), Paint()..color = const Color(0xFF6D4C35)); // mast
        canvas.drawPath(
          Path()
            ..moveTo(w / 2 + 28, 12)
            ..quadraticBezierTo(w / 2 + 52, h * 0.34, w / 2 + 46, h - 56)
            ..lineTo(w / 2 + 28, h - 56)
            ..close(),
          Paint()..color = Colors.white.withValues(alpha: 0.9),
        );
        canvas.drawPath(
          Path()
            ..moveTo(4, h - 52)
            ..lineTo(w - 4, h - 52)
            ..quadraticBezierTo(w - 12, h - 16, w - 26, h - 14)
            ..lineTo(24, h - 14)
            ..quadraticBezierTo(10, h - 18, 4, h - 52)
            ..close(),
          Paint()..color = deep,
        );
        canvas.drawRect(Rect.fromLTWH(5, h - 52, w - 10, 4), Paint()..color = const Color(0xFFFFE7B3));
    }
  }

  @override
  bool shouldRepaint(_RidePainter old) => old.way != way || old.color != color || old.t != t;
}

/// One game and the vehicle it travels in.
class _Ride extends StatelessWidget {
  const _Ride({super.key, required this.t, required this.way, required this.g, required this.seat, required this.onTap});
  final Animation<double> t;
  final _Way way;
  final GameInfo g;
  final int seat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = Text(
      g.title,
      maxLines: 2,
      textAlign: TextAlign.center,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.15, fontWeight: FontWeight.w800),
    );
    final paint = BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(g.color, Colors.black, 0.12)!, Color.lerp(g.color, Colors.black, 0.45)!],
      ),
      border: Border.all(color: Colors.white.withValues(alpha: 0.75), width: 2),
    );
    final glass = BoxDecoration(color: const Color(0xFFEAF6FF), borderRadius: BorderRadius.circular(9));
    final Widget body = switch (way) {
      _Way.rail => Padding(
          padding: const EdgeInsets.fromLTRB(3, 14, 3, 28),
          child: Container(
            width: double.infinity,
            decoration: paint,
            padding: const EdgeInsets.fromLTRB(6, 7, 6, 4),
            child: Column(
              children: [
                Container(width: double.infinity, height: 42, alignment: Alignment.center, decoration: glass, child: _art(g, 28)),
                Expanded(child: Center(child: name)),
              ],
            ),
          ),
        ),
      _Way.road => Padding(
          padding: const EdgeInsets.fromLTRB(44, 14, 8, 26),
          child: Container(
            width: double.infinity,
            decoration: paint,
            padding: const EdgeInsets.fromLTRB(6, 5, 6, 4),
            child: Column(
              children: [
                _art(g, 34),
                Expanded(child: Center(child: name)),
              ],
            ),
          ),
        ),
      _Way.bike => Column(
          children: [
            const SizedBox(height: 6),
            Container(
              width: 58,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [Color.lerp(g.color, Colors.white, 0.25)!, Color.lerp(g.color, Colors.black, 0.3)!]),
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 3))],
              ),
              child: _art(g, 28),
            ),
          ],
        ),
      _Way.sea => Stack(
          children: [
            Positioned(
              left: 0,
              right: 14,
              top: 14,
              child: Center(
                child: Container(
                  width: 66,
                  height: 72,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFFDF6),
                    borderRadius: BorderRadius.only(topLeft: Radius.circular(34), bottomLeft: Radius.circular(12), topRight: Radius.circular(6), bottomRight: Radius.circular(6)),
                    boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 2))],
                  ),
                  child: _art(g, 34),
                ),
              ),
            ),
            Positioned(left: 14, right: 14, bottom: 15, height: 32, child: Center(child: name)),
          ],
        ),
    };
    // Each vehicle shakes / rocks a little on its own.
    final moving = AnimatedBuilder(
      animation: t,
      builder: (context, child) {
        final a = math.sin((t.value * (way == _Way.sea ? 5 : 22) + seat * 0.37) * math.pi * 2);
        return way == _Way.sea
            ? Transform.translate(offset: Offset(0, 3 * a), child: Transform.rotate(angle: 0.02 * a, child: child))
            : Transform.translate(offset: Offset(0, 0.8 * a), child: child);
      },
      child: Opacity(opacity: g.comingSoon ? 0.6 : 1, child: body),
    );
    return Semantics(
      button: true,
      child: Pressable(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: way == _Way.road ? 3 : 0),
          child: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _RidePainter(t, way, g.color))),
              Positioned.fill(child: moving),
              if (way == _Way.bike)
                Positioned(
                  left: 4,
                  right: 4,
                  bottom: 2,
                  height: 33,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: const Color(0xFF2A1A10).withValues(alpha: 0.72), borderRadius: BorderRadius.circular(10)),
                      child: name,
                    ),
                  ),
                ),
              if (g.comingSoon)
                const Positioned(right: 6, top: 4, child: Text('🔒', style: TextStyle(fontSize: 17)))
              else if (_isNew(g))
                Positioned(right: 4, top: 6, child: _NewBadge(tr('home.new_badge'))),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ helpers

/// Picture of a game: its emoji, or its icon.
Widget _art(GameInfo g, double size) => g.emoji != null
    ? Text(g.emoji!, textScaler: TextScaler.noScaling, style: TextStyle(fontSize: size, height: 1.15, color: _ink))
    : Icon(g.icon, color: _ink, size: size);

bool _isNew(GameInfo g) => !g.comingSoon && kStageNewGames.contains(g.id);

class _NewBadge extends StatelessWidget {
  const _NewBadge(this.text);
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

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/audio.dart';
import '../../core/i18n/i18n.dart';
import '../../core/rewards.dart';
import '../../core/ui/ui.dart';
import '../common/level_progress.dart';
import 'logic/water_pipes_logic.dart';

const _tint = Color(0xFF0EA5E9);
const _water = Color(0xFF38BDF8);
const _progress = LevelProgress('water_pipes', kWpLevels);

/// Water Connect: tap tiles to turn the pipes until water from the tank
/// reaches every tile.
class WaterPipesScreen extends StatefulWidget {
  const WaterPipesScreen({super.key});

  @override
  State<WaterPipesScreen> createState() => _WaterPipesScreenState();
}

class _WaterPipesScreenState extends State<WaterPipesScreen> {
  WpTier? _tier;
  WpLevel? _lv;

  /// Quarter turns applied to each tile (only grows, for smooth animation).
  List<int> _turns = const [];
  int _taps = 0;
  bool _won = false;

  List<int> get _tiles => [for (var i = 0; i < _turns.length; i++) rotateMask(_lv!.start[i], _turns[i])];

  void _open(WpTier t, int n) => setState(() {
        _tier = t;
        _lv = wpGenerate(t, n);
        _turns = List.filled(t.size * t.size, 0);
        _taps = 0;
        _won = false;
      });

  void _back() => setState(() {
        if (_lv != null) {
          _lv = null;
        } else {
          _tier = null;
        }
      });

  void _tap(int i) {
    final lv = _lv!;
    if (_won) return;
    _turns[i]++;
    _taps++;
    AppAudio.play(Sound.slide);
    AppAudio.haptic();
    setState(() {});
    if (wpSolved(lv.size, _tiles, lv.source)) {
      _won = true;
      final t = _tier!, n = lv.level;
      final stars = wpStars(_taps, lv.minTaps);
      _progress.win(t.name, n, stars);
      Rewards.onLevelComplete('water_pipes', '${t.name}-$n', stars: stars, tier: t.name);
      Future<void>.delayed(const Duration(milliseconds: 700), () {
        if (!mounted || _lv != lv) return;
        showPremiumDialog(
          context,
          title: tr('water_pipes.solved'),
          emoji: '💧',
          stars: stars,
          message: tr('water_pipes.taps', {'n': _taps, 'best': lv.minTaps}),
          color: Pal.gold,
          actions: [
            if (n < kWpLevels) DialogAction(tr('common.next_level'), () => _open(t, n + 1), primary: true),
            DialogAction(tr('common.menu'), () => setState(() => _lv = null)),
          ],
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _tier, lv = _lv;
    return GameScaffold(
      title: lv != null
          ? levelTitle('water_pipes', t!.name, lv.level)
          : (t != null ? '${tr('water_pipes.title')} · ${tr('common.tier.${t.name}')}' : tr('water_pipes.title')),
      tint: _tint,
      onBack: t != null ? _back : null,
      actions: lv != null ? [BarAction(icon: Icons.refresh_rounded, tooltip: tr('common.restart'), onTap: () => _open(t!, lv.level))] : null,
      body: lv != null ? _board(lv) : (t != null ? _levels(t) : _menu()),
    );
  }

  Widget _menu() => ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 14, left: 4),
            child: Text(tr('water_pipes.intro'), style: const TextStyle(color: Pal.textDim, fontSize: 14, height: 1.4)),
          ),
          for (final (i, t) in WpTier.values.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassCard(
                key: ValueKey('wp_tier_${t.name}'),
                onTap: () => setState(() => _tier = t),
                blur: 0,
                glow: _tint.withValues(alpha: 0.25),
                child: Row(children: [
                  Container(
                    width: 50,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: Pal.accent(_tint)),
                    child: Text('${t.size}×${t.size}', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('common.tier.${t.name}'), style: const TextStyle(color: Pal.text, fontSize: 18, fontWeight: FontWeight.w800)),
                      Text(tr('water_pipes.progress', {'done': _progress.cleared(t.name), 'total': kWpLevels}),
                          style: const TextStyle(color: Pal.textDim, fontSize: 12)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Pal.text, size: 28),
                ]),
              ).animate().fadeIn(delay: (60 * i).ms, duration: 300.ms).slideX(begin: 0.08, end: 0),
            ),
        ],
      );

  Widget _levels(WpTier t) => LevelGrid(
        count: kWpLevels,
        unlocked: _progress.unlocked(t.name),
        starsOf: (n) => _progress.stars(t.name, n),
        onTap: (n) => _open(t, n),
        color: _tint,
        keyPrefix: 'wp_level',
      );

  Widget _board(WpLevel lv) {
    final s = lv.size;
    final tiles = _tiles;
    final wet = wpWatered(s, tiles, lv.source);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Text(
          tr('water_pipes.status', {'n': _taps, 'wet': wet.length, 'total': s * s}),
          key: const ValueKey('wp_status'),
          style: const TextStyle(color: Pal.text, fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final cell = ((box.maxWidth - 32) / s).clamp(0.0, (box.maxHeight - 24) / s).toDouble();
          return Center(
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: const Color(0xFF0B1A2E),
                border: Border.all(color: _won ? Pal.gold : Pal.glassBorder, width: _won ? 2 : 1),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (var r = 0; r < s; r++)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var c = 0; c < s; c++) _tile(lv, r * s + c, cell, wet.contains(r * s + c)),
                  ]),
              ]),
            ),
          );
        }),
      ),
      const SizedBox(height: 16),
    ]);
  }

  Widget _tile(WpLevel lv, int i, double cell, bool wet) {
    final m = lv.start[i];
    final end = m.bitCount == 1;
    return GestureDetector(
      key: ValueKey('wp_tile_$i'),
      onTap: () => _tap(i),
      child: Container(
        width: cell,
        height: cell,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(6)),
        child: Stack(alignment: Alignment.center, children: [
          AnimatedRotation(
            turns: _turns[i] / 4,
            duration: const Duration(milliseconds: 160),
            child: CustomPaint(size: Size.square(cell), painter: _PipePainter(m, wet)),
          ),
          if (i == lv.source)
            Container(
              width: cell * 0.46,
              height: cell * 0.46,
              decoration: BoxDecoration(shape: BoxShape.circle, color: _water, border: Border.all(color: Colors.white, width: 2)),
              child: Icon(Icons.water_drop_rounded, color: Colors.white, size: cell * 0.3),
            )
          else if (end)
            Text(wet ? '🏡' : '🏠', style: TextStyle(fontSize: cell * 0.34)),
        ]),
      ),
    );
  }
}

extension on int {
  int get bitCount => (this & 1) + (this >> 1 & 1) + (this >> 2 & 1) + (this >> 3 & 1);
}

class _PipePainter extends CustomPainter {
  _PipePainter(this.mask, this.wet);
  final int mask;
  final bool wet;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final w = s.width * 0.26;
    final pipe = Paint()
      ..color = wet ? _water : const Color(0xFF64748B)
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    final inner = Paint()
      ..color = wet ? Colors.white.withValues(alpha: 0.55) : const Color(0xFF94A3B8).withValues(alpha: 0.5)
      ..strokeWidth = w * 0.28
      ..strokeCap = StrokeCap.round;
    for (final (bit, end) in [(kN, Offset(c.dx, 0)), (kE, Offset(s.width, c.dy)), (kS, Offset(c.dx, s.height)), (kW, Offset(0, c.dy))]) {
      if (mask & bit != 0) {
        canvas.drawLine(c, end, pipe);
        canvas.drawLine(c, end, inner);
      }
    }
    canvas.drawCircle(c, w * 0.55, Paint()..color = pipe.color);
  }

  @override
  bool shouldRepaint(_PipePainter o) => o.mask != mask || o.wet != wet;
}

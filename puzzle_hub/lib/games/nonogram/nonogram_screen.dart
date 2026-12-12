import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/audio.dart';
import '../../core/i18n/i18n.dart';
import '../../core/rewards.dart';
import '../../core/ui/ui.dart';
import '../common/level_progress.dart';
import 'logic/nonogram_logic.dart';

const _tint = Color(0xFF8B5CF6);
const _progress = LevelProgress('nonogram', kNgLevels);
const _maxHints = 3;

/// Nonogram: fill the cells so every row and column matches its clues.
class NonogramScreen extends StatefulWidget {
  const NonogramScreen({super.key});

  @override
  State<NonogramScreen> createState() => _NonogramScreenState();
}

class _NonogramScreenState extends State<NonogramScreen> {
  NgTier? _tier;
  NgPuzzle? _p;

  /// 0 empty, 1 filled, 2 crossed out.
  List<int> _cells = const [];
  bool _crossMode = false;
  int _hints = 0, _mistakes = 0;
  bool _won = false;

  /// Value painted by the current drag (so one swipe fills or clears a line).
  int? _dragValue;

  void _open(NgTier t, int n) => setState(() {
        _tier = t;
        _p = ngGenerate(t, n);
        _cells = List.filled(t.size * t.size, 0);
        _crossMode = false;
        _hints = 0;
        _mistakes = 0;
        _won = false;
      });

  void _back() => setState(() {
        if (_p != null) {
          _p = null;
        } else {
          _tier = null;
        }
      });

  void _paint(int i, {bool start = false}) {
    final p = _p!;
    if (_won) return;
    if (start) {
      final want = _crossMode ? 2 : 1;
      _dragValue = _cells[i] == want ? 0 : want;
    }
    final v = _dragValue ?? 0;
    if (_cells[i] == v) return;
    if (v == 1 && !p.solution[i]) {
      // Wrong fill: show it as crossed out and count a mistake.
      _cells[i] = 2;
      _mistakes++;
      AppAudio.play(Sound.buzzer);
      AppAudio.haptic(true);
    } else {
      _cells[i] = v;
      AppAudio.play(v == 1 ? Sound.tap : Sound.pop);
    }
    setState(() {});
    _checkWin();
  }

  void _hint() {
    final p = _p!;
    if (_won || _hints >= _maxHints) return;
    final todo = [for (var i = 0; i < _cells.length; i++) if (p.solution[i] && _cells[i] != 1) i];
    if (todo.isEmpty) return;
    _cells[todo[math.Random().nextInt(todo.length)]] = 1;
    _hints++;
    AppAudio.play(Sound.success);
    setState(() {});
    _checkWin();
  }

  void _checkWin() {
    final p = _p!;
    for (var i = 0; i < _cells.length; i++) {
      if (p.solution[i] && _cells[i] != 1) return;
    }
    _won = true;
    final t = _tier!, n = p.level;
    final stars = ngStars(hints: _hints, mistakes: _mistakes);
    _progress.win(t.name, n, stars);
    Rewards.onLevelComplete('nonogram', '${t.name}-$n', stars: stars, tier: t.name);
    setState(() {});
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (!mounted || _p != p) return;
      showPremiumDialog(
        context,
        title: tr('nonogram.solved'),
        emoji: '🖼️',
        stars: stars,
        message: tr('nonogram.result', {'m': _mistakes, 'h': _hints}),
        color: Pal.gold,
        actions: [
          if (n < kNgLevels) DialogAction(tr('common.next_level'), () => _open(t, n + 1), primary: true),
          DialogAction(tr('common.menu'), () => setState(() => _p = null)),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = _tier, p = _p;
    return GameScaffold(
      title: p != null ? levelTitle('nonogram', t!.name, p.level) : (t != null ? '${tr('nonogram.title')} · ${tr('common.tier.${t.name}')}' : tr('nonogram.title')),
      tint: _tint,
      onBack: t != null ? _back : null,
      actions: p != null ? [BarAction(icon: Icons.refresh_rounded, tooltip: tr('common.restart'), onTap: () => _open(t!, p.level))] : null,
      body: p != null ? _board(p) : (t != null ? _levels(t) : _menu()),
    );
  }

  Widget _menu() => ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 14, left: 4),
            child: Text(tr('nonogram.intro'), style: const TextStyle(color: Pal.textDim, fontSize: 14, height: 1.4)),
          ),
          for (final (i, t) in NgTier.values.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassCard(
                key: ValueKey('ng_tier_${t.name}'),
                onTap: () => setState(() => _tier = t),
                blur: 0,
                glow: _tint.withValues(alpha: 0.25),
                child: Row(children: [
                  Container(
                    width: 50,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: Pal.accent(_tint)),
                    child: Text('${t.size}', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('common.tier.${t.name}'), style: const TextStyle(color: Pal.text, fontSize: 18, fontWeight: FontWeight.w800)),
                      Text(tr('nonogram.grid', {'n': t.size}), style: const TextStyle(color: _tint, fontSize: 12.5, fontWeight: FontWeight.w700)),
                      Text(tr('nonogram.progress', {'done': _progress.cleared(t.name), 'total': kNgLevels}),
                          style: const TextStyle(color: Pal.textDim, fontSize: 12)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Pal.text, size: 28),
                ]),
              ).animate().fadeIn(delay: (60 * i).ms, duration: 300.ms).slideX(begin: 0.08, end: 0),
            ),
        ],
      );

  Widget _levels(NgTier t) => LevelGrid(
        count: kNgLevels,
        unlocked: _progress.unlocked(t.name),
        starsOf: (n) => _progress.stars(t.name, n),
        onTap: (n) => _open(t, n),
        color: _tint,
        keyPrefix: 'ng_level',
      );

  Widget _board(NgPuzzle p) {
    final s = p.size;
    final rowClue = p.rows.map((r) => r.length).reduce(math.max);
    final colClue = p.cols.map((c) => c.length).reduce(math.max);
    return Column(children: [
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final cell = math.min((box.maxWidth - 24) / (s + rowClue * 0.62), (box.maxHeight - 16) / (s + colClue * 0.62)).clamp(14.0, 44.0).toDouble();
          final clueW = rowClue * cell * 0.62, clueH = colClue * cell * 0.62;
          final font = cell * 0.42;
          bool rowDone(int r) => [for (var c = 0; c < s; c++) p.filled(r, c) == (_cells[r * s + c] == 1)].every((x) => x);
          bool colDone(int c) => [for (var r = 0; r < s; r++) p.filled(r, c) == (_cells[r * s + c] == 1)].every((x) => x);
          int? cellAt(Offset o) {
            final c = (o.dx / cell).floor(), r = (o.dy / cell).floor();
            return c < 0 || r < 0 || c >= s || r >= s ? null : r * s + c;
          }

          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Column clues.
              Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                SizedBox(width: clueW),
                for (var c = 0; c < s; c++)
                  SizedBox(
                    width: cell,
                    height: clueH,
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      for (final v in p.cols[c])
                        Text('$v', style: TextStyle(color: colDone(c) ? Pal.textDim : Pal.text, fontSize: font, fontWeight: FontWeight.w800, height: 1.15)),
                    ]),
                  ),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                // Row clues.
                Column(children: [
                  for (var r = 0; r < s; r++)
                    SizedBox(
                      width: clueW,
                      height: cell,
                      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Text(p.rows[r].join(' '), style: TextStyle(color: rowDone(r) ? Pal.textDim : Pal.text, fontSize: font, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 4),
                      ]),
                    ),
                ]),
                GestureDetector(
                  key: const ValueKey('ng_board'),
                  onTapDown: (d) {
                    final i = cellAt(d.localPosition);
                    if (i != null) _paint(i, start: true);
                  },
                  onPanStart: (d) {
                    final i = cellAt(d.localPosition);
                    if (i != null) _paint(i, start: true);
                  },
                  onPanUpdate: (d) {
                    final i = cellAt(d.localPosition);
                    if (i != null) _paint(i);
                  },
                  onPanEnd: (_) => _dragValue = null,
                  child: SizedBox(
                    width: cell * s,
                    height: cell * s,
                    child: CustomPaint(painter: _GridPainter(s, _cells, cell, _won)),
                  ),
                ),
              ]),
            ]),
          );
        }),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        child: Row(children: [
          Expanded(
            child: PremiumButton(
              key: const ValueKey('ng_mode'),
              label: _crossMode ? tr('nonogram.mode_cross') : tr('nonogram.mode_fill'),
              icon: _crossMode ? Icons.close_rounded : Icons.edit_rounded,
              color: _crossMode ? const Color(0xFF64748B) : _tint,
              compact: true,
              onTap: () => setState(() => _crossMode = !_crossMode),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PremiumButton(
              key: const ValueKey('ng_hint'),
              label: '${tr('common.hint')} (${_maxHints - _hints})',
              icon: Icons.lightbulb_rounded,
              color: Pal.goldDeep,
              compact: true,
              onTap: _hints < _maxHints && !_won ? _hint : null,
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.s, this.cells, this.cell, this.won);
  final int s;
  final List<int> cells;
  final double cell;
  final bool won;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = Colors.white.withValues(alpha: 0.08);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6)), bg);
    final fill = Paint()..color = won ? Pal.gold : _tint;
    final cross = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1.6;
    for (var i = 0; i < cells.length; i++) {
      final r = i ~/ s, c = i % s;
      final rect = Rect.fromLTWH(c * cell, r * cell, cell, cell).deflate(1.2);
      if (cells[i] == 1) {
        canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.15)), fill);
      } else if (cells[i] == 2) {
        final d = rect.deflate(cell * 0.25);
        canvas.drawLine(d.topLeft, d.bottomRight, cross);
        canvas.drawLine(d.topRight, d.bottomLeft, cross);
      }
    }
    final line = Paint()..strokeWidth = 1;
    for (var k = 0; k <= s; k++) {
      // Thicker line every 5 cells, like on paper.
      line
        ..color = Colors.white.withValues(alpha: k % 5 == 0 ? 0.45 : 0.15)
        ..strokeWidth = k % 5 == 0 ? 1.6 : 1;
      canvas.drawLine(Offset(k * cell, 0), Offset(k * cell, size.height), line);
      canvas.drawLine(Offset(0, k * cell), Offset(size.width, k * cell), line);
    }
  }

  @override
  bool shouldRepaint(_GridPainter o) => true;
}

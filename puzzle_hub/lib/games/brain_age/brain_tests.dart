import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/audio.dart';
import '../../core/i18n/i18n.dart';
import '../../core/ui/ui.dart';
import 'logic/brain_age_logic.dart';

/// Every test calls [onDone] once with its raw score (see [BrainNorms]).
typedef ScoreCallback = void Function(double score);

/// Clock for timed tests (overridable in widget tests).
@visibleForTesting
Duration Function(BrainTest t) brainTestDuration = (t) => switch (t) {
      BrainTest.math => const Duration(seconds: 45),
      BrainTest.stroop => const Duration(seconds: 30),
      BrainTest.pattern => const Duration(seconds: 60),
      BrainTest.odd => const Duration(seconds: 30),
      BrainTest.compare => const Duration(seconds: 30),
      BrainTest.arrows => const Duration(seconds: 30),
      BrainTest.nback => const Duration(seconds: 45),
      BrainTest.mirror => const Duration(seconds: 30),
      _ => Duration.zero,
    };

Widget _bigText(String s, {Color color = Pal.text, double size = 30}) =>
    Text(s, textAlign: TextAlign.center, style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w900));

/// Countdown bar shown on timed tests.
class _TimeBar extends StatelessWidget {
  const _TimeBar(this.left, this.total);
  final Duration left, total;

  @override
  Widget build(BuildContext context) {
    final f = total.inMilliseconds == 0 ? 0.0 : left.inMilliseconds / total.inMilliseconds;
    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: f.clamp(0.0, 1.0),
          minHeight: 10,
          backgroundColor: Colors.white.withValues(alpha: 0.1),
          color: f < 0.2 ? const Color(0xFFFF4D5E) : Pal.gold,
        ),
      ),
      const SizedBox(height: 6),
      Text('${(left.inMilliseconds / 1000).ceil()} s', style: const TextStyle(color: Pal.textDim, fontWeight: FontWeight.w800)),
    ]);
  }
}

/// Base for the timed multiple-choice tests (math, stroop, pattern).
abstract class _TimedState<T extends StatefulWidget> extends State<T> {
  BrainTest get test;
  ScoreCallback get onDone;

  late final Duration total = brainTestDuration(test);
  late Duration left = total;
  Timer? _timer;
  final _watch = Stopwatch();
  int correct = 0, wrong = 0;
  bool finished = false;
  int? flash; // index of the last tapped choice
  bool flashOk = false;

  @override
  void initState() {
    super.initState();
    _watch.start();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final l = total - _watch.elapsed;
      if (l <= Duration.zero) {
        finish();
      } else if (mounted) {
        setState(() => left = l);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void finish() {
    if (finished) return;
    finished = true;
    _timer?.cancel();
    onDone(math.max(0, correct - wrong * 0.5).toDouble());
  }

  void answer(int index, bool ok) {
    if (finished) return;
    if (ok) {
      correct++;
      AppAudio.play(Sound.pop, volume: 0.5);
    } else {
      wrong++;
      AppAudio.play(Sound.fail, volume: 0.4);
      AppAudio.haptic();
    }
    setState(() {
      flash = index;
      flashOk = ok;
      next();
    });
  }

  void next();

  Widget choiceGrid(List<String> labels, int answerIndex, {List<Color>? colors}) => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2.2,
        children: [
          for (var i = 0; i < labels.length; i++)
            Pressable(
              key: ValueKey('choice_$i'),
              onTap: () => answer(i, i == answerIndex),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: colors?[i] ?? Colors.white.withValues(alpha: 0.10),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.5),
                ),
                child: Text(labels[i],
                    style: TextStyle(
                      color: colors == null ? Pal.text : Colors.white,
                      fontSize: colors == null ? 26 : 18,
                      fontWeight: FontWeight.w900,
                      shadows: colors == null ? null : const [Shadow(color: Colors.black54, blurRadius: 4)],
                    )),
              ),
            ),
        ],
      );

  Widget frame(Widget question, Widget choices) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(children: [
          _TimeBar(left, total),
          const SizedBox(height: 8),
          Text(tr('brain.score_live', {'n': correct}), style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.w800)),
          Expanded(child: Center(child: question)),
          choices,
        ]),
      );
}

// ---------------------------------------------------------------- reaction

/// Tap as soon as the panel turns green; median of 5 tries (ms).
class ReactionTest extends StatefulWidget {
  const ReactionTest({super.key, required this.onDone, this.tries = 5, this.random});
  final ScoreCallback onDone;
  final int tries;
  final math.Random? random;

  @override
  State<ReactionTest> createState() => _ReactionTestState();
}

class _ReactionTestState extends State<ReactionTest> {
  late final math.Random _r = widget.random ?? math.Random();
  final List<int> _times = [];
  final _watch = Stopwatch();
  Timer? _wait;
  bool _green = false, _early = false;
  int? _last;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _arm() {
    _green = false;
    _wait?.cancel();
    _wait = Timer(Duration(milliseconds: 1200 + _r.nextInt(2300)), () {
      if (!mounted) return;
      setState(() => _green = true);
      _watch
        ..reset()
        ..start();
    });
  }

  void _tap() {
    if (!_green) {
      AppAudio.play(Sound.fail, volume: 0.4);
      setState(() {
        _early = true;
        _last = null;
      });
      _arm();
      return;
    }
    final ms = _watch.elapsedMilliseconds;
    _times.add(ms);
    AppAudio.play(Sound.pop);
    setState(() {
      _early = false;
      _last = ms;
    });
    if (_times.length >= widget.tries) {
      _green = false;
      final s = [..._times]..sort();
      widget.onDone(s[s.length ~/ 2].toDouble());
    } else {
      _arm();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _green ? const Color(0xFF22C55E) : const Color(0xFFB91C1C);
    return GestureDetector(
      key: const ValueKey('reaction_pad'),
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _tap(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), color: c, boxShadow: [BoxShadow(color: c.withValues(alpha: 0.5), blurRadius: 30)]),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _bigText(_green ? tr('brain.reaction.tap') : tr('brain.reaction.wait'), color: Colors.white, size: 34),
            const SizedBox(height: 12),
            if (_early) _bigText(tr('brain.reaction.early'), color: Colors.white70, size: 16),
            if (_last != null) _bigText('$_last ms', color: Colors.white, size: 22),
            const SizedBox(height: 8),
            Text(tr('brain.reaction.count', {'n': _times.length, 'total': widget.tries}),
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- memory

/// Digits are shown one by one; type them back. Each correct round adds a
/// digit; two mistakes end the test. Score = longest correct length.
class MemoryTest extends StatefulWidget {
  const MemoryTest({super.key, required this.onDone, this.random, this.digitMs = 800});
  final ScoreCallback onDone;
  final math.Random? random;
  final int digitMs;

  @override
  State<MemoryTest> createState() => _MemoryTestState();
}

class _MemoryTestState extends State<MemoryTest> {
  late final math.Random _r = widget.random ?? math.Random();
  int _len = 3, _best = 0, _misses = 0;
  String _digits = '';
  String _typed = '';
  int _showing = -1; // index of the digit on screen, -1 = typing
  Timer? _t;
  String? _feedback;

  @override
  void initState() {
    super.initState();
    _round();
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _round() {
    _digits = List.generate(_len, (i) => '${(i == 0 ? 1 : 0) + _r.nextInt(i == 0 ? 9 : 10)}').join();
    _typed = '';
    _showing = 0;
    _t?.cancel();
    _t = Timer.periodic(Duration(milliseconds: widget.digitMs), (t) {
      if (!mounted) return;
      setState(() {
        _showing++;
        if (_showing >= _digits.length) {
          _showing = -1;
          t.cancel();
        }
      });
    });
    setState(() {});
  }

  void _key(String k) {
    if (_showing != -1) return;
    setState(() {
      _feedback = null;
      if (k == '⌫') {
        if (_typed.isNotEmpty) _typed = _typed.substring(0, _typed.length - 1);
        return;
      }
      _typed += k;
    });
    if (_typed.length < _digits.length) return;
    final ok = _typed == _digits;
    AppAudio.play(ok ? Sound.pop : Sound.fail, volume: ok ? 1 : 0.5);
    setState(() {
      if (ok) {
        _best = _len;
        _len++;
        _feedback = tr('brain.memory.right');
      } else {
        _misses++;
        _feedback = tr('brain.memory.wrong', {'n': _digits});
      }
      _showing = -2; // pause: no typing until the next round
    });
    if (_misses >= 2 || _len > 14) {
      widget.onDone(_best.toDouble());
      return;
    }
    Timer(const Duration(milliseconds: 900), () {
      if (mounted) _round();
    });
  }

  @override
  Widget build(BuildContext context) {
    final showing = _showing >= 0;
    final paused = _showing == -2;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(children: [
        Text(tr('brain.memory.length', {'n': _len}), style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.w800)),
        Expanded(
          child: Center(
            child: showing
                ? _bigText(_digits[_showing], size: 84)
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    _bigText(_typed.isEmpty ? '?' : _typed, size: 40),
                    if (_feedback != null) ...[const SizedBox(height: 10), Text(_feedback!, style: const TextStyle(color: Pal.textDim))],
                  ]),
          ),
        ),
        Opacity(
          opacity: showing || paused ? 0.3 : 1,
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.9,
            children: [
              for (final k in ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '⌫'])
                k.isEmpty
                    ? const SizedBox()
                    : Pressable(
                        key: ValueKey('key_$k'),
                        onTap: () => _key(k),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: Colors.white.withValues(alpha: 0.1)),
                          child: Text(k, style: const TextStyle(color: Pal.text, fontSize: 24, fontWeight: FontWeight.w900)),
                        ),
                      ),
            ],
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- math

class MathTest extends StatefulWidget {
  const MathTest({super.key, required this.onDone, this.random});
  final ScoreCallback onDone;
  final math.Random? random;

  @override
  State<MathTest> createState() => _MathTestState();
}

class _MathTestState extends _TimedState<MathTest> {
  @override
  BrainTest get test => BrainTest.math;
  @override
  ScoreCallback get onDone => widget.onDone;

  late final math.Random _r = widget.random ?? math.Random();
  late MathQ _q = MathQ.make(_r, 0);

  @override
  void next() => _q = MathQ.make(_r, correct);

  @override
  Widget build(BuildContext context) => frame(
        _bigText('${_q.text} = ?', size: 44),
        choiceGrid([for (final c in _q.choices) '$c'], _q.choices.indexOf(_q.answer)),
      );
}

// ---------------------------------------------------------------- stroop

class StroopTest extends StatefulWidget {
  const StroopTest({super.key, required this.onDone, this.random});
  final ScoreCallback onDone;
  final math.Random? random;

  static const colors = [Color(0xFFEF4444), Color(0xFF3B82F6), Color(0xFF22C55E), Color(0xFFFACC15)];
  static const names = ['red', 'blue', 'green', 'yellow'];

  @override
  State<StroopTest> createState() => _StroopTestState();
}

class _StroopTestState extends _TimedState<StroopTest> {
  @override
  BrainTest get test => BrainTest.stroop;
  @override
  ScoreCallback get onDone => widget.onDone;

  late final math.Random _r = widget.random ?? math.Random();
  int _word = 0, _ink = 1;
  List<int> _order = [0, 1, 2, 3];

  @override
  void initState() {
    super.initState();
    next();
  }

  @override
  void next() {
    _word = _r.nextInt(4);
    // Mostly mismatched (that is the hard part), sometimes the same.
    _ink = _r.nextInt(4) == 0 ? _word : (_word + 1 + _r.nextInt(3)) % 4;
    _order = [0, 1, 2, 3]..shuffle(_r);
  }

  @override
  Widget build(BuildContext context) => frame(
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('brain.stroop.ask'), style: const TextStyle(color: Pal.textDim, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          _bigText(tr('brain.color.${StroopTest.names[_word]}'), color: StroopTest.colors[_ink], size: 54),
        ]),
        choiceGrid(
          [for (final i in _order) tr('brain.color.${StroopTest.names[i]}')],
          _order.indexOf(_ink),
          colors: [for (final i in _order) StroopTest.colors[i].withValues(alpha: 0.85)],
        ),
      );
}

// ---------------------------------------------------------------- pattern

class PatternTest extends StatefulWidget {
  const PatternTest({super.key, required this.onDone, this.random});
  final ScoreCallback onDone;
  final math.Random? random;

  @override
  State<PatternTest> createState() => _PatternTestState();
}

class _PatternTestState extends _TimedState<PatternTest> {
  @override
  BrainTest get test => BrainTest.pattern;
  @override
  ScoreCallback get onDone => widget.onDone;

  late final math.Random _r = widget.random ?? math.Random();
  late PatternQ _q = PatternQ.make(_r, 0);

  @override
  void next() => _q = PatternQ.make(_r, correct);

  @override
  Widget build(BuildContext context) => frame(
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('brain.pattern.ask'), style: const TextStyle(color: Pal.textDim, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          FittedBox(child: _bigText('${_q.shown.join(', ')}, ?', size: 34)),
        ]),
        choiceGrid([for (final c in _q.choices) '$c'], _q.choices.indexOf(_q.answer)),
      );
}

// ---------------------------------------------------------------- odd one out

/// Find the one symbol that is different (visual search). Score = found in 30 s.
class OddTest extends StatefulWidget {
  const OddTest({super.key, required this.onDone, this.random});
  final ScoreCallback onDone;
  final math.Random? random;

  @override
  State<OddTest> createState() => _OddTestState();
}

class _OddTestState extends _TimedState<OddTest> {
  @override
  BrainTest get test => BrainTest.odd;
  @override
  ScoreCallback get onDone => widget.onDone;

  late final math.Random _r = widget.random ?? math.Random();
  late OddQ _q = OddQ.make(_r, 0);

  @override
  void next() => _q = OddQ.make(_r, correct);

  @override
  Widget build(BuildContext context) => frame(
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('brain.odd.ask'), style: const TextStyle(color: Pal.textDim, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: GridView.count(
              crossAxisCount: _q.size,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (var i = 0; i < _q.size * _q.size; i++)
                  Pressable(
                    key: ValueKey('odd_$i'),
                    onTap: () => answer(i, i == _q.index),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: Colors.white.withValues(alpha: 0.10),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 1.2),
                      ),
                      child: FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text(i == _q.index ? _q.odd : _q.common,
                              style: const TextStyle(color: Pal.text, fontSize: 30, fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ]),
        const SizedBox.shrink(),
      );
}

// ---------------------------------------------------------------- compare

/// Tap the bigger of two numbers / sums. Score = right answers in 30 s.
class CompareTest extends StatefulWidget {
  const CompareTest({super.key, required this.onDone, this.random});
  final ScoreCallback onDone;
  final math.Random? random;

  @override
  State<CompareTest> createState() => _CompareTestState();
}

class _CompareTestState extends _TimedState<CompareTest> {
  @override
  BrainTest get test => BrainTest.compare;
  @override
  ScoreCallback get onDone => widget.onDone;

  late final math.Random _r = widget.random ?? math.Random();
  late CompareQ _q = CompareQ.make(_r, 0);

  @override
  void next() => _q = CompareQ.make(_r, correct);

  @override
  Widget build(BuildContext context) => frame(
        Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('⚖️', style: TextStyle(fontSize: 54)),
          const SizedBox(height: 10),
          _bigText(tr('brain.compare.ask'), size: 22),
        ]),
        choiceGrid([_q.left, _q.right], _q.bigger),
      );
}

// ---------------------------------------------------------------- arrows

/// Tap the side the middle arrow points to.
class ArrowsTest extends StatefulWidget {
  const ArrowsTest({super.key, required this.onDone, this.random});
  final ScoreCallback onDone;
  final math.Random? random;

  @override
  State<ArrowsTest> createState() => _ArrowsTestState();
}

class _ArrowsTestState extends _TimedState<ArrowsTest> {
  @override
  BrainTest get test => BrainTest.arrows;
  @override
  ScoreCallback get onDone => widget.onDone;

  late final math.Random _r = widget.random ?? math.Random();
  late ArrowsQ _q = ArrowsQ.make(_r, 0);

  @override
  void next() => _q = ArrowsQ.make(_r, correct);

  @override
  Widget build(BuildContext context) => frame(
        Column(mainAxisSize: MainAxisSize.min, children: [
          _bigText(tr('brain.arrows.ask'), size: 20),
          const SizedBox(height: 24),
          FittedBox(child: _bigText(_q.text, color: Pal.gold, size: 46)),
        ]),
        choiceGrid(const ['←', '→'], _q.left ? 0 : 1),
      );
}

// ---------------------------------------------------------------- two back

/// Pictures one after another: same as the one two before, or different?
class NBackTest extends StatefulWidget {
  const NBackTest({super.key, required this.onDone, this.random});
  final ScoreCallback onDone;
  final math.Random? random;

  @override
  State<NBackTest> createState() => _NBackTestState();
}

class _NBackTestState extends _TimedState<NBackTest> {
  @override
  BrainTest get test => BrainTest.nback;
  @override
  ScoreCallback get onDone => widget.onDone;

  late final NBackStream _s = NBackStream(widget.random ?? math.Random());

  /// The first two pictures are shown openly, then only the newest.
  bool _ready = false;

  @override
  void next() => _s.advance();

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return frame(
        Column(mainAxisSize: MainAxisSize.min, children: [
          _bigText(tr('brain.nback.first'), size: 20),
          const SizedBox(height: 20),
          _bigText('${_s.items[0]}   ${_s.items[1]}', size: 64),
        ]),
        PremiumButton(key: const ValueKey('nback_ready'), label: tr('brain.nback.ready'), icon: Icons.arrow_forward_rounded, onTap: () => setState(() => _ready = true)),
      );
    }
    return frame(
      Column(mainAxisSize: MainAxisSize.min, children: [
        _bigText(tr('brain.nback.ask'), size: 20),
        const SizedBox(height: 16),
        TweenAnimationBuilder<double>(
          key: ValueKey(_s.items.length),
          tween: Tween(begin: 0.6, end: 1),
          duration: const Duration(milliseconds: 180),
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: _bigText(_s.items.last, size: 84),
        ),
      ]),
      choiceGrid([tr('brain.nback.same'), tr('brain.nback.different')], _s.same ? 0 : 1),
    );
  }
}

// ---------------------------------------------------------------- mirror

/// A turned letter: is it real or seen in a mirror?
class MirrorTest extends StatefulWidget {
  const MirrorTest({super.key, required this.onDone, this.random});
  final ScoreCallback onDone;
  final math.Random? random;

  @override
  State<MirrorTest> createState() => _MirrorTestState();
}

class _MirrorTestState extends _TimedState<MirrorTest> {
  @override
  BrainTest get test => BrainTest.mirror;
  @override
  ScoreCallback get onDone => widget.onDone;

  late final math.Random _r = widget.random ?? math.Random();
  late MirrorQ _q = MirrorQ.make(_r, 0);

  @override
  void next() => _q = MirrorQ.make(_r, correct);

  @override
  Widget build(BuildContext context) => frame(
        Column(mainAxisSize: MainAxisSize.min, children: [
          _bigText(tr('brain.mirror.ask'), size: 20),
          const SizedBox(height: 20),
          Transform.rotate(
            angle: _q.eighths * math.pi / 4,
            child: Transform.flip(flipX: _q.mirrored, child: _bigText(_q.letter, color: Pal.gold, size: 110)),
          ),
        ]),
        choiceGrid([tr('brain.mirror.real'), tr('brain.mirror.mirror')], _q.mirrored ? 1 : 0),
      );
}

// ---------------------------------------------------------------- order

/// Tap 1, 2, 3 … 16 in order as fast as you can. Score = seconds.
class OrderTest extends StatefulWidget {
  const OrderTest({super.key, required this.onDone, this.random, this.count = 16});
  final ScoreCallback onDone;
  final math.Random? random;
  final int count;

  @override
  State<OrderTest> createState() => _OrderTestState();
}

class _OrderTestState extends State<OrderTest> {
  late final math.Random _r = widget.random ?? math.Random();
  late final List<int> _nums = List.generate(widget.count, (i) => i + 1)..shuffle(_r);
  final _watch = Stopwatch();
  Timer? _tick;
  int _next = 1;
  int? _wrong;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted && _watch.isRunning) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _tap(int n) {
    if (_next > widget.count) return;
    if (n != _next) {
      AppAudio.play(Sound.fail, volume: 0.4);
      setState(() => _wrong = n);
      return;
    }
    if (!_watch.isRunning) _watch.start();
    AppAudio.play(Sound.pop, volume: 0.5);
    setState(() {
      _wrong = null;
      _next++;
    });
    if (_next > widget.count) {
      _watch.stop();
      widget.onDone(_watch.elapsedMilliseconds / 1000);
    }
  }

  @override
  Widget build(BuildContext context) {
    final side = math.sqrt(widget.count).ceil();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(children: [
        Text(tr('brain.order.next', {'n': math.min(_next, widget.count)}), style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.w900, fontSize: 18)),
        Text('${(_watch.elapsedMilliseconds / 1000).toStringAsFixed(1)} s', style: const TextStyle(color: Pal.textDim, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: GridView.count(
                crossAxisCount: side,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (final n in _nums)
                    GestureDetector(
                      key: ValueKey('order_$n'),
                      onTapDown: (_) => _tap(n),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: n < _next
                              ? const Color(0xFF22C55E).withValues(alpha: 0.35)
                              : (n == _wrong ? const Color(0xFFEF4444).withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.10)),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                        ),
                        child: Text('$n', style: TextStyle(color: n < _next ? Colors.white54 : Pal.text, fontSize: 24, fontWeight: FontWeight.w900)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- grid

/// Squares light up for a moment; tap the same squares. Each cleared round
/// adds a square; two failed rounds end the test. Score = most squares.
class GridTest extends StatefulWidget {
  const GridTest({super.key, required this.onDone, this.random, this.showMs = 1300});
  final ScoreCallback onDone;
  final math.Random? random;
  final int showMs;

  @override
  State<GridTest> createState() => _GridTestState();
}

class _GridTestState extends State<GridTest> {
  late final math.Random _r = widget.random ?? math.Random();
  int _count = 3, _best = 0, _fails = 0;
  Set<int> _target = {};
  final Set<int> _picked = {};
  bool _showing = true, _locked = false;
  int _wrongTaps = 0;
  Timer? _t;

  int get _side => _count <= 6 ? 4 : 5;

  @override
  void initState() {
    super.initState();
    _round();
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _round() {
    final cells = List.generate(_side * _side, (i) => i)..shuffle(_r);
    _target = cells.take(_count).toSet();
    _picked.clear();
    _wrongTaps = 0;
    _showing = true;
    _locked = false;
    _t?.cancel();
    _t = Timer(Duration(milliseconds: widget.showMs), () {
      if (mounted) setState(() => _showing = false);
    });
    setState(() {});
  }

  void _tap(int i) {
    if (_showing || _locked || _picked.contains(i)) return;
    if (_target.contains(i)) {
      AppAudio.play(Sound.pop, volume: 0.5);
      setState(() => _picked.add(i));
      if (_picked.length == _target.length) {
        _best = _count;
        _count++;
        _next();
      }
    } else {
      AppAudio.play(Sound.fail, volume: 0.4);
      setState(() => _wrongTaps++);
      if (_wrongTaps >= 2) {
        _fails++;
        _next();
      }
    }
  }

  void _next() {
    _locked = true;
    if (_fails >= 2 || _count > 12) {
      widget.onDone(_best.toDouble());
      return;
    }
    Timer(const Duration(milliseconds: 700), () {
      if (mounted) _round();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(children: [
        Text(tr(_showing ? 'brain.grid.watch' : 'brain.grid.tap', {'n': _count}), style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.w900, fontSize: 17)),
        const SizedBox(height: 12),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: GridView.count(
                crossAxisCount: _side,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (var i = 0; i < _side * _side; i++)
                    GestureDetector(
                      key: ValueKey('grid_$i'),
                      onTapDown: (_) => _tap(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: (_showing && _target.contains(i)) || _picked.contains(i)
                              ? const Color(0xFF60A5FA)
                              : Colors.white.withValues(alpha: 0.10),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

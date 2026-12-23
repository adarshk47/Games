import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/audio.dart';
import '../../core/economy/continue_offer.dart';
import '../../core/economy/level_gate.dart';
import '../../core/i18n/i18n.dart';
import '../../core/rewards.dart';
import '../../core/storage.dart';
import '../../core/ui/ui.dart';
import 'logic/arrow_maze_logic.dart';
import 'progress.dart';
import 'package:puzzle_hub/core/economy/undo_offer.dart';
import '../../core/economy/lose_retry.dart';
import '../../core/move_log.dart';

class ArrowMazeTheme {
  final String name;
  final List<Color> bgColors;
  const ArrowMazeTheme(this.name, this.bgColors);
}

class ArrowMazePalette {
  final String name;
  final List<Color> colors;
  const ArrowMazePalette(this.name, this.colors);
}

const List<ArrowMazeTheme> kMazeThemes = [
  ArrowMazeTheme('Dark Space', [Color(0xFF1B1840), Color(0xFF0E0B26)]),
  ArrowMazeTheme('Midnight Slate', [Color(0xFF0F172A), Color(0xFF020617)]),
  ArrowMazeTheme('Neon Cyber', [Color(0xFF180828), Color(0xFF0D021A)]),
  ArrowMazeTheme('Emerald Dark', [Color(0xFF062C22), Color(0xFF021712)]),
  ArrowMazeTheme('Deep Velvet', [Color(0xFF2C0B1E), Color(0xFF14030C)]),
  ArrowMazeTheme('Pure AMOLED', [Color(0xFF121212), Color(0xFF000000)]),
  ArrowMazeTheme('Paper White', [Color(0xFFFFFFFF), Color(0xFFF1F1F1)]),
];

/// Plain black arrows / plain white arrows (last two palettes).
final kInkPalette = kMazePalettes.length - 2;
final kChalkPalette = kMazePalettes.length - 1;

/// Index of the plain white board (black arrows) and the pure black board.
const kPaperTheme = 6;
const kAmoledTheme = 5;

const List<ArrowMazePalette> kMazePalettes = [
  ArrowMazePalette('Neon Spectrum', Pal.accents),
  ArrowMazePalette('Pastel Soft', [
    Color(0xFFFF9AA2),
    Color(0xFFFFB7B2),
    Color(0xFFFFDAC1),
    Color(0xFFE2F0CB),
    Color(0xFFB5EAD7),
    Color(0xFFC7CEEA)
  ]),
  ArrowMazePalette('Rainbow Glow', [
    Color(0xFFFF3366),
    Color(0xFFFF9900),
    Color(0xFFFFCC00),
    Color(0xFF33CC33),
    Color(0xFF3399FF),
    Color(0xFF9933FF)
  ]),
  ArrowMazePalette('Gold & Amber', [
    Color(0xFFFFD700),
    Color(0xFFFFB100),
    Color(0xFFFF8C00),
    Color(0xFFFFA500),
    Color(0xFFE6B800),
    Color(0xFFFF7F50)
  ]),
  ArrowMazePalette('Cyan Breeze', [
    Color(0xFF00F2FE),
    Color(0xFF4FACFE),
    Color(0xFF00C6FF),
    Color(0xFF0072FF),
    Color(0xFF38EF7D),
    Color(0xFF11998E)
  ]),
  ArrowMazePalette('Ink Black', [Color(0xFF111111)]),
  ArrowMazePalette('Chalk White', [Color(0xFFFFFFFF)]),
];

const _tint = Color(0xFF7C9CFF);

Color _tierColor(MazeTier t) => switch (t) {
      MazeTier.easy => const Color(0xFF4ADE80),
      MazeTier.medium => const Color(0xFF7C9CFF),
      MazeTier.hard => const Color(0xFFFFB347),
      MazeTier.extreme => const Color(0xFFFF5C7A),
    };

String _tierName(MazeTier t) => tr('common.tier.${t.key}');

IconData _tierIcon(MazeTier t) => switch (t) {
      MazeTier.easy => Icons.spa_rounded,
      MazeTier.medium => Icons.bolt_rounded,
      MazeTier.hard => Icons.local_fire_department_rounded,
      MazeTier.extreme => Icons.whatshot_rounded,
    };

/// Difficulty selection (entry point of the game).
class ArrowMazeScreen extends StatefulWidget {
  const ArrowMazeScreen({super.key});

  @override
  State<ArrowMazeScreen> createState() => _ArrowMazeScreenState();
}

class _ArrowMazeScreenState extends State<ArrowMazeScreen> {
  Future<void> _open(MazeTier tier) async {
    ArrowMazeProgress.setLastTier(tier);
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (_, _, _) => _LevelGridPage(tier: tier),
        transitionsBuilder: (_, a, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final last = ArrowMazeProgress.lastTier;
    return GameScaffold(
      title: tr('arrow_maze.title'),
      tint: _tint,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
            child: Text(tr('arrow_maze.choose_challenge'),
                style: const TextStyle(
                    color: Pal.textDim,
                    fontSize: 15,
                    fontWeight: FontWeight.w600)),
          ),
          for (var i = 0; i < MazeTier.values.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _TierCard(
                tier: MazeTier.values[i],
                isLast: MazeTier.values[i] == last,
                onTap: () => _open(MazeTier.values[i]),
              )
                  .animate(delay: (i * 90).ms)
                  .fadeIn(duration: 380.ms)
                  .slideY(begin: 0.15, end: 0, curve: Curves.easeOutCubic),
            ),
        ],
      ),
    );
  }
}

class _TierCard extends StatelessWidget {
  const _TierCard(
      {required this.tier, required this.isLast, required this.onTap});
  final MazeTier tier;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _tierColor(tier);
    final done = ArrowMazeProgress.completed(tier);
    final frac = done / tier.count;
    return GlassCard(
      onTap: onTap,
      glow: color,
      radius: 26,
      padding: const EdgeInsets.all(18),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          color.withValues(alpha: isLast ? 0.38 : 0.28),
          color.withValues(alpha: 0.06),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: Pal.accent(color),
              boxShadow: [
                BoxShadow(
                    color: color.withValues(alpha: 0.6),
                    blurRadius: 20,
                    spreadRadius: -2)
              ],
            ),
            child: Icon(_tierIcon(tier), color: Colors.white, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text(_tierName(tier),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Pal.text,
                            fontSize: 22,
                            fontWeight: FontWeight.w900)),
                  ),
                  if (isLast) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: color.withValues(alpha: 0.7)),
                      ),
                      child: Text(tr('common.last_played').toUpperCase(),
                          style: const TextStyle(
                              color: Pal.text,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6)),
                    ),
                  ],
                ]),
                const SizedBox(height: 2),
                Text(tr('arrow_maze.blurb.${tier.key}'),
                    style: const TextStyle(color: Pal.textDim, fontSize: 13)),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: frac,
                    minHeight: 7,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
                const SizedBox(height: 6),
                Text(tr('arrow_maze.levels_progress', {'done': done, 'total': tier.count}),
                    style: const TextStyle(
                        color: Pal.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right_rounded, color: Pal.textDim),
        ],
      ),
    );
  }
}

class _LevelGridPage extends StatefulWidget {
  const _LevelGridPage({required this.tier});
  final MazeTier tier;

  @override
  State<_LevelGridPage> createState() => _LevelGridPageState();
}

class _LevelGridPageState extends State<_LevelGridPage> {
  MazeTier get tier => widget.tier;

  Future<void> _open(int level) async {
    if (!ArrowMazeProgress.canPlay(tier, level)) return _skip(level);
    await ArrowMazeProgress.onStart(tier, level);
    if (!mounted) return;
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (_, _, _) => ArrowMazeGamePage(tier: tier, level: level),
        transitionsBuilder: (_, a, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  /// Any locked level can be skipped to with coins (LevelGate rules).
  Future<void> _skip(int level) async {
    await LevelGate.buy(context,
        prefix: ArrowMazeProgress.gatePrefix(tier),
        freeUpTo: ArrowMazeProgress.freeUpTo(tier),
        level: level);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final color = _tierColor(tier);
    return GameScaffold(
      title: tr('arrow_maze.grid_title', {'tier': _tierName(tier)}),
      tint: color,
      body: GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 90, mainAxisSpacing: 12, crossAxisSpacing: 12),
        itemCount: tier.count,
        itemBuilder: (context, i) {
          final level = i + 1;
          final plays = ArrowMazeProgress.skipPlaysLeft(tier, level);
          final unlocked = ArrowMazeProgress.isUnlocked(tier, level);
          final done = ArrowMazeProgress.isDone(tier, level);
          return _LevelTile(
            level: level,
            color: color,
            unlocked: unlocked || plays > 0,
            playsLeft: plays,
            done: done,
            stars: ArrowMazeProgress.stars(tier, level),
            onTap: () => _open(level),
          )
              .animate(delay: (math.min(i, 24) * 30).ms)
              .fadeIn(duration: 350.ms)
              .scale(
                  begin: const Offset(0.7, 0.7),
                  end: const Offset(1, 1),
                  curve: Curves.easeOutBack,
                  duration: 450.ms);
        },
      ),
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile(
      {required this.level,
      required this.color,
      required this.unlocked,
      required this.done,
      required this.stars,
      required this.onTap,
      this.playsLeft = 0});
  final int level, stars;

  /// Plays left on a level bought with coins (0 = not a bought level).
  final int playsLeft;
  final Color color;
  final bool unlocked, done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bought = playsLeft > 0;
    final Gradient gradient = bought
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Pal.gold.withValues(alpha: 0.42),
              color.withValues(alpha: 0.14),
            ],
          )
        : unlocked
        ? (done
            ? Pal.accent(color)
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  color.withValues(alpha: 0.38),
                  color.withValues(alpha: 0.12),
                ],
              ))
        : const LinearGradient(colors: [Color(0x14FFFFFF), Color(0x08FFFFFF)]);
    final tile = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: gradient,
        border: Border.all(
            color: bought
                ? Pal.gold
                : unlocked
                    ? Colors.white.withValues(alpha: 0.4)
                    : Pal.glassBorder,
            width: bought ? 2 : 1),
        boxShadow: unlocked
            ? [
                BoxShadow(
                    color: (bought ? Pal.gold : color)
                        .withValues(alpha: done ? 0.5 : 0.28),
                    blurRadius: done ? 18 : 12,
                    spreadRadius: -2)
              ]
            : null,
      ),
      child: !unlocked
          ? _LockedLevelLabel(level: level, fontSize: 24)
          : Center(
        child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$level',
                      style: const TextStyle(
                          color: Pal.text,
                          fontSize: 24,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 2),
                  if (bought)
                    SizedBox(
                      height: 15,
                      child: FittedBox(
                        child: Text(
                            tr('common.skip.plays_left', {'n': playsLeft}),
                            style: const TextStyle(
                                color: Pal.gold,
                                fontSize: 11,
                                fontWeight: FontWeight.w800)),
                      ),
                    )
                  else if (done)
                    StarRow(stars: stars, size: 15)
                  else
                    const SizedBox(height: 15),
                ],
              ),
      ),
    );
    final badged = bought
        ? Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: tile),
            Positioned(
              key: ValueKey('skip_badge_$level'),
              top: -5,
              right: -5,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: Pal.gold),
                child: const Icon(Icons.confirmation_number_rounded,
                    size: 13, color: Colors.black87),
              ),
            ),
          ])
        : tile;
    return unlocked
        ? Pressable(onTap: onTap, child: badged)
        : GestureDetector(
            onTap: onTap,
            child: Opacity(opacity: 0.7, child: tile));
  }
}

class _Fx {
  _Fx(this.id, this.slide, this.startMs, this.durMs, this.travel, {this.blocker});
  final int id;
  final bool slide; // false = shake
  final int startMs, durMs;
  final double travel; // slide distance in cells

  /// The arrow in the way of a blocked one (flashes red).
  final int? blocker;
}

/// Share of a flight spent pulling back before the arrow shoots off.
const _pull = 0.14;

/// Distance flown (in cells) at time [t] of a flight of [travel] cells: a
/// small pull-back, then faster and faster off the board.
double _flight(double t, double travel) {
  if (t < _pull) return -0.18 * math.sin(math.pi * t / _pull);
  return Curves.easeInQuad.transform((t - _pull) / (1 - _pull)) * travel;
}

class ArrowMazeGamePage extends StatefulWidget {
  const ArrowMazeGamePage({super.key, required this.tier, required this.level});
  final MazeTier tier;
  final int level;

  @override
  State<ArrowMazeGamePage> createState() => _ArrowMazeGamePageState();
}

class _ArrowMazeGamePageState extends State<ArrowMazeGamePage>
    with SingleTickerProviderStateMixin {
  late final MazeTier tier = widget.tier;
  int get maxLives => tier.lives;
  late int level = widget.level;
  late ArrowMazeBoard board;
  final Stopwatch _clock = Stopwatch()..start();
  final List<_Fx> _fx = [];
  late final AnimationController _tick = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1000));
  int lives = 3;
  int hintsLeft = 0;
  int moves = 0;
  int continuesUsed = 0;
  static const maxContinues = 1;
  int? hinted;
  bool over = false;
  int version = 0;
  int loadId = 0;
  int themeIdx = Storage.getInt('arrow_maze.theme', 0);
  int paletteIdx = Storage.getInt('arrow_maze.palette', 0);

  @override
  void initState() {
    super.initState();
    _tick.addListener(_onTick);
    _load(resume: true);
  }

  /// Moves of this level, saved so a level left half-way can be continued:
  /// an escaped arrow's id, ['f', id] for a blocked tap (a life lost),
  /// '+' for the second chance and 'h' for a free hint used.
  late final MoveLog _log = MoveLog('arrow_maze.${tier.key}.inprogress3');

  @override
  void dispose() {
    _tick.dispose();
    super.dispose();
  }

  void _load({bool resume = false}) {
    void fresh() {
      board = ArrowMazeLevels.generate(tier, level);
      lives = maxLives;
      hintsLeft = tier.hints;
      moves = 0;
      continuesUsed = 0;
    }

    fresh();
    final saved = resume ? _log.savedFor(level) : null;
    var replayed = false;
    if (saved != null) {
      try {
        for (final m in saved) {
          if (m is int) {
            if (board.tap(m) == true) moves++;
          } else if (m is List) {
            board.tap(m[1] as int);
            lives--;
          } else if (m == '+') {
            lives += 1;
            continuesUsed++;
          } else if (m == 'h') {
            hintsLeft--;
          }
        }
        replayed = !board.isCleared && lives > 0;
      } catch (_) {}
    }
    if (replayed) {
      _log.resume(level, saved!);
    } else {
      fresh();
      _log.start(level);
    }
    _fx.clear();
    hinted = null;
    over = false;
    version++;
    loadId++;
  }

  void _onTick() {
    final now = _clock.elapsedMilliseconds;
    final before = _fx.length;
    final expired = _fx.where((f) => now - f.startMs >= f.durMs).toList();
    if (expired.isNotEmpty) {
      _fx.removeWhere(expired.contains);
    }
    if (_fx.length != before) {
      setState(() => version++);
    }
    if (_fx.isEmpty && hinted == null) {
      _tick.stop();
    }
  }

  void _kick() {
    if (!_tick.isAnimating) _tick.repeat();
  }

  void _tap(int id) {
    if (over) return;
    final res = board.tap(id);
    if (res == null) return;
    final now = _clock.elapsedMilliseconds;
    setState(() {
      hinted = null;
      _log.add(res ? id : ['f', id]);
      if (res) {
        moves++;
        final s = board.snakes[id];
        final travel = _bodyLen(s) + board.rayCells(s).length + 1.0;
        final dur = (360 + travel * 34).clamp(460, 1150).round();
        _fx.add(_Fx(id, true, now, dur, travel));
        AppAudio.play(Sound.slide, volume: 0.6);
        // Whoosh as the arrow flies off the board.
        Future<void>.delayed(Duration(milliseconds: (dur * 0.55).round()), () {
          if (mounted) AppAudio.play(Sound.whoosh, volume: 0.8);
        });
      } else {
        lives--;
        AppAudio.play(Sound.fail);
        AppAudio.haptic(true);
        _fx.removeWhere((f) => f.id == id);
        int? blocker;
        for (final c in board.rayCells(board.snakes[id])) {
          if (board.owner[c] >= 0) {
            blocker = board.owner[c];
            break;
          }
        }
        _fx.add(_Fx(id, false, now, 560, 0, blocker: blocker));
      }
      version++;
    });
    _kick();
    if (board.isCleared) {
      over = true;
      _log.clear();
      final stars = _stars;
      unawaited(ArrowMazeProgress.complete(tier, level, stars));
      Rewards.onLevelComplete('arrow_maze', '${tier.key}-L$level',
          stars: stars);
      Future.delayed(const Duration(milliseconds: 900), _showWin);
    } else if (lives <= 0) {
      over = true;
      AppAudio.play(Sound.fail);
      Future.delayed(const Duration(milliseconds: 650), _offerContinue);
    }
  }

  /// Out of lives: offer an extra life (coins / ad) a couple of times per
  /// level before the lose dialog.
  Future<void> _offerContinue() async {
    if (!mounted) return;
    if (continuesUsed < maxContinues) {
      final id = loadId;
      final ok = await LoseRetry.offer(context);
      if (!mounted || id != loadId) return;
      if (ok) {
        _log.add('+');
        setState(() {
          continuesUsed++;
          lives += 1;
          over = false;
          version++;
        });
        return;
      }
    }
    _showLose();
  }

  Future<void> _hint() async {
    if (over) return;
    final paid = hintsLeft <= 0;
    if (paid) {
      final ok = await showContinueOffer(context, OfferKind.hint);
      if (!ok || !mounted || over) return;
      hintsLeft++;
    }
    final h = board.hint();
    if (h != null) {
      hintsLeft--;
      if (!paid) _log.add('h');
      AppAudio.play(Sound.pop);
    }
    setState(() {
      hinted = h?.id;
      version++;
    });
    if (h != null) _kick();
  }

  Future<void> _undo() async {
    if (over || board.history.isEmpty) return;
    final steps = await UndoOffer.ask(context, available: board.history.length);
    if (!mounted || over) return;
    for (var k = 0; k < steps; k++) {
      final id = board.undo();
      if (id != null) _log.popSkipping((m) => m is! int);
      if (id == null) break;
      setState(() {
        _fx.removeWhere((f) => f.id == id);
        if (moves > 0) moves--;
        hinted = null;
        version++;
      });
    }
  }

  int get _stars => (3 - (maxLives - lives)).clamp(1, 3);

  /// Restart / retry / replay. A bought (skipped) level spends one of its
  /// plays; when none are left it has to be bought again.
  Future<void> _restart() async {
    if (!ArrowMazeProgress.canPlay(tier, level)) {
      final ok = await LevelGate.buy(context,
          prefix: ArrowMazeProgress.gatePrefix(tier),
          freeUpTo: ArrowMazeProgress.freeUpTo(tier),
          level: level);
      if (!ok || !mounted) return;
    }
    await ArrowMazeProgress.onStart(tier, level);
    if (mounted) setState(_load);
  }

  void _showWin() {
    if (!mounted) return;
    final hasNext = level < tier.count;
    final stars = _stars;
    showPremiumDialog(
      context,
      title: tr('arrow_maze.win_title'),
      message: tr('arrow_maze.win_msg', {'lives': lives, 'moves': moves}),
      emoji: '🎉✨',
      stars: stars,
      color: _tierColor(tier),
      actions: [
        DialogAction(tr('common.levels'), () => Navigator.pop(context)),
        DialogAction(tr('common.replay'), _restart),
        if (hasNext)
          DialogAction(tr('common.next_level'), () {
            setState(() {
              level++;
              _load();
            });
          }, primary: true),
      ],
    );
  }

  void _showLose() {
    if (!mounted) return;
    _log.clear();
    showPremiumDialog(
      context,
      title: tr('arrow_maze.lose_title'),
      message: tr('arrow_maze.lose_msg'),
      emoji: '💔',
      color: Pal.danger,
      actions: [
        DialogAction(tr('common.levels'), () => Navigator.pop(context)),
        DialogAction(tr('common.retry'), _restart, primary: true),
      ],
    );
  }

  /// 0 = colourful, 1 = black arrows on white, 2 = white arrows on black.
  int get _contrast => themeIdx == kPaperTheme && paletteIdx == kInkPalette
      ? 1
      : (themeIdx == kAmoledTheme && paletteIdx == kChalkPalette ? 2 : 0);

  void _setContrast(int mode) {
    setState(() {
      if (_contrast == 0) {
        Storage.setInt('arrow_maze.colorTheme', themeIdx);
        Storage.setInt('arrow_maze.colorPalette', paletteIdx);
      }
      switch (mode) {
        case 1:
          themeIdx = kPaperTheme;
          paletteIdx = kInkPalette;
        case 2:
          themeIdx = kAmoledTheme;
          paletteIdx = kChalkPalette;
        default:
          themeIdx = Storage.getInt('arrow_maze.colorTheme', 0);
          paletteIdx = Storage.getInt('arrow_maze.colorPalette', 0);
          if (themeIdx == kPaperTheme) themeIdx = 0;
          if (paletteIdx >= kInkPalette) paletteIdx = 0;
      }
      version++;
    });
    Storage.setInt('arrow_maze.theme', themeIdx);
    Storage.setInt('arrow_maze.palette', paletteIdx);
  }

  int? _hit(Offset p, double cell) {
    // p is in board coordinates (pixels); grid is offset by half a cell.
    final gx = p.dx / cell - 0.5, gy = p.dy / cell - 0.5;
    final c0 = gx.floor(), r0 = gy.floor();
    int? best;
    var bestD = 0.75 * 0.75;
    for (var r = r0 - 1; r <= r0 + 2; r++) {
      for (var c = c0 - 1; c <= c0 + 2; c++) {
        if (r < 0 || r >= board.rows || c < 0 || c >= board.cols) continue;
        final id = board.snakeAtCell(r * board.cols + c);
        if (id == null) continue;
        final dx = gx - (c + 0.5), dy = gy - (r + 0.5);
        final d = dx * dx + dy * dy;
        if (d < bestD) {
          bestD = d;
          best = id;
        }
      }
    }
    return best;
  }

  void _showColorSelector() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: GlassCard(
                radius: 28,
                padding: const EdgeInsets.all(20),
                child: SingleChildScrollView(
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(tr('arrow_maze.colors_title'),
                              style: const TextStyle(
                                  color: Pal.text,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Pal.textDim),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(tr('arrow_maze.contrast'),
                        style: const TextStyle(
                            color: Pal.textDim,
                            fontSize: 14,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Row(children: [
                      for (final (m, bg, fg) in [
                        (0, const Color(0xFF1B1840), Colors.white),
                        (1, Colors.white, Colors.black),
                        (2, Colors.black, Colors.white),
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: GestureDetector(
                              key: ValueKey('maze_contrast_$m'),
                              onTap: () {
                                _setContrast(m);
                                setSheetState(() {});
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: _contrast == m ? Pal.gold : Pal.glassBorder, width: _contrast == m ? 2.5 : 1),
                                ),
                                child: Column(children: [
                                  Icon(Icons.north_east_rounded, color: m == 0 ? Pal.gold : fg, size: 22),
                                  const SizedBox(height: 4),
                                  Text(tr('arrow_maze.contrast.$m'), textAlign: TextAlign.center, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w800)),
                                ]),
                              ),
                            ),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 14),
                    Text(tr('arrow_maze.bg_theme'),
                        style: const TextStyle(
                            color: Pal.textDim,
                            fontSize: 14,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (var i = 0; i < kMazeThemes.length; i++)
                          GestureDetector(
                            onTap: () {
                              setSheetState(() => themeIdx = i);
                              setState(() => version++);
                              Storage.setInt('arrow_maze.theme', i);
                            },
                            child: Container(
                              width: 100,
                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: themeIdx == i ? Pal.gold : Pal.glassBorder,
                                  width: themeIdx == i ? 2 : 1,
                                ),
                                gradient: LinearGradient(
                                  colors: kMazeThemes[i].bgColors,
                                ),
                              ),
                              child: Text(tr('arrow_maze.theme.$i', const {}, kMazeThemes[i].name),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: kMazeThemes[i].bgColors.first.computeLuminance() > 0.5 ? Colors.black : Colors.white,
                                      fontSize: 11,
                                      fontWeight: themeIdx == i
                                          ? FontWeight.bold
                                          : FontWeight.normal)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(tr('arrow_maze.palette'),
                        style: const TextStyle(
                            color: Pal.textDim,
                            fontSize: 14,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    Column(
                      children: [
                        for (var i = 0; i < kMazePalettes.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: GlassCard(
                              onTap: () {
                                setSheetState(() => paletteIdx = i);
                                setState(() => version++);
                                Storage.setInt('arrow_maze.palette', i);
                              },
                              radius: 16,
                              padding: const EdgeInsets.all(10),
                              glow: paletteIdx == i ? Pal.gold : null,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(tr('arrow_maze.palette.$i', const {}, kMazePalettes[i].name),
                                        style: TextStyle(
                                            color: Pal.text,
                                            fontWeight: paletteIdx == i
                                                ? FontWeight.bold
                                                : FontWeight.normal)),
                                  ),
                                  Row(
                                    children: [
                                      for (final c in kMazePalettes[i].colors.take(5))
                                        Container(
                                          margin: const EdgeInsets.only(left: 4),
                                          width: 16,
                                          height: 16,
                                          decoration: BoxDecoration(
                                            color: c,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (paletteIdx == i) ...[
                                    const SizedBox(width: 8),
                                    const Icon(Icons.check_circle_rounded,
                                        color: Pal.gold, size: 20),
                                  ],
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
  }

  @override
  Widget build(BuildContext context) {
    final hidden = <int>{for (final f in _fx) f.id, ?hinted};
    final activeTheme = kMazeThemes[themeIdx.clamp(0, kMazeThemes.length - 1)];
    return GameScaffold(
      title: tr('arrow_maze.game_title', {'tier': _tierName(tier), 'n': level}),
      tint: _tierColor(tier),
      actions: [
        BarAction(
            icon: Icons.palette_rounded,
            tooltip: tr('arrow_maze.colors'),
            onTap: _showColorSelector),
        BarAction(
            icon: Icons.undo_rounded,
            tooltip: tr('common.undo'),
            onTap: over || board.history.isEmpty ? null : _undo),
        BarAction(
            icon: Icons.lightbulb_rounded,
            tooltip: tr('arrow_maze.hint_left', {'n': hintsLeft}),
            onTap: over ? null : _hint),
        BarAction(
            icon: Icons.refresh_rounded,
            tooltip: tr('common.restart'),
            onTap: _restart),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: GlassCard(
              blur: 0,
              radius: 20,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(children: [
                    for (var i = 0; i < maxLives; i++)
                      _Heart(alive: i < lives),
                  ]),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                          tr('arrow_maze.hud', {
                            'hints': hintsLeft,
                            'moves': moves,
                            'left': board.remaining,
                          }),
                          maxLines: 1,
                          style: const TextStyle(
                              color: Pal.text,
                              fontWeight: FontWeight.w700,
                              fontSize: 14)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: LayoutBuilder(builder: (context, box) {
                final cell = math.min(box.maxWidth / (board.cols + 1),
                    box.maxHeight / (board.rows + 1));
                final w = cell * (board.cols + 1);
                final h = cell * (board.rows + 1);
                final boardW = Center(
                  child: GestureDetector(
                    onTapUp: (d) {
                      final id = _hit(d.localPosition, cell);
                      if (id != null) _tap(id);
                    },
                    child: SizedBox(
                      key: ValueKey('board_${level}_$loadId'),
                      width: w,
                      height: h,
                      // A new board grows in softly.
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 480),
                        curve: Curves.easeOutBack,
                        builder: (context, v, child) => Opacity(
                          opacity: v.clamp(0.0, 1.0),
                          child: Transform.scale(scale: 0.9 + 0.1 * v, child: child),
                        ),
                        child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: activeTheme.bgColors,
                            ),
                            border: Border.all(color: Pal.glassBorder),
                          ),
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    painter: _StaticPainter(
                                        board: board,
                                        hidden: hidden,
                                        version: version,
                                        paletteIdx: paletteIdx,
                                        ink: activeTheme.bgColors.first.computeLuminance() > 0.5 ? Colors.black : Colors.white),
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _FxPainter(
                                    board: board,
                                    fx: _fx,
                                    hinted: hinted,
                                    clock: _clock,
                                    repaint: _tick,
                                    paletteIdx: paletteIdx,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      ),
                    ),
                  ),
                );
                return InteractiveViewer(
                  minScale: 1,
                  maxScale: board.rows > 20 ? 6 : 4,
                  child: SizedBox(
                      width: box.maxWidth,
                      height: box.maxHeight,
                      child: boardW),
                )
                    .animate(key: ValueKey('anim_${level}_$loadId'))
                    .fadeIn(duration: 350.ms);
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _Heart extends StatelessWidget {
  const _Heart({required this.alive});
  final bool alive;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      switchInCurve: Curves.elasticOut,
      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
      child: Padding(
        key: ValueKey(alive),
        padding: const EdgeInsets.only(right: 4),
        child: alive
            ? DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                  BoxShadow(
                      color: Pal.danger.withValues(alpha: 0.5), blurRadius: 12)
                ]),
                child: const Icon(Icons.favorite_rounded,
                    color: Pal.danger, size: 26),
              )
            : const Icon(Icons.heart_broken_rounded,
                color: Pal.textDim, size: 26),
      ),
    );
  }
}

// ---------------------------------------------------------------- painting

double _bodyLen(Snake s) => (s.length - 1).toDouble();

Color _colorOf(int id, [int paletteIdx = 0]) {
  final pal = kMazePalettes[paletteIdx.clamp(0, kMazePalettes.length - 1)].colors;
  return pal[(id * 3 + id ~/ 8) % pal.length];
}

/// Polyline of the snake body (tail -> head) in cell units (cell centers).
List<Offset> _bodyPoints(Snake s, int cols) => [
      for (final i in s.cells) Offset(i % cols + 0.5, i ~/ cols + 0.5),
    ];

/// Part of a polyline between arc-lengths [a] and [b].
List<Offset> _slice(List<Offset> pts, double a, double b) {
  final out = <Offset>[];
  var acc = 0.0;
  for (var i = 0; i < pts.length - 1; i++) {
    final p = pts[i], q = pts[i + 1];
    final len = (q - p).distance;
    final s0 = acc, s1 = acc + len;
    acc = s1;
    if (s1 <= a || s0 >= b) continue;
    final from = math.max(a, s0), to = math.min(b, s1);
    final u = (q - p) / len;
    final pa = p + u * (from - s0), pb = p + u * (to - s0);
    if (out.isEmpty) out.add(pa);
    out.add(pb);
  }
  return out;
}

void _drawSnake(Canvas canvas, List<Offset> pts, double cell, Color color,
    {double glow = 0.28, Color? glowColor, double glowWidth = 0.55}) {
  if (pts.length < 2) return;
  final path = Path()..moveTo(pts.first.dx * cell, pts.first.dy * cell);
  for (var i = 1; i < pts.length; i++) {
    path.lineTo(pts[i].dx * cell, pts[i].dy * cell);
  }
  final head = pts.last * cell;
  final dir = (pts.last - pts[pts.length - 2]);
  final u = dir / dir.distance;
  final nrm = Offset(-u.dy, u.dx);
  final tip = head + u * (cell * 0.5);
  final base = head - u * (cell * 0.02);
  final arrow = Path()
    ..moveTo(tip.dx, tip.dy)
    ..lineTo(base.dx + nrm.dx * cell * 0.3, base.dy + nrm.dy * cell * 0.3)
    ..lineTo(base.dx - nrm.dx * cell * 0.3, base.dy - nrm.dy * cell * 0.3)
    ..close();

  Paint stroke(double w, Color c) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = c;

  if (glow > 0) {
    final gc = glowColor ?? color;
    final gp = stroke(cell * glowWidth, gc.withValues(alpha: glow))
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * 0.28);
    canvas.drawPath(path, gp);
    canvas.drawPath(
        arrow,
        Paint()
          ..color = gc.withValues(alpha: glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * 0.28));
  }
  canvas.drawPath(path, stroke(cell * 0.2, color));
  canvas.drawPath(
      path, stroke(cell * 0.07, Colors.white.withValues(alpha: 0.45)));
  canvas.drawPath(arrow, Paint()..color = color);
  canvas.drawPath(
      arrow,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = cell * 0.05
        ..color = Colors.white.withValues(alpha: 0.4));
}

class _StaticPainter extends CustomPainter {
  _StaticPainter(
      {required this.board,
      required this.hidden,
      required this.version,
      this.paletteIdx = 0,
      this.ink = Colors.white});
  final ArrowMazeBoard board;
  final Set<int> hidden;
  final int version;
  final int paletteIdx;

  /// Colour of grid dots / picture outline (black on a light board).
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / (board.cols + 1);
    canvas.save();
    canvas.translate(cell * 0.5, cell * 0.5);
    final dot = Paint()..color = ink.withValues(alpha: 0.10);
    // The level's picture: a soft silhouette under the arrows.
    final tile = Paint()..color = ink.withValues(alpha: 0.06);
    final edge = Paint()..color = ink.withValues(alpha: 0.14);
    for (var r = 0; r < board.rows; r++) {
      for (var c = 0; c < board.cols; c++) {
        if (!board.isInside(r * board.cols + c)) continue;
        if (board.inside != null) {
          final rect = Rect.fromLTWH(c * cell, r * cell, cell, cell);
          canvas.drawRect(rect, tile);
          bool out(int rr, int cc) =>
              rr < 0 || cc < 0 || rr >= board.rows || cc >= board.cols || !board.isInside(rr * board.cols + cc);
          final w = cell * 0.08;
          if (out(r - 1, c)) canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, cell, w), edge);
          if (out(r + 1, c)) canvas.drawRect(Rect.fromLTWH(rect.left, rect.bottom - w, cell, w), edge);
          if (out(r, c - 1)) canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, w, cell), edge);
          if (out(r, c + 1)) canvas.drawRect(Rect.fromLTWH(rect.right - w, rect.top, w, cell), edge);
        }
        canvas.drawCircle(
            Offset((c + 0.5) * cell, (r + 0.5) * cell), cell * 0.05, dot);
      }
    }
    final glow = board.snakes.length < 60;
    for (final s in board.snakes) {
      if (board.removed.contains(s.id) || hidden.contains(s.id)) continue;
      _drawSnake(canvas, _bodyPoints(s, board.cols), cell, _colorOf(s.id, paletteIdx),
          glow: glow ? 0.22 : 0);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StaticPainter old) =>
      old.version != version || old.board != board || old.paletteIdx != paletteIdx || old.ink != ink;
}

class _FxPainter extends CustomPainter {
  _FxPainter(
      {required this.board,
      required this.fx,
      required this.hinted,
      required this.clock,
      this.paletteIdx = 0,
      required Listenable repaint})
      : super(repaint: repaint);
  final ArrowMazeBoard board;
  final List<_Fx> fx;
  final int? hinted;
  final Stopwatch clock;
  final int paletteIdx;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / (board.cols + 1);
    final now = clock.elapsedMilliseconds;
    canvas.save();
    canvas.translate(cell * 0.5, cell * 0.5);
    canvas.clipRect(Rect.fromLTWH(-cell * 0.5, -cell * 0.5, size.width, size.height));
    for (final f in fx) {
      final s = board.snakes[f.id];
      final t = ((now - f.startMs) / f.durMs).clamp(0.0, 1.0);
      final body = _bodyPoints(s, board.cols);
      final color = _colorOf(s.id, paletteIdx);
      final dir = Offset(s.dir.dc.toDouble(), s.dir.dr.toDouble());
      // A ring where the finger touched the arrow.
      final rt = (now - f.startMs) / 320;
      if (rt < 1) {
        canvas.drawCircle(
            body.last * cell,
            cell * (0.35 + 0.9 * rt),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = cell * 0.08 * (1 - rt)
              ..color = (f.slide ? Colors.white : Pal.danger).withValues(alpha: 0.6 * (1 - rt)));
      }
      if (f.slide) {
        final ray = board.rayCells(s).length.toDouble();
        final ext = [...body, body.last + dir * (ray + 3.0)];
        final d = _flight(t, f.travel);
        // A fading trail behind the flying arrow.
        if (t > _pull) {
          for (var k = 3; k >= 1; k--) {
            final g = d - k * 0.28 * (d / f.travel + 0.2);
            _drawSnake(canvas, _slice(ext, math.max(0, g), math.max(0, g) + _bodyLen(s)), cell,
                color.withValues(alpha: 0.16 / k * (1 - t) + 0.04), glow: 0);
          }
        }
        _drawSnake(canvas, _slice(ext, math.max(-0.18, d), d + _bodyLen(s)), cell, color,
            glow: 0.35 * (1 - t));
        // Sparks where the head leaves the board.
        final out = ray + 0.5;
        if (f.travel > out) {
          final te = _pull + (1 - _pull) * math.sqrt(out / f.travel);
          final a = (t - te) / 0.3;
          if (a > 0 && a < 1) {
            final at = (body.last + dir * out) * cell;
            final spark = Paint()..color = Color.lerp(color, Colors.white, 0.4)!.withValues(alpha: 1 - a);
            for (var i = 0; i < 8; i++) {
              final ang = math.atan2(dir.dy, dir.dx) + math.pi + (i - 3.5) * 0.42;
              final r = cell * (0.3 + 1.1 * Curves.easeOut.transform(a));
              canvas.drawCircle(at + Offset(math.cos(ang), math.sin(ang)) * r, cell * 0.09 * (1 - a), spark);
            }
          }
        }
      } else {
        final dx = math.sin(t * math.pi * 7) * (1 - t) * 0.16;
        final shifted = [for (final p in body) p + dir * dx];
        // The arrow in the way flashes, with a line from the head to it.
        final b = f.blocker;
        if (b != null && !board.removed.contains(b)) {
          final bs = board.snakes[b];
          final hit = board.rayCells(s).firstWhere((c) => board.owner[c] == b, orElse: () => bs.head);
          final to = Offset(hit % board.cols + 0.5, hit ~/ board.cols + 0.5);
          final line = Paint()
            ..strokeWidth = cell * 0.07
            ..strokeCap = StrokeCap.round
            ..color = Pal.danger.withValues(alpha: 0.7 * (1 - t));
          final from = body.last + dir * 0.55;
          final len = (to - from).distance;
          for (var x = 0.0; x < len - 0.2; x += 0.5) {
            canvas.drawLine((from + dir * x) * cell, (from + dir * math.min(x + 0.25, len)) * cell, line);
          }
          final pulse = (math.sin(t * math.pi * 4) + 1) / 2;
          _drawSnake(canvas, _bodyPoints(bs, board.cols), cell,
              Color.lerp(_colorOf(b, paletteIdx), Pal.danger, 0.5 * (1 - t))!,
              glow: (0.3 + 0.4 * pulse) * (1 - t), glowColor: Pal.danger);
        }
        _drawSnake(canvas, shifted, cell,
            Color.lerp(color, Pal.danger, (1 - t) * 0.9)!,
            glow: 0.5 * (1 - t), glowColor: Pal.danger);
      }
    }
    final h = hinted;
    if (h != null && !fx.any((f) => f.id == h) && !board.removed.contains(h)) {
      final s = board.snakes[h];
      final pulse = (math.sin(now / 160) + 1) / 2;
      _drawSnake(canvas, _bodyPoints(s, board.cols), cell, Pal.gold,
          glow: 0.35 + pulse * 0.5,
          glowColor: Pal.gold,
          glowWidth: 0.6 + pulse * 0.5);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FxPainter old) => true;
}

/// Locked tile content: the level number stays readable (dimmed), with a
/// small lock badge in the corner.
class _LockedLevelLabel extends StatelessWidget {
  const _LockedLevelLabel({required this.level, this.fontSize = 18});

  final int level;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('$level',
              style: TextStyle(color: Pal.textDim, fontWeight: FontWeight.w800, fontSize: fontSize)),
        ),
      ),
      const Positioned(
        top: 2,
        right: 2,
        child: Icon(Icons.lock_rounded, size: 12, color: Pal.textDim),
      ),
    ]);
  }
}

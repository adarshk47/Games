import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/audio.dart';
import '../../core/economy/undo_offer.dart';
import '../../core/i18n/i18n.dart';
import '../../core/rewards.dart';
import '../../core/storage.dart';
import '../../core/ui/player_names.dart';
import '../../core/ui/ui.dart';
import 'logic/four_row_logic.dart';

const _tint = Color(0xFFEF4444);
const _red = Color(0xFFEF4444), _yellow = Color(0xFFFACC15);

String _winsKey(FrTier t) => 'four_row.${t.name}.wins';

/// 4 in a Row: play the computer (4 levels) or a friend on this phone.
class FourRowScreen extends StatefulWidget {
  const FourRowScreen({super.key});

  @override
  State<FourRowScreen> createState() => _FourRowScreenState();
}

class _FourRowScreenState extends State<FourRowScreen> {
  /// null = menu. Tier set = vs computer; [_friends] = two players.
  FrTier? _tier;
  bool _friends = false;
  bool _inGame = false;
  FrBoard _b = FrBoard();
  bool _thinking = false;
  bool _ended = false;

  /// Disc that just landed (for its drop animation).
  int _lastCell = -1;

  void _start({FrTier? tier, bool friends = false}) {
    setState(() {
      _tier = tier;
      _friends = friends;
      _inGame = true;
      _b = FrBoard();
      _thinking = false;
      _ended = false;
      _lastCell = -1;
    });
  }

  void _menu() => setState(() => _inGame = false);

  bool get _humanTurn => _friends || _b.turn == 1;

  Future<void> _tap(int col) async {
    if (_ended || _thinking || !_humanTurn || !_b.canPlay(col)) return;
    _drop(col);
    if (!_ended && !_friends) await _computerMove();
  }

  void _drop(int col) {
    final r = _b.play(col);
    _lastCell = r * kFrCols + col;
    AppAudio.play(Sound.place);
    AppAudio.haptic();
    setState(() {});
    if (_b.over) _finish();
  }

  Future<void> _computerMove() async {
    setState(() => _thinking = true);
    final args = (List.of(_b.cells), List.of(_b.moves), _tier!.index);
    // Short pause so the move feels natural; heavy search off the UI thread.
    final results = await Future.wait([
      kIsWeb ? Future.value(frBestMoveFor(args)) : compute(frBestMoveFor, args),
      Future<void>.delayed(const Duration(milliseconds: 450)),
    ]);
    if (!mounted || !_inGame || _ended) return;
    setState(() => _thinking = false);
    _drop(results.first as int);
  }

  Future<void> _undo() async {
    if (_thinking || _ended) return;
    // Vs computer one step = your move and the computer's reply.
    final per = _friends ? 1 : 2;
    if (_b.moves.length < per) return;
    final steps = await UndoOffer.ask(context, available: _b.moves.length ~/ per);
    if (steps <= 0 || !mounted) return;
    setState(() {
      for (var i = 0; i < per; i++) {
        _b.undo();
      }
      _lastCell = -1;
    });
  }

  void _finish() {
    _ended = true;
    final w = _b.winner;
    final String title;
    final String emoji;
    if (_friends) {
      Rewards.onGameEnd('four_row', won: w != 0);
      title = w == 0 ? tr('four_row.draw') : tr('four_row.player_wins', {'name': _name(w)});
      emoji = w == 0 ? '🤝' : '🏆';
    } else if (w == 1) {
      final t = _tier!;
      Storage.setInt(_winsKey(t), Storage.getInt(_winsKey(t)) + 1);
      // Fewer moves = more stars (a quick win over the computer).
      final mine = (_b.moves.length + 1) ~/ 2;
      final stars = mine <= 10 ? 3 : (mine <= 16 ? 2 : 1);
      Rewards.onLevelComplete('four_row', '${t.name}-win', stars: stars, tier: t.name);
      title = tr('four_row.you_win');
      emoji = '🏆';
    } else {
      Rewards.onGameEnd('four_row', won: false, tier: _tier!.name);
      title = w == 0 ? tr('four_row.draw') : tr('four_row.cpu_wins', {'name': PlayerNames.bot(2)});
      emoji = w == 0 ? '🤝' : '🤖';
    }
    if (w == 0) AppAudio.play(Sound.pop);
    if (w == 2 && !_friends) AppAudio.play(Sound.fail);
    setState(() {});
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (!mounted || !_inGame) return;
      showPremiumDialog(
        context,
        title: title,
        emoji: emoji,
        message: tr('four_row.moves_n', {'n': _b.moves.length}),
        color: w == 0 ? Pal.textDim : (w == 1 || _friends ? Pal.gold : Pal.danger),
        actions: [
          DialogAction(tr('common.play_again'), () => _start(tier: _tier, friends: _friends), primary: true),
          DialogAction(tr('common.menu'), _menu),
        ],
      );
    });
  }

  String _name(int p) => _friends
      ? (p == 1 ? tr('four_row.red') : tr('four_row.yellow'))
      : (p == 1 ? tr('four_row.you') : PlayerNames.bot(2));

  @override
  Widget build(BuildContext context) {
    final label = _friends ? tr('four_row.two_players') : (_tier == null ? '' : tr('common.tier.${_tier!.name}'));
    return GameScaffold(
      title: _inGame ? '${tr('four_row.title')} · $label' : tr('four_row.title'),
      tint: _tint,
      onBack: _inGame ? _menu : null,
      actions: _inGame
          ? [
              BarAction(icon: Icons.undo_rounded, tooltip: tr('common.undo'), onTap: _undo),
              BarAction(icon: Icons.refresh_rounded, tooltip: tr('common.restart'), onTap: () => _start(tier: _tier, friends: _friends)),
            ]
          : null,
      body: _inGame ? _game() : _menuBody(),
    );
  }

  // ---------------------------------------------------------------- menu

  Widget _menuBody() => ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 14, left: 4),
            child: Text(tr('four_row.intro'), style: const TextStyle(color: Pal.textDim, fontSize: 14, height: 1.4)),
          ),
          _card(
            key: const ValueKey('fr_friends'),
            icon: Icons.people_alt_rounded,
            title: tr('four_row.two_players'),
            sub: tr('four_row.two_players_sub'),
            onTap: () => _start(friends: true),
            n: 0,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 0, 10),
            child: Text(tr('four_row.vs_cpu'), style: const TextStyle(color: Pal.text, fontSize: 16, fontWeight: FontWeight.w900)),
          ),
          for (final (n, t) in FrTier.values.indexed)
            _card(
              key: ValueKey('fr_tier_${t.name}'),
              icon: const [Icons.spa_rounded, Icons.local_fire_department_rounded, Icons.bolt_rounded, Icons.whatshot_rounded][n],
              title: tr('common.tier.${t.name}'),
              sub: tr('four_row.wins_n', {'n': Storage.getInt(_winsKey(t))}),
              onTap: () => _start(tier: t),
              n: n + 1,
            ),
        ],
      );

  Widget _card({required Key key, required IconData icon, required String title, required String sub, required VoidCallback onTap, required int n}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: GlassCard(
          key: key,
          onTap: onTap,
          blur: 0,
          glow: _tint.withValues(alpha: 0.25),
          child: Row(children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: Pal.accent(_tint)),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(color: Pal.text, fontSize: 18, fontWeight: FontWeight.w800)),
                Text(sub, style: const TextStyle(color: Pal.textDim, fontSize: 12.5)),
              ]),
            ),
            const Icon(Icons.play_arrow_rounded, color: Pal.text, size: 28),
          ]),
        ).animate().fadeIn(delay: (60 * n).ms, duration: 300.ms).slideX(begin: 0.08, end: 0),
      );

  // ---------------------------------------------------------------- game

  Widget _game() {
    final win = _b.winLine();
    final winCells = {for (final (c, r) in win ?? const <(int, int)>[]) r * kFrCols + c};
    final turnColor = _b.turn == 1 ? _red : _yellow;
    final status = _ended
        ? (_b.winner == 0 ? tr('four_row.draw') : tr('four_row.player_wins', {'name': _name(_b.winner)}))
        : (_thinking ? tr('four_row.thinking', {'name': PlayerNames.bot(2)}) : tr('four_row.turn', {'name': _name(_b.turn)}));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: GlassCard(
          blur: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: turnColor)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(status, key: const ValueKey('fr_status'), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Pal.text, fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      ),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final cell = ((box.maxWidth - 24) / kFrCols).clamp(0.0, (box.maxHeight - 24) / kFrRows).toDouble();
          return Center(
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF1D4ED8),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [BoxShadow(color: const Color(0xFF1D4ED8).withValues(alpha: 0.5), blurRadius: 20)],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var c = 0; c < kFrCols; c++)
                  GestureDetector(
                    key: ValueKey('fr_col_$c'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _tap(c),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      for (var r = kFrRows - 1; r >= 0; r--) _hole(c, r, cell, winCells.contains(r * kFrCols + c)),
                    ]),
                  ),
              ]),
            ),
          );
        }),
      ),
      const SizedBox(height: 16),
    ]);
  }

  Widget _hole(int c, int r, double cell, bool win) {
    final v = _b.at(c, r);
    final idx = r * kFrCols + c;
    Widget disc = v == 0
        ? const SizedBox.shrink()
        : Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.3, -0.3),
                colors: [Color.lerp(v == 1 ? _red : _yellow, Colors.white, 0.35)!, v == 1 ? _red : _yellow],
              ),
              border: win ? Border.all(color: Colors.white, width: 3) : null,
              boxShadow: win ? [const BoxShadow(color: Colors.white, blurRadius: 12)] : null,
            ),
          );
    if (v != 0 && idx == _lastCell) {
      disc = disc.animate().moveY(begin: -cell * (kFrRows - r), end: 0, duration: 280.ms, curve: Curves.bounceOut);
    }
    return Container(
      width: cell,
      height: cell,
      padding: EdgeInsets.all(cell * 0.08),
      child: Container(
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF0B1437)),
        child: disc,
      ),
    );
  }
}

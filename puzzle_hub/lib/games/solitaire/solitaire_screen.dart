import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/audio.dart';
import '../../core/economy/undo_offer.dart';
import '../../core/i18n/i18n.dart';
import '../../core/rewards.dart';
import '../../core/storage.dart';
import '../../core/ui/ui.dart';
import 'logic/solitaire_logic.dart';

const _tint = Color(0xFF16A34A);
const _felt = Color(0xFF0F5132);

String _winsKey(SolTier t) => 'solitaire.${t.name}.wins';
String _bestKey(SolTier t) => 'solitaire.${t.name}.best';

/// Klondike Solitaire with one-tap moves: tap a card and it goes to the best
/// place; tap the stock to draw.
class SolitaireScreen extends StatefulWidget {
  const SolitaireScreen({super.key});

  @override
  State<SolitaireScreen> createState() => _SolitaireScreenState();
}

class _SolitaireScreenState extends State<SolitaireScreen> {
  SolTier? _tier;
  SolGame? _g;
  final List<SolGame> _history = [];
  bool _ended = false;
  Timer? _auto;

  @override
  void dispose() {
    _auto?.cancel();
    super.dispose();
  }

  void _start(SolTier t) {
    _auto?.cancel();
    setState(() {
      _tier = t;
      _g = SolGame(t, DateTime.now().microsecondsSinceEpoch);
      _history.clear();
      _ended = false;
    });
  }

  void _menu() {
    _auto?.cancel();
    setState(() => _g = null);
  }

  void _remember() {
    _history.add(_g!.copy());
    if (_history.length > 60) _history.removeAt(0);
  }

  void _tapStock() {
    final g = _g!;
    if (_ended) return;
    _remember();
    if (!g.draw()) {
      _history.removeLast();
      _snack(tr('solitaire.no_redeal'));
      return;
    }
    AppAudio.play(Sound.flip);
    setState(() {});
    _check();
  }

  void _tapCard(PileRef from, int index) {
    final g = _g!;
    if (_ended) return;
    final to = g.bestTarget(from, index);
    if (to == null) {
      AppAudio.play(Sound.buzzer);
      return;
    }
    _remember();
    g.move(from, index, to);
    AppAudio.play(to.kind == PileKind.foundation ? Sound.coin : Sound.place);
    AppAudio.haptic();
    setState(() {});
    _check();
  }

  void _check() {
    final g = _g!;
    if (g.won) return _finish(true);
    if (g.canAutoFinish) {
      _auto?.cancel();
      _auto = Timer.periodic(const Duration(milliseconds: 120), (t) {
        if (!mounted || _g != g) return t.cancel();
        if (!g.autoStep()) {
          t.cancel();
        } else {
          AppAudio.play(Sound.tap);
        }
        setState(() {});
        if (g.won) {
          t.cancel();
          _finish(true);
        }
      });
      return;
    }
    if (!g.hasAnyMove) _finish(false);
  }

  Future<void> _undo() async {
    if (_history.isEmpty || _ended) return;
    final steps = await UndoOffer.ask(context, available: _history.length);
    if (steps <= 0 || !mounted) return;
    setState(() => _g = _history.removeLast());
  }

  void _finish(bool won) {
    if (_ended) return;
    _ended = true;
    final t = _tier!, g = _g!;
    int? stars;
    if (won) {
      stars = g.stars();
      Storage.setInt(_winsKey(t), Storage.getInt(_winsKey(t)) + 1);
      final best = Storage.getInt(_bestKey(t));
      if (best == 0 || g.moves < best) Storage.setInt(_bestKey(t), g.moves);
      Rewards.onLevelComplete('solitaire', '${t.name}-win', stars: stars, tier: t.name);
    } else {
      Rewards.onGameEnd('solitaire', won: false, tier: t.name);
    }
    setState(() {});
    Future<void>.delayed(Duration(milliseconds: won ? 600 : 300), () {
      if (!mounted || _g != g) return;
      showPremiumDialog(
        context,
        title: won ? tr('solitaire.won') : tr('solitaire.no_moves'),
        emoji: won ? '🏆' : '🃏',
        stars: stars,
        message: tr('solitaire.moves_n', {'n': g.moves}),
        color: won ? Pal.gold : Pal.textDim,
        actions: [
          DialogAction(tr('solitaire.new_deal'), () => _start(t), primary: true),
          if (!won) DialogAction(tr('common.undo'), () {
            setState(() => _ended = false);
            _undo();
          }),
          DialogAction(tr('common.menu'), _menu),
        ],
      );
    });
  }

  void _snack(String m) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));

  @override
  Widget build(BuildContext context) {
    final inGame = _g != null;
    return GameScaffold(
      title: inGame ? '${tr('solitaire.title')} · ${tr('common.tier.${_tier!.name}')}' : tr('solitaire.title'),
      tint: _tint,
      onBack: inGame ? _menu : null,
      actions: inGame
          ? [
              BarAction(icon: Icons.undo_rounded, tooltip: tr('common.undo'), onTap: _undo),
              BarAction(icon: Icons.style_rounded, tooltip: tr('solitaire.new_deal'), onTap: () => _start(_tier!)),
            ]
          : null,
      body: inGame ? _table() : _menuBody(),
    );
  }

  // ---------------------------------------------------------------- menu

  Widget _menuBody() => ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 14, left: 4),
            child: Text(tr('solitaire.intro'), style: const TextStyle(color: Pal.textDim, fontSize: 14, height: 1.4)),
          ),
          for (final (n, t) in SolTier.values.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassCard(
                key: ValueKey('sol_tier_${t.name}'),
                onTap: () => _start(t),
                blur: 0,
                glow: _tint.withValues(alpha: 0.25),
                child: Row(children: [
                  Container(
                    width: 50,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: Pal.accent(_tint)),
                    child: Text(const ['🂡', '🃁', '🃑', '🂱'][n], style: const TextStyle(fontSize: 26, color: Colors.white)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('common.tier.${t.name}'), style: const TextStyle(color: Pal.text, fontSize: 18, fontWeight: FontWeight.w800)),
                      Text(
                        t.redeals == null
                            ? tr('solitaire.rule_unlimited', {'n': t.draw})
                            : tr('solitaire.rule_redeals', {'n': t.draw, 'r': t.redeals}),
                        style: const TextStyle(color: _tint, fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        Storage.getInt(_bestKey(t)) > 0
                            ? tr('solitaire.wins_best', {'n': Storage.getInt(_winsKey(t)), 'best': Storage.getInt(_bestKey(t))})
                            : tr('solitaire.wins_n', {'n': Storage.getInt(_winsKey(t))}),
                        style: const TextStyle(color: Pal.textDim, fontSize: 12),
                      ),
                    ]),
                  ),
                  const Icon(Icons.play_arrow_rounded, color: Pal.text, size: 28),
                ]),
              ).animate().fadeIn(delay: (60 * n).ms, duration: 300.ms).slideX(begin: 0.08, end: 0),
            ),
        ],
      );

  // ---------------------------------------------------------------- table

  Widget _table() {
    final g = _g!;
    return Container(
      margin: const EdgeInsets.fromLTRB(6, 4, 6, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const RadialGradient(colors: [Color(0xFF15803D), _felt]),
      ),
      child: LayoutBuilder(builder: (context, box) {
        const gap = 4.0;
        final w = (box.maxWidth - 8 - gap * 6) / 7;
        final h = w * 1.4;
        return Padding(
          padding: const EdgeInsets.all(4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _stock(g, w, h),
              const SizedBox(width: gap),
              SizedBox(width: w * 2 + gap, height: h, child: _waste(g, w, h)),
              const Spacer(),
              for (var f = 0; f < 4; f++) ...[
                _foundation(g, f, w, h),
                if (f < 3) const SizedBox(width: gap),
              ],
            ]),
            const SizedBox(height: 8),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (var c = 0; c < 7; c++) ...[
                  Expanded(child: _column(g, c, w, h)),
                  if (c < 6) const SizedBox(width: gap),
                ],
              ]),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tr('solitaire.moves_n', {'n': g.moves}),
                key: const ValueKey('sol_moves'),
                style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ]),
        );
      }),
    );
  }

  Widget _stock(SolGame g, double w, double h) => GestureDetector(
        key: const ValueKey('sol_stock'),
        onTap: _tapStock,
        child: g.stock.isEmpty
            ? _slot(w, h, g.canRedeal ? Icons.refresh_rounded : Icons.block_rounded)
            : _Card(card: -1, w: w, h: h),
      );

  Widget _waste(SolGame g, double w, double h) {
    if (g.waste.isEmpty) return const SizedBox.shrink();
    final show = g.waste.sublist(math.max(0, g.waste.length - (_tier!.draw == 3 ? 3 : 1)));
    return Stack(children: [
      for (final (i, card) in show.indexed)
        Positioned(
          left: i * w * 0.45,
          child: GestureDetector(
            key: i == show.length - 1 ? const ValueKey('sol_waste_top') : null,
            onTap: i == show.length - 1 ? () => _tapCard(const PileRef(PileKind.waste), 0) : null,
            child: _Card(card: card, w: w, h: h),
          ),
        ),
    ]);
  }

  Widget _foundation(SolGame g, int f, double w, double h) {
    final pile = g.foundations[f];
    return GestureDetector(
      onTap: pile.isEmpty ? null : () => _tapCard(PileRef(PileKind.foundation, f), pile.length - 1),
      child: pile.isEmpty ? _slot(w, h, null, label: 'A') : _Card(card: pile.last, w: w, h: h),
    );
  }

  Widget _column(SolGame g, int c, double w, double h) {
    final col = g.tableau[c];
    return LayoutBuilder(builder: (context, box) {
      if (col.isEmpty) return Align(alignment: Alignment.topCenter, child: _slot(w, h, null, label: 'K'));
      final down = g.faceUp[c], up = col.length - down;
      var dDown = w * 0.2, dUp = w * 0.34;
      final need = down * dDown + (up - 1) * dUp + h;
      if (need > box.maxHeight) {
        final k = (box.maxHeight - h) / (down * dDown + (up - 1) * dUp);
        dDown *= k;
        dUp *= k;
      }
      var y = 0.0;
      final kids = <Widget>[];
      for (var i = 0; i < col.length; i++) {
        final faceUp = i >= down;
        kids.add(Positioned(
          top: y,
          child: GestureDetector(
            key: ValueKey('sol_col_${c}_$i'),
            onTap: faceUp ? () => _tapCard(PileRef(PileKind.tableau, c), i) : null,
            child: _Card(card: faceUp ? col[i] : -1, w: w, h: h),
          ),
        ));
        y += faceUp ? dUp : dDown;
      }
      return Stack(clipBehavior: Clip.none, children: kids);
    });
  }

  Widget _slot(double w, double h, IconData? icon, {String? label}) => Container(
        width: w,
        height: h,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(w * 0.12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.5),
          color: Colors.black.withValues(alpha: 0.12),
        ),
        child: icon != null
            ? Icon(icon, color: Colors.white.withValues(alpha: 0.5), size: w * 0.45)
            : Text(label ?? '', style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: w * 0.4, fontWeight: FontWeight.w900)),
      );
}

/// A playing card; [card] -1 = face down.
class _Card extends StatelessWidget {
  const _Card({required this.card, required this.w, required this.h});
  final int card;
  final double w, h;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(w * 0.12);
    if (card < 0) {
      return Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          borderRadius: r,
          border: Border.all(color: Colors.white, width: 1.5),
          gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFF4C1D95)]),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 3, offset: Offset(0, 1))],
        ),
        child: Center(child: Text('G', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: w * 0.4, fontWeight: FontWeight.w900))),
      );
    }
    final color = cardRed(card) ? const Color(0xFFDC2626) : const Color(0xFF111827);
    final suit = kSuitSymbols[cardSuit(card)];
    return Container(
      width: w,
      height: h,
      padding: EdgeInsets.all(w * 0.06),
      decoration: BoxDecoration(
        borderRadius: r,
        color: Colors.white,
        border: Border.all(color: const Color(0xFFD1D5DB)),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 3, offset: Offset(0, 1))],
      ),
      child: Stack(children: [
        Text('${rankLabel(cardRank(card))}$suit',
            style: TextStyle(color: color, fontSize: w * 0.3, fontWeight: FontWeight.w900, height: 1)),
        Align(
          alignment: const Alignment(0, 0.45),
          child: Text(suit, style: TextStyle(color: color, fontSize: w * 0.5, height: 1)),
        ),
      ]),
    );
  }
}

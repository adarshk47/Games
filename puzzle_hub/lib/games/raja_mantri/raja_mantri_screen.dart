import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/audio.dart';
import '../../core/cloud/nearby_service.dart';
import '../../core/cloud/online_service.dart';
import '../../core/i18n/i18n.dart';
import '../../core/rewards.dart';
import '../../core/storage.dart';
import '../../core/ui/player_names.dart';
import '../../core/ui/ui.dart';
import '../ludo/online/ludo_online_lobby.dart';
import '../ludo/online/ludo_online_service.dart';
import '../nearby/nearby_screen.dart';
import 'logic/raja_mantri_logic.dart';

const _tint = Color(0xFFD97706);
const _seatColors = [Color(0xFF22C55E), Color(0xFF38BDF8), Color(0xFFF472B6), Color(0xFFA78BFA)];
const _ink = Color(0xFF4A2C0A);

const rmRoleEmoji = {RmRole.raja: '👑', RmRole.mantri: '📜', RmRole.sipahi: '🛡️', RmRole.chor: '🦹'};
const _roleColor = {
  RmRole.raja: Color(0xFFB45309),
  RmRole.mantri: Color(0xFF1D4ED8),
  RmRole.sipahi: Color(0xFF15803D),
  RmRole.chor: Color(0xFFB91C1C),
};
const _faceEmoji = {RmFace.calm: '😌', RmFace.nervous: '😰', RmFace.smile: '😏'};

String _winsKey(RmLevel l) => 'raja_mantri.${l.name}.wins';

/// Raja Mantri Chor Sipahi, the paper-chit game: alone with three computer
/// players, 2–4 friends passing one phone, or everybody on their own phone
/// (online, or nearby without internet).
class RajaMantriScreen extends StatefulWidget {
  const RajaMantriScreen({super.key});

  @override
  State<RajaMantriScreen> createState() => _RajaMantriScreenState();
}

class _RajaMantriScreenState extends State<RajaMantriScreen> {
  int _friends = 4;
  int _rounds = 10;

  Future<void> _play(RmGame g) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RajaMantriPlayScreen(game: g)));
    if (mounted) setState(() {});
  }

  Widget _chips<T>(List<T> values, T current, String Function(T) label, void Function(T) pick, String keyName) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final v in values)
            ChoiceChip(
              key: ValueKey('${keyName}_$v'),
              label: Text(label(v)),
              selected: v == current,
              selectedColor: Pal.gold,
              backgroundColor: Colors.white10,
              labelStyle: TextStyle(color: v == current ? Colors.black : Pal.text, fontWeight: FontWeight.w800),
              onSelected: (_) => setState(() => pick(v)),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) => GameScaffold(
        title: tr('game.raja_mantri.title'),
        tint: _tint,
        body: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 24), children: [
          Text(tr('raja.intro'), style: const TextStyle(color: Pal.textDim, fontSize: 14, height: 1.4)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            for (final r in RmRole.values)
              Column(mainAxisSize: MainAxisSize.min, children: [
                RmChit(role: r, size: 74),
                const SizedBox(height: 4),
                Text('${r.points}', style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.w900)),
              ]),
          ]),
          const SizedBox(height: 16),
          PremiumButton(
            key: const ValueKey('rm_online'),
            label: tr('online.title'),
            icon: Icons.public_rounded,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LudoOnlineLobby(game: 'raja_mantri'))),
          ),
          const SizedBox(height: 10),
          const NearbyButton(game: 'raja_mantri'),
          const SizedBox(height: 18),
          _chips(const [5, 10, 20], _rounds, (n) => tr('raja.rounds_n', {'n': n}), (n) => _rounds = n, 'rm_rounds'),
          const SizedBox(height: 18),
          Text('🤖 ${tr('raja.vs_cpu')}', style: const TextStyle(color: Pal.text, fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          for (final (n, l) in RmLevel.values.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassCard(
                key: ValueKey('rm_level_${l.name}'),
                blur: 0,
                glow: _tint.withValues(alpha: 0.25),
                onTap: () => _play(RmGame(rounds: _rounds, level: l)),
                child: Row(children: [
                  Text(const ['🙂', '🧐', '🕵️'][n], style: const TextStyle(fontSize: 30)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('common.tier.${l.name}'), style: const TextStyle(color: Pal.text, fontSize: 18, fontWeight: FontWeight.w800)),
                      Text(tr('four_row.wins_n', {'n': Storage.getInt(_winsKey(l))}), style: const TextStyle(color: Pal.textDim, fontSize: 12.5)),
                    ]),
                  ),
                  const Icon(Icons.play_arrow_rounded, color: Pal.text, size: 28),
                ]),
              ),
            ),
          const SizedBox(height: 10),
          Text('👥 ${tr('raja.friends')}', style: const TextStyle(color: Pal.text, fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(tr('raja.friends_sub'), style: const TextStyle(color: Pal.textDim, fontSize: 12.5, height: 1.35)),
          const SizedBox(height: 10),
          _chips(const [2, 3, 4], _friends, (n) => '$n', (n) => _friends = n, 'rm_friends'),
          const SizedBox(height: 10),
          PlayerNamesEditor(count: _friends, colors: _seatColors),
          PremiumButton(
            key: const ValueKey('rm_start_friends'),
            label: tr('common.play'),
            icon: Icons.groups_rounded,
            color: _tint,
            onTap: () => _play(RmGame(humans: _friends, rounds: _rounds, level: RmLevel.medium)),
          ),
        ]),
      );
}

/// A paper chit: folded (no [role]) or opened.
class RmChit extends StatelessWidget {
  const RmChit({super.key, this.role, this.size = 70, this.glow});
  final RmRole? role;
  final double size;
  final Color? glow;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.1),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFF8E1), Color(0xFFF3DDA8)]),
          border: Border.all(color: glow ?? const Color(0xFFC79A4B), width: glow != null ? 3 : 1.4),
          boxShadow: [BoxShadow(color: (glow ?? Colors.black).withValues(alpha: 0.35), blurRadius: glow != null ? 14 : 6, offset: const Offset(0, 3))],
        ),
        child: role == null
            ? CustomPaint(painter: _FoldPainter(), child: Center(child: Text('?', style: TextStyle(color: _ink.withValues(alpha: 0.55), fontSize: size * 0.4, fontWeight: FontWeight.w900))))
            : Padding(
                padding: EdgeInsets.all(size * 0.06),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(rmRoleEmoji[role]!, style: TextStyle(fontSize: size * 0.4, height: 1.1)),
                  Flexible(
                    child: FittedBox(
                      child: Text(tr('raja.${role!.name}'), style: TextStyle(color: _roleColor[role], fontSize: size * 0.2, fontWeight: FontWeight.w900)),
                    ),
                  ),
                ]),
              ),
      );
}

/// Crease lines of a folded paper.
class _FoldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final line = Paint()
      ..color = _ink.withValues(alpha: 0.16)
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(0, s.height / 2), Offset(s.width, s.height / 2), line);
    canvas.drawLine(Offset(s.width / 2, 0), Offset(s.width / 2, s.height), line);
    canvas.drawPath(
      Path()
        ..moveTo(s.width, s.height * 0.72)
        ..lineTo(s.width, s.height)
        ..lineTo(s.width * 0.72, s.height)
        ..close(),
      Paint()..color = _ink.withValues(alpha: 0.12),
    );
  }

  @override
  bool shouldRepaint(_FoldPainter old) => false;
}

class RajaMantriPlayScreen extends StatefulWidget {
  const RajaMantriPlayScreen({super.key, required RmGame this.game}) : gameId = null;

  /// Everybody on their own phone: the moves come from the shared game.
  const RajaMantriPlayScreen.online({super.key, required String this.gameId}) : game = null;

  final RmGame? game;
  final String? gameId;

  /// How long a computer Mantri thinks.
  @visibleForTesting
  static Duration botDelay = const Duration(milliseconds: 1800);

  @override
  State<RajaMantriPlayScreen> createState() => _RajaMantriPlayScreenState();
}

class _RajaMantriPlayScreenState extends State<RajaMantriPlayScreen> {
  late RmGame _g = widget.game ?? RmGame(humans: 2, online: true);
  Timer? _bot;
  bool _recorded = false;

  bool get _online => widget.gameId != null;
  bool get _passing => !_online && _g.humans > 1;

  // ---------------------------------------------------------------- online

  StreamSubscription<LudoOnlineGame?>? _sub;
  LudoOnlineGame? _doc;
  Timer? _tick;
  bool _sending = false;
  DateTime? _resultAt;

  /// My seat (always at the bottom of the table).
  int _me = 0;

  @override
  void initState() {
    super.initState();
    if (!_online) return;
    _sub = LudoOnline.I.watch(widget.gameId!).listen(_onDoc, onError: (Object e) => debugPrint('raja online: $e'));
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _second());
  }

  RmGame _build(LudoOnlineGame d) => RmGame.replay(players: d.players.length, seed: d.seed, log: d.log);

  void _onDoc(LudoOnlineGame? d) {
    if (!mounted || d == null) return;
    final old = _doc;
    if (old != null && old.log.length == d.log.length) {
      // Only the time of the last move became known.
      setState(() => _doc = d);
      return;
    }
    final g = _build(d);
    setState(() {
      _doc = d;
      _g = g;
      _me = math.max(0, d.players.indexOf(NearbyPlay.meIn(d.id) ?? ''));
      _resultAt = g.phase == RmPhase.result ? DateTime.now() : null;
    });
    if (old != null) {
      switch (g.phase) {
        case RmPhase.result:
          _resultSound();
        case RmPhase.over:
          AppAudio.play(Sound.celebrate);
        default:
          AppAudio.play(d.log.last % 10 < 4 ? Sound.flip : Sound.pop);
      }
    }
    if (g.phase == RmPhase.over) _record();
    _drive();
  }

  int get _secondsLeft {
    final t = _doc?.updatedAt;
    if (t == null) return LudoOnline.turnTime.inSeconds;
    return LudoOnline.turnTime.inSeconds - DateTime.now().difference(t).inSeconds;
  }

  Future<void> _send(int move, {bool again = true}) async {
    if (_sending) return;
    setState(() => _sending = true);
    // Both suspects may choose their faces at the same moment: then one of
    // the two has to send again.
    for (var i = 0; i < (again ? 4 : 1) && mounted; i++) {
      final d = _doc!;
      final copy = _build(d);
      if (!copy.act(move)) break;
      String? winner;
      if (copy.phase == RmPhase.over) {
        final w = copy.ranking.first;
        winner = copy.isBot(w) ? 'bot' : d.players[w];
      }
      if (await LudoOnline.I.actRaw(d.id, d.log.length, move, endWinner: winner)) break;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    if (mounted) setState(() => _sending = false);
  }

  void _second() {
    if (!mounted || _doc == null || _doc!.over) return;
    setState(() {});
    if (_sending) return;
    // The next round starts by itself; the phones take turns trying.
    if (_resultAt case final t?) {
      if (DateTime.now().difference(t).inSeconds >= 7 + 3 * _me) _send(_me * 10 + RmGame.nextCode, again: false);
      return;
    }
    // Someone has been silent for 30 s: another phone plays for them.
    for (final w in _g.waiting) {
      if (w == _me) continue;
      if (_secondsLeft > -3 * ((_me - w) % _g.humans - 1) - 1) continue;
      final r = math.Random();
      _send(
        switch (_g.phase) {
          RmPhase.pick => RmGame.pickMove(w, [0, 1, 2, 3].firstWhere((c) => !_g.chitOf.contains(c))),
          RmPhase.face => RmGame.faceMove(w, RmFace.values[r.nextInt(3)]),
          _ => _g.accuseMove(w, _g.suspects[r.nextInt(2)]),
        },
        again: false,
      );
      return;
    }
  }

  /// With friends: the chit just drawn, shown only to the one who drew it.
  int? _peek;

  @override
  void dispose() {
    _bot?.cancel();
    _tick?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  String _name(int s) {
    if (_g.isBot(s)) return PlayerNames.bot(s);
    if (_passing) return PlayerNames.friend(s);
    return s == _me ? tr('four_row.you') : (_doc?.names[s] ?? '');
  }

  void _pick(int c) {
    final s = _g.picker;
    if (_online) {
      if (s == _me && !_g.chitOf.contains(c)) _send(RmGame.pickMove(_me, c));
      return;
    }
    if (s == null || _peek != null || !_g.pick(c)) return;
    AppAudio.play(Sound.flip);
    AppAudio.haptic();
    setState(() => _peek = _passing ? s : null);
    if (!_passing) _afterPick();
  }

  void _hide() {
    setState(() => _peek = null);
    if (_g.phase != RmPhase.pick) _afterPick();
  }

  void _afterPick() {
    AppAudio.play(Sound.swoosh);
    _drive();
  }

  /// Lets a computer Mantri guess.
  void _drive() {
    _bot?.cancel();
    if (_g.phase != RmPhase.guess || !_g.isBot(_g.mantri)) return;
    _bot = Timer(RajaMantriPlayScreen.botDelay, () {
      if (!mounted) return;
      if (!_online) return _accuse(_g.botAccuse());
      if (!_g.botGuess()) return;
      _resultAt = DateTime.now();
      _resultSound();
      setState(() {});
    });
  }

  void _accuse(int seat) {
    if (_online) {
      _send(_g.accuseMove(_me, seat));
      return;
    }
    if (!_g.accuse(seat)) return;
    _resultSound();
    setState(() {});
  }

  void _resultSound() {
    // Good news or bad news for the player (friends: for the Mantri).
    final good = _passing ? _g.caught : (_g.gained[_me] > 0);
    AppAudio.play(good ? Sound.success : Sound.fail);
    AppAudio.haptic();
  }

  void _next() {
    if (_online) {
      _send(_me * 10 + RmGame.nextCode, again: false);
      return;
    }
    _g.next();
    AppAudio.play(_g.phase == RmPhase.over ? Sound.celebrate : Sound.slide);
    setState(() {});
    if (_g.phase == RmPhase.over) _record();
  }

  void _record() {
    if (_recorded) return;
    _recorded = true;
    final first = _g.ranking.first;
    if (_online) {
      final key = 'raja_mantri.online.done.${widget.gameId}';
      if (Storage.getBool(key)) return;
      Storage.setBool(key, true);
      final won = _g.scores[_me] == _g.scores[first];
      Rewards.onGameEnd('raja_mantri', won: won, tier: 'online');
      if (!NearbyPlay.owns(widget.gameId!)) unawaited(OnlineService.I.recordResult(won: won, lost: !won));
      return;
    }
    if (_passing) {
      Rewards.onGameEnd('raja_mantri', won: !_g.isBot(first));
    } else if (_g.scores[0] == _g.scores[first]) {
      Storage.setInt(_winsKey(_g.level), Storage.getInt(_winsKey(_g.level)) + 1);
      final second = _g.ranking.where((s) => s != 0).map((s) => _g.scores[s]).reduce(math.max);
      final lead = (_g.scores[0] - second) / _g.rounds;
      Rewards.onLevelComplete('raja_mantri', '${_g.level.name}-win', stars: lead >= 120 ? 3 : (lead >= 50 ? 2 : 1), tier: _g.level.name);
    } else {
      Rewards.onGameEnd('raja_mantri', won: false, tier: _g.level.name);
    }
  }

  void _again() => setState(() {
        _g = RmGame(humans: _g.humans, rounds: _g.rounds, level: _g.level);
        _recorded = false;
        _peek = null;
      });

  // ---------------------------------------------------------------- table

  /// Whether everyone may see the chit of [s] now.
  bool _open(int s) {
    if (_g.phase == RmPhase.pick || _peek != null) return false;
    if (_g.phase == RmPhase.result || _g.phase == RmPhase.over) return true;
    final r = _g.roleOf(s);
    return r == RmRole.raja || r == RmRole.mantri || (!_passing && s == _me);
  }

  bool _canAccuse(int s) => _g.phase == RmPhase.guess && _peek == null && (_online ? _g.mantri == _me && !_sending : !_g.isBot(_g.mantri)) && _g.suspects.contains(s);

  Widget _seat(int s, double chit) {
    final open = _open(s);
    final role = open ? _g.roleOf(s) : null;
    final has = _g.chitOf[s] != null && _peek != s;
    final face = _g.phase.index >= RmPhase.guess.index && _g.phase != RmPhase.over ? _g.faces[s] : null;
    final result = _g.phase == RmPhase.result;
    final target = _canAccuse(s);
    final turn = _g.picker == s || _peek == s || (_g.phase == RmPhase.guess && _g.mantri == s) || (_online && _g.phase == RmPhase.face && _g.waiting.contains(s));
    return GestureDetector(
      key: ValueKey('rm_seat_$s'),
      behavior: HitTestBehavior.opaque,
      onTap: target ? () => _accuse(s) : null,
      child: SizedBox(
        width: chit + 44,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(clipBehavior: Clip.none, children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
              child: has
                  ? RmChit(
                      key: ValueKey('$s-${role?.name}-${_g.round}'),
                      role: role,
                      size: chit,
                      glow: target ? Pal.gold : (result && _g.accused == s ? (_g.caught ? const Color(0xFF22C55E) : const Color(0xFFEF4444)) : null),
                    )
                  : Container(
                      key: const ValueKey('empty'),
                      width: chit,
                      height: chit,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(chit * 0.1),
                        color: Colors.black12,
                        border: Border.all(color: Colors.white24),
                      ),
                    ),
            ),
            if (face != null)
              Positioned(
                right: -20,
                top: -12,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                  child: Text(_faceEmoji[face]!, style: const TextStyle(fontSize: 22, height: 1.2)),
                ).animate(key: ValueKey('face$s${_g.round}')).scale(duration: 260.ms, curve: Curves.easeOutBack),
              ),
          ]),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: turn ? Pal.gold : Colors.black45,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _seatColors[s], width: 1.4),
            ),
            child: Text(_name(s),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: turn ? Colors.black : Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
          ),
          Text(
            result ? '${_g.scores[s]}  (+${_g.gained[s]})' : '${_g.scores[s]}',
            key: ValueKey('rm_score_$s'),
            maxLines: 1,
            style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w900),
          ),
        ]),
      ),
    );
  }

  /// The middle of the table: chits to draw, or Raja's order.
  Widget _middle(double chit) {
    if (_g.phase == RmPhase.pick && _peek == null) {
      return Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
        for (var c = 0; c < 4; c++)
          if (_g.chitOf.contains(c))
            SizedBox(width: chit, height: chit)
          else
            GestureDetector(
              key: ValueKey('rm_chit_$c'),
              onTap: () => _pick(c),
              child: Transform.rotate(angle: const [-0.12, 0.09, 0.07, -0.1][c], child: RmChit(size: chit)),
            ).animate(key: ValueKey('chit$c-${_g.round}')).fadeIn(delay: (70 * c).ms).scale(begin: const Offset(0.3, 0.3), curve: Curves.easeOutBack),
      ]);
    }
    if (_peek != null || _g.phase == RmPhase.over) return const SizedBox();
    return Text(
      _g.phase == RmPhase.result ? (_g.caught ? '🎉' : '💨') : '🔍',
      style: TextStyle(fontSize: chit * 0.8),
    ).animate(key: ValueKey('${_g.phase}${_g.round}')).scale(duration: 300.ms, curve: Curves.easeOutBack);
  }

  Widget _table() => LayoutBuilder(builder: (context, box) {
        final chit = math.min(box.maxWidth / 4.8, box.maxHeight / 6).clamp(44.0, 92.0);
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            gradient: const RadialGradient(radius: 0.9, colors: [Color(0xFF9A5B22), Color(0xFF5A300E)]),
            border: Border.all(color: const Color(0xFFD9A35A), width: 3),
          ),
          child: Stack(children: [
            Align(alignment: const Alignment(0, 0.96), child: _seat(_me, chit)),
            Align(alignment: const Alignment(-0.96, -0.1), child: _seat((_me + 1) % 4, chit)),
            Align(alignment: const Alignment(0, -0.92), child: _seat((_me + 2) % 4, chit)),
            Align(alignment: const Alignment(0.96, -0.1), child: _seat((_me + 3) % 4, chit)),
            Align(
              alignment: const Alignment(0, -0.06),
              child: SizedBox(width: math.max(0.0, math.min(chit * 2 + 16, box.maxWidth - 2 * (chit + 44) - 24)), child: FittedBox(child: SizedBox(width: chit * 2 + 12, child: Center(child: _middle(chit))))),
            ),
          ]),
        );
      });

  // ---------------------------------------------------------------- panel

  /// "😰 Chor 2 · Sipahi 0" for the suspects: what their face meant before.
  Widget? _notebook() {
    if (_g.phase != RmPhase.guess || _g.isBot(_g.mantri) || (_online && _g.mantri != _me) || _g.level == RmLevel.hard) return null;
    final rows = [
      for (final s in _g.suspects)
        if (_g.faces[s] case final f?)
          if (_g.seen[s][f] case (final c, final n)?)
            '${_name(s)} ${_faceEmoji[f]}  ${tr('raja.chor')} $c · ${tr('raja.sipahi')} $n',
    ];
    if (rows.isEmpty) return null;
    return Text('📒 ${tr('raja.notebook')}\n${rows.join('\n')}',
        key: const ValueKey('rm_notebook'), textAlign: TextAlign.center, style: const TextStyle(color: Pal.gold, fontSize: 12, height: 1.4, fontWeight: FontWeight.w700));
  }

  String _message() {
    if (_g.phase == RmPhase.pick) {
      if (_online && _g.picker != _me) return tr('ludo.waiting_for', {'name': _name(_g.picker!)});
      return _passing ? tr('raja.pass', {'name': _name(_g.picker!)}) : tr('raja.pick');
    }
    if (_g.phase == RmPhase.face) {
      if (!_g.waiting.contains(_me)) return tr('ludo.waiting_for', {'name': _g.waiting.map(_name).join(', ')});
      return tr('raja.face_ask', {'role': tr('raja.${_g.roleOf(_me)!.name}')});
    }
    if (_g.phase == RmPhase.guess) {
      if (_g.isBot(_g.mantri) || (_online && _g.mantri != _me)) return tr('raja.thinking', {'name': _name(_g.mantri)});
      return _passing ? tr('raja.guess_ask', {'name': _name(_g.mantri)}) : tr('raja.guess_you');
    }
    if (!_passing && !_online) return tr(_g.caught ? 'raja.caught_solo' : 'raja.escaped_solo');
    return tr(_g.caught ? 'raja.caught' : 'raja.escaped', {'name': _name(_g.seatOf(RmRole.chor)), 'mantri': _name(_g.mantri)});
  }

  Widget _panel() {
    final note = _notebook();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      child: GlassCard(
        blur: 0,
        padding: const EdgeInsets.all(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96, minWidth: double.infinity),
          child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(_message(),
                key: const ValueKey('rm_msg'), textAlign: TextAlign.center, style: const TextStyle(color: Pal.text, fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.3)),
            if (note != null) Padding(padding: const EdgeInsets.only(top: 6), child: note),
            if (_online && _g.waiting.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('⏱ ${_secondsLeft.clamp(0, 30)}', style: const TextStyle(color: Pal.textDim, fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
            if (_g.phase == RmPhase.face && _g.waiting.contains(_me)) ...[
              const SizedBox(height: 10),
              Row(children: [
                for (final f in RmFace.values)
                  Expanded(
                    child: Pressable(
                      key: ValueKey('rm_face_${f.name}'),
                      onTap: () {
                        if (_online) {
                          _send(RmGame.faceMove(_me, f));
                          return;
                        }
                        _g.showFace(f);
                        AppAudio.play(Sound.pop);
                        setState(() {});
                        _drive();
                      },
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                        decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white24)),
                        child: Column(children: [
                          Text(_faceEmoji[f]!, style: const TextStyle(fontSize: 28)),
                          FittedBox(child: Text(tr('raja.face.${f.name}'), style: const TextStyle(color: Pal.text, fontSize: 12, fontWeight: FontWeight.w700))),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ],
            if (_g.phase == RmPhase.result) ...[
              const SizedBox(height: 10),
              PremiumButton(
                key: const ValueKey('rm_next'),
                label: tr(_g.round >= _g.rounds ? 'raja.final' : 'raja.next_round'),
                icon: Icons.arrow_forward_rounded,
                color: _tint,
                compact: true,
                onTap: _next,
              ),
            ],
          ]),
        ),
      ),
    );
  }

  /// Full-screen secret: only the player who drew may look.
  Widget _secret() {
    final s = _peek!;
    final r = _g.roleOf(s)!;
    return Container(
      color: const Color(0xF20F0A1F),
      padding: const EdgeInsets.all(24),
      child: Center(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_name(s), style: TextStyle(color: _seatColors[s], fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 16),
            RmChit(role: r, size: 170, glow: _seatColors[s]).animate().scale(duration: 350.ms, curve: Curves.easeOutBack),
            const SizedBox(height: 16),
            Text(tr(r == RmRole.raja || r == RmRole.mantri ? 'raja.you_are' : 'raja.secret', {'role': tr('raja.${r.name}')}),
                textAlign: TextAlign.center, style: const TextStyle(color: Pal.text, fontSize: 17, fontWeight: FontWeight.w800, height: 1.35)),
            const SizedBox(height: 22),
            PremiumButton(key: const ValueKey('rm_hide'), label: tr('raja.hide'), icon: Icons.visibility_off_rounded, color: _tint, onTap: _hide),
          ]),
        ),
      ),
    );
  }

  Widget _final() {
    final rank = _g.ranking;
    return ListView(padding: const EdgeInsets.all(20), children: [
      const Center(child: Text('👑', style: TextStyle(fontSize: 64))),
      Text(tr('raja.wins', {'name': _name(rank.first)}),
          key: const ValueKey('rm_winner'), textAlign: TextAlign.center, style: const TextStyle(color: Pal.gold, fontSize: 26, fontWeight: FontWeight.w900)),
      const SizedBox(height: 18),
      for (final (i, s) in rank.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GlassCard(
            blur: 0,
            glow: i == 0 ? Pal.gold : null,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              Text(const ['🥇', '🥈', '🥉', '4️⃣'][i], style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(child: Text(_name(s), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Pal.text, fontSize: 16, fontWeight: FontWeight.w800))),
              Text('${_g.scores[s]}', style: const TextStyle(color: Pal.gold, fontSize: 18, fontWeight: FontWeight.w900)),
            ]),
          ),
        ),
      const SizedBox(height: 14),
      if (!_online) ...[
        PremiumButton(key: const ValueKey('rm_again'), label: tr('common.play_again'), icon: Icons.replay_rounded, color: _tint, onTap: _again),
        const SizedBox(height: 10),
      ],
      PremiumButton(key: const ValueKey('rm_menu'), label: tr(_online ? 'online.back_lobby' : 'common.menu'), icon: Icons.home_rounded, compact: true, onTap: () => Navigator.of(context).pop()),
    ]);
  }

  @override
  Widget build(BuildContext context) => GameScaffold(
        title: _g.phase == RmPhase.over ? tr('game.raja_mantri.title') : tr('biz.round', {'n': _g.round, 'max': _g.rounds}),
        tint: _tint,
        body: _online && _doc == null
            ? const Center(child: CircularProgressIndicator(color: Pal.gold))
            : _g.phase == RmPhase.over
            ? _final()
            : Stack(children: [
                Column(children: [const SizedBox(height: 8), Expanded(child: _table()), if (_peek == null) _panel()]),
                if (_peek != null) Positioned.fill(child: _secret()),
              ]),
      );
}

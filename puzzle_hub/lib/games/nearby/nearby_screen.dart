import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../core/account/account_service.dart';
import '../../core/audio.dart';
import '../../core/cloud/nearby_service.dart';
import '../../core/i18n/i18n.dart';
import '../../core/storage.dart';
import '../../core/ui/ui.dart';
import '../chess/online/online_chess_screen.dart';
import '../ludo/online/ludo_online_lobby.dart';

const _tint = Color(0xFF0EA5E9);

/// Menu button of every game that can be played nearby. Not on the website:
/// a browser cannot open a room for other phones.
class NearbyButton extends StatelessWidget {
  const NearbyButton({super.key, required this.game});
  final String game;

  @override
  Widget build(BuildContext context) => kIsWeb ? const SizedBox.shrink() : GlassCard(
        key: const ValueKey('nearby_open'),
        blur: 0,
        glow: _tint.withValues(alpha: 0.4),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NearbyScreen(game: game))),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          const Icon(Icons.wifi_tethering_rounded, color: _tint, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('near.title'), style: const TextStyle(color: Pal.text, fontSize: 16, fontWeight: FontWeight.w900)),
              Text(tr('near.intro'), style: const TextStyle(color: Pal.textDim, fontSize: 12.5, height: 1.3)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: Pal.text),
        ]),
      );
}

/// Play with phones next to this one, without internet: make a room, or join
/// one on the same Wi-Fi / hotspot with its code.
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({super.key, required this.game, this.play, this.addresses});
  final String game;

  /// For tests: another phone's service, and where to look for rooms.
  final NearbyPlay? play;
  final Future<List<InternetAddress>> Function()? addresses;

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen> {
  late final NearbyPlay _p = widget.play ?? NearbyPlay.I;
  late final _name = TextEditingController(text: _savedName());
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  /// The game whose screen was opened last, and its route.
  String? _opened;
  Route<void>? _route;

  static String _savedName() {
    final s = Storage.getString('near.name') ?? '';
    return s.isNotEmpty ? s : AccountService.I.name;
  }

  Future<List<InternetAddress>> _addresses() => widget.addresses?.call() ?? NearbyPlay.wifiAddresses();

  @override
  void initState() {
    super.initState();
    _p.state.addListener(_onState);
    _p.link.addListener(_onLink);
  }

  @override
  void dispose() {
    _p.state.removeListener(_onState);
    _p.link.removeListener(_onLink);
    _name.dispose();
    _code.dispose();
    unawaited(_p.leave());
    unawaited(NearbyPlay.useWifi(false));
    super.dispose();
  }

  void _onState() {
    if (!mounted) return;
    setState(() {});
    final st = _p.state.value;
    if (st == null) return;
    if (st.running && st.gameId != _opened && st.seated.contains(_p.uid)) _open(st);
    // The host stopped the game: everybody back to the room.
    if (st.over && st.reason == 'stopped') _closeGame();
  }

  void _onLink() {
    if (!mounted) return;
    setState(() {});
    if (_p.link.value != NearbyLink.closed) return;
    _closeGame();
    _error = 'near.host_left';
    unawaited(_p.leave());
  }

  void _closeGame() {
    final r = _route;
    _route = null;
    if (r == null || !r.isActive) return;
    final nav = Navigator.of(context);
    // Dialogs on top of the game go first.
    nav.popUntil((x) => x == r || x.isFirst);
    if (r.isActive) nav.removeRoute(r);
  }

  void _open(NearbyState st) {
    _closeGame();
    final id = _opened = st.gameId!;
    AppAudio.play(Sound.success);
    final r = _route = MaterialPageRoute<void>(
      builder: (_) => _NearbyGame(play: _p, gameId: id, child: st.game == 'chess' ? OnlineChessScreen(gameId: id) : boardGameScreen(id, st.game)),
    );
    unawaited(Navigator.of(context).push(r).then((_) {
      if (_route == r) _route = null;
      if (mounted) setState(() {});
    }));
  }

  String _takeName() {
    Storage.setString('near.name', _name.text.trim());
    return _name.text;
  }

  Future<void> _run(Future<String?> Function() job) async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    String? err;
    try {
      err = await job();
    } catch (e) {
      debugPrint('nearby: $e');
      err = 'near.no_wifi';
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  Future<String?> _make() async {
    await _p.host(game: widget.game, name: _takeName(), max: widget.game == 'chess' ? 2 : 4);
    return (await _addresses()).isEmpty ? 'near.no_wifi' : null;
  }

  Future<String?> _join() async {
    final code = _code.text.trim();
    if (code.length != 4) return 'near.none';
    await NearbyPlay.useWifi(true);
    final mine = await _addresses();
    if (mine.isEmpty) return 'near.no_wifi';
    final room = await _p.find(mine, code);
    if (!mounted) return null;
    if (room == null) return 'near.none';
    if (room.game != widget.game) return 'near.other_game';
    return _p.join(room, _takeName());
  }

  Widget _step(String n, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: _tint),
            child: Text(n, textScaler: TextScaler.noScaling, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: Pal.text, fontSize: 14, height: 1.35))),
        ]),
      );

  List<Widget> _menu() => [
        GlassCard(
          blur: 0,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Column(children: [_step('1', tr('near.step1')), _step('2', tr('near.step2')), _step('3', tr('near.step3'))]),
        ),
        const SizedBox(height: 14),
        TextField(
          key: const ValueKey('near_name'),
          controller: _name,
          maxLength: 16,
          style: const TextStyle(color: Pal.text, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
            labelText: tr('near.name'),
            labelStyle: const TextStyle(color: Pal.textDim),
            counterText: '',
            prefixIcon: const Icon(Icons.person_rounded, color: Pal.gold),
          ),
        ),
        const SizedBox(height: 16),
        PremiumButton(key: const ValueKey('near_make'), label: tr('ludo.create_room'), icon: Icons.add_home_rounded, color: _tint, onTap: _busy ? null : () => _run(_make)),
        const SizedBox(height: 18),
        GlassCard(
          blur: 0,
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('ludo.join_room'), style: const TextStyle(color: Pal.text, fontWeight: FontWeight.w800)),
            Row(children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('near_code'),
                  controller: _code,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Pal.gold, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 8),
                  decoration: const InputDecoration(hintText: '0000', hintStyle: TextStyle(color: Colors.white24), counterText: ''),
                  onSubmitted: (_) => _run(_join),
                ),
              ),
              const SizedBox(width: 10),
              PremiumButton(key: const ValueKey('near_join'), label: tr('ludo.join'), compact: true, onTap: _busy ? null : () => _run(_join)),
            ]),
          ]),
        ),
        if (_busy)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Pal.gold, strokeWidth: 3)),
              const SizedBox(width: 12),
              Flexible(child: Text(tr('near.searching'), style: const TextStyle(color: Pal.textDim))),
            ]),
          ),
      ];

  List<Widget> _room(NearbyState st) => [
        GlassCard(
          blur: 0,
          glow: _tint,
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Text(tr('near.code_tell'), textAlign: TextAlign.center, style: const TextStyle(color: Pal.textDim, fontSize: 14, height: 1.35)),
            FittedBox(
              child: Text(st.code, key: const ValueKey('near_room_code'), style: const TextStyle(color: Pal.gold, fontSize: 56, fontWeight: FontWeight.w900, letterSpacing: 10)),
            ),
            const SizedBox(height: 8),
            for (final (i, n) in st.names.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Icon(i == 0 ? Icons.star_rounded : Icons.phone_android_rounded, color: i == 0 ? Pal.gold : Pal.textDim, size: 22),
                  const SizedBox(width: 10),
                  Expanded(child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Pal.text, fontSize: 16, fontWeight: FontWeight.w800))),
                  if (st.players[i] == _p.uid) const Icon(Icons.check_circle_rounded, color: Color(0xFF22C55E), size: 20),
                ]),
              ),
            const SizedBox(height: 8),
            Text(tr('ludo.room_count', {'n': st.players.length, 'max': st.max}), style: const TextStyle(color: Pal.textDim, fontSize: 13)),
          ]),
        ),
        const SizedBox(height: 14),
        if (_p.link.value == NearbyLink.lost)
          Text(tr('near.lost'), textAlign: TextAlign.center, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.w700))
        else if (st.running && st.seated.contains(_p.uid))
          PremiumButton(key: const ValueKey('near_back'), label: tr('near.back_game'), icon: Icons.play_arrow_rounded, color: _tint, onTap: () => _open(st))
        else if (!_p.isHost)
          Text(tr('ludo.room_wait_host'), textAlign: TextAlign.center, style: const TextStyle(color: Pal.textDim, fontSize: 15))
        else if (st.players.length < 2)
          Text(tr('near.wait'), textAlign: TextAlign.center, style: const TextStyle(color: Pal.textDim, fontSize: 15, height: 1.4))
        else
          PremiumButton(key: const ValueKey('near_start'), label: tr('ludo.start'), icon: Icons.play_arrow_rounded, color: _tint, onTap: _p.start),
        const SizedBox(height: 12),
        TextButton(
          key: const ValueKey('near_leave'),
          onPressed: () {
            setState(() => _error = null);
            unawaited(_p.leave());
          },
          child: Text(tr('ludo.leave'), style: const TextStyle(color: Pal.textDim, fontWeight: FontWeight.w700)),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final st = _p.state.value;
    return GameScaffold(
      title: tr('game.${widget.game}.title'),
      tint: _tint,
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        Text('📶 ${tr('near.title')}', style: const TextStyle(color: Pal.text, fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(tr(_error!),
                key: const ValueKey('near_error'), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFCA5A5), fontWeight: FontWeight.w800, height: 1.4)),
          ),
        ...(st == null ? _menu() : _room(st)),
      ]),
    );
  }
}

/// Around a running nearby game: shows a lost connection, and asks before
/// leaving (the host ends the game for everybody).
class _NearbyGame extends StatelessWidget {
  const _NearbyGame({required this.play, required this.gameId, required this.child});
  final NearbyPlay play;
  final String gameId;
  final Widget child;

  Future<void> _ask(BuildContext context) async {
    var yes = false;
    await showPremiumDialog(
      context,
      title: tr('near.leave_q'),
      emoji: '🚪',
      dismissible: true,
      actions: [
        DialogAction(tr('ludo.leave'), () => yes = true, primary: true),
        DialogAction(tr('common.cancel'), () {}),
      ],
    );
    if (!yes || !context.mounted) return;
    if (play.isHost) {
      play.stopGame();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([play.state, play.link]),
        builder: (context, child) {
          final st = play.state.value;
          final running = st != null && st.running && st.gameId == gameId;
          return PopScope<void>(
            canPop: !running,
            onPopInvokedWithResult: (popped, _) {
              if (!popped) _ask(context);
            },
            child: Stack(children: [
              child!,
              if (play.link.value == NearbyLink.lost)
                Align(
                  alignment: Alignment.topCenter,
                  child: SafeArea(
                    child: Material(
                      color: const Color(0xFFB91C1C),
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Text(tr('near.lost'), key: const ValueKey('near_lost'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                ),
            ]),
          );
        },
        child: child,
      );
}

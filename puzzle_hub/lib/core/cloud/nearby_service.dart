import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../ads/offline_guard.dart';
import '../storage.dart';
import 'online_service.dart';

/// What every phone in a nearby room knows. The host sends it whole after
/// each change, so a phone that lost the connection is up to date again with
/// the next message.
@immutable
class NearbyState {
  const NearbyState({
    required this.game,
    required this.players,
    required this.names,
    required this.max,
    this.code = '',
    this.gameId,
    this.seated = const [],
    this.seatNames = const [],
    this.seed = 1,
    this.log = const [],
    this.over = false,
    this.result,
    this.reason,
    this.updatedAt,
  });

  /// Registry id: 'ludo', 'snakes', 'business', 'raja_mantri' or 'chess'.
  final String game;

  /// Everybody in the room, the host first.
  final List<String> players, names;
  final int max;

  /// Four digits the others type to join.
  final String code;

  /// The running (or last) game and who sits where in it.
  final String? gameId;
  final List<String> seated, seatNames;
  final int seed;

  /// Moves: ints as in Firestore; chess moves are UCI strings.
  final List<Object> log;
  final bool over;
  final String? result, reason;

  /// When this phone got the last move (its own clock).
  final DateTime? updatedAt;

  bool get running => gameId != null && !over;

  Map<String, Object?> toJson() => {
        'game': game,
        'players': players,
        'names': names,
        'max': max,
        'code': code,
        'gameId': gameId,
        'seated': seated,
        'seatNames': seatNames,
        'seed': seed,
        'log': log,
        'over': over,
        'result': result,
        'reason': reason,
      };

  static NearbyState fromJson(Map<String, dynamic> d, DateTime at) => NearbyState(
        game: d['game'] as String,
        players: [for (final p in d['players'] as List) '$p'],
        names: [for (final p in d['names'] as List) '$p'],
        max: d['max'] as int,
        code: d['code'] as String,
        gameId: d['gameId'] as String?,
        seated: [for (final p in d['seated'] as List) '$p'],
        seatNames: [for (final p in d['seatNames'] as List) '$p'],
        seed: d['seed'] as int,
        log: [for (final v in d['log'] as List) v as Object],
        over: d['over'] as bool,
        result: d['result'] as String?,
        reason: d['reason'] as String?,
        updatedAt: at,
      );

  NearbyState copy({List<String>? players, List<String>? names, List<Object>? log, bool? over, String? result, String? reason, DateTime? updatedAt}) => NearbyState(
        game: game,
        players: players ?? this.players,
        names: names ?? this.names,
        max: max,
        code: code,
        gameId: gameId,
        seated: seated,
        seatNames: seatNames,
        seed: seed,
        log: log ?? this.log,
        over: over ?? this.over,
        result: result ?? this.result,
        reason: reason ?? this.reason,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// A room found on the same Wi-Fi / hotspot.
@immutable
class NearbyRoom {
  const NearbyRoom({required this.host, required this.game, required this.code});
  final InternetAddress host;
  final String game, code;
}

enum NearbyLink {
  /// Not in a room.
  none,
  ok,

  /// Connection lost, trying again.
  lost,

  /// The host closed the room.
  closed,
}

/// Multiplayer without internet: phones on the same Wi-Fi or on one phone's
/// hotspot talk directly to each other. One phone (the host) keeps the game
/// and checks every move; the others connect to it over TCP.
///
/// The games themselves do not know about it: their ids start with `near_`
/// and [LudoOnline] / [OnlineService] send those here instead of Firestore.
class NearbyPlay {
  NearbyPlay._() : _id = null;

  @visibleForTesting
  NearbyPlay.test(String id, {this.port = defaultPort}) : _id = id;

  static final NearbyPlay I = NearbyPlay._();

  /// Raise it when phones with different app versions cannot play together.
  static const protocol = 1;
  static const defaultPort = 47832;

  /// A silent player's turn may be played by others after this long.
  static const turnTime = Duration(seconds: 30);
  static const _maxLine = 64 * 1024;

  int port = defaultPort;
  final String? _id;

  static bool owns(String gameId) => gameId.startsWith('near_');

  /// My player id in [gameId], nearby or online.
  static String? meIn(String gameId) => owns(gameId) ? I.uid : OnlineService.I.uid;

  /// This phone's id in nearby rooms.
  late final String uid = _id ?? _storedId();

  static String _storedId() {
    var id = Storage.getString('near.id') ?? '';
    if (id.isEmpty) {
      final r = math.Random.secure();
      id = 'n${List.generate(12, (_) => r.nextInt(36).toRadixString(36)).join()}';
      Storage.setString('near.id', id);
    }
    return id;
  }

  final ValueNotifier<NearbyState?> state = ValueNotifier(null);
  final ValueNotifier<NearbyLink> link = ValueNotifier(NearbyLink.none);

  bool get isHost => _server != null;

  static String cleanName(String n) {
    final s = n.replaceAll(RegExp(r'[\x00-\x1f]'), ' ').trim();
    final r = s.runes;
    return s.isEmpty ? 'Player' : (r.length > 16 ? String.fromCharCodes(r.take(16)) : s);
  }

  // ------------------------------------------------------------------ host

  ServerSocket? _server;
  final Map<Socket, String?> _peers = {};
  Timer? _ping;

  /// Opens a room on this phone.
  Future<void> host({required String game, required String name, required int max}) async {
    await leave();
    _server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    port = _server!.port;
    _server!.listen(_onPeer, onError: (Object e) => debugPrint('nearby server: $e'));
    _set(NearbyState(game: game, players: [uid], names: [cleanName(name)], max: max, code: '${1000 + math.Random.secure().nextInt(9000)}', updatedAt: DateTime.now()));
    link.value = NearbyLink.ok;
    _ping = Timer.periodic(const Duration(seconds: 4), (_) {
      for (final p in [..._peers.keys]) {
        _write(p, const {'t': 'ping'});
      }
    });
  }

  void _onPeer(Socket s) {
    if (_peers.length >= 24) return s.destroy();
    _peers[s] = null;
    // Somebody who says nothing is not one of ours.
    Timer(const Duration(seconds: 8), () {
      if (_peers.containsKey(s) && _peers[s] == null) _drop(s);
    });
    _lines(s, (m) => _fromPeer(s, m), () => _drop(s));
  }

  void _drop(Socket s) {
    final id = _peers.remove(s);
    s.destroy();
    final st = state.value;
    if (id == null || st == null || _peers.containsValue(id)) return;
    // Before the start the place is free again; during a game it is kept,
    // the phone can come back.
    if (!st.running) _removePlayer(id);
  }

  void _removePlayer(String id) {
    final st = state.value!;
    final i = st.players.indexOf(id);
    if (i <= 0) return;
    _share(st.copy(players: [...st.players]..removeAt(i), names: [...st.names]..removeAt(i)));
  }

  void _fromPeer(Socket s, Map<String, dynamic> m) {
    final st = state.value;
    if (st == null) return _drop(s);
    switch (m['t']) {
      case 'who':
        // Only a phone that knows the code learns that there is a room.
        _write(s, {'t': 'room', 'game': m['code'] == st.code ? st.game : null});
      case 'join':
        final id = '${m['id']}', name = cleanName('${m['name']}');
        String? no;
        if (m['v'] != protocol) {
          no = 'near.err.version';
        } else if (m['code'] != st.code || id.length < 2 || id.length > 40 || id == uid) {
          no = 'near.none';
        } else if (!st.players.contains(id)) {
          if (st.running) no = 'ludo.err.started';
          if (st.players.length >= st.max) no = 'ludo.err.full';
        }
        if (no != null) return _write(s, {'t': 'no', 'why': no});
        _peers[s] = id;
        if (st.players.contains(id)) {
          _write(s, {'t': 'state', 's': st.toJson()});
        } else {
          _share(st.copy(players: [...st.players, id], names: [...st.names, name]));
        }
      case 'act':
        final from = _peers[s];
        if (from == null) return;
        final ok = _accept(from, '${m['g']}', m['len'], m['v'], over: m['over'] == true, result: m['result'] as String?, reason: m['reason'] as String?);
        _write(s, {'t': 'ack', 'n': m['n'], 'ok': ok});
      case 'leave':
        final id = _peers.remove(s);
        s.destroy();
        if (id != null && !st.running) _removePlayer(id);
    }
  }

  /// Seat that made the move [v] (null: not a valid move).
  int? _seatOf(NearbyState st, Object v) {
    if (st.game == 'chess') return v is String && v.length <= 5 ? st.log.length % 2 : null;
    if (v is! int || v < 0) return null;
    if (st.game == 'business') return v ~/ 1000;
    return v >= 100 ? v - 100 : v ~/ 10;
  }

  /// The same checks the Firestore rules do for online games.
  bool _accept(String from, String gameId, Object? len, Object? v, {bool over = false, String? result, String? reason}) {
    final st = state.value;
    if (st == null || !st.running || st.gameId != gameId || !st.seated.contains(from) || len != st.log.length) return false;
    if (v == null) {
      // Chess only: give up / the other one left.
      if (st.game != 'chess' || !over || result == null) return false;
      _share(st.copy(over: true, result: result, reason: reason, updatedAt: DateTime.now()));
      return true;
    }
    final seat = _seatOf(st, v);
    if (seat == null || seat >= st.seated.length) return false;
    if (st.seated[seat] != from && (st.game == 'chess' || DateTime.now().difference(st.updatedAt!) < turnTime)) return false;
    _share(st.copy(log: [...st.log, v], over: over, result: result, reason: reason, updatedAt: DateTime.now()));
    return true;
  }

  /// Starts (or restarts) the game with everybody in the room.
  void start({math.Random? random}) {
    var st = state.value;
    if (!isHost || st == null) return;
    _freePlaces();
    st = state.value!;
    if (st.players.length < 2) return;
    final r = random ?? math.Random();
    // Someone else begins each time.
    final order = [for (var i = 0; i < st.players.length; i++) i]..shuffle(r);
    _share(NearbyState(
      game: st.game,
      players: st.players,
      names: st.names,
      max: st.max,
      code: st.code,
      gameId: 'near_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${r.nextInt(1296).toRadixString(36)}',
      seated: [for (final i in order) st.players[i]],
      seatNames: [for (final i in order) st.names[i]],
      seed: r.nextInt(1 << 30) + 1,
      updatedAt: DateTime.now(),
    ));
  }

  /// Ends a running game for everybody and frees the places of those who left.
  void stopGame() {
    final st = state.value;
    if (!isHost || st == null || !st.running) return;
    _share(st.copy(over: true, reason: 'stopped'));
    _freePlaces();
  }

  /// Between games: players whose phones are gone leave the room.
  void _freePlaces() {
    final st = state.value;
    if (st == null || st.running) return;
    for (final id in st.players.skip(1).toList()) {
      if (!_peers.containsValue(id)) _removePlayer(id);
    }
  }

  void _share(NearbyState st) {
    _set(st);
    for (final e in [..._peers.entries]) {
      if (e.value != null) _write(e.key, {'t': 'state', 's': st.toJson()});
    }
  }

  // ----------------------------------------------------------------- guest

  Socket? _sock;
  InternetAddress? _hostAt;
  String _myName = '', _code = '';
  Timer? _retry;
  DateTime _heard = DateTime(0);
  DateTime _lostAt = DateTime(0);
  int _req = 0, _session = 0;
  final Map<int, Completer<bool>> _acks = {};

  /// Joins [room]. Returns an error key or null.
  Future<String?> join(NearbyRoom room, String name) async {
    await leave();
    _hostAt = room.host;
    _code = room.code;
    _myName = cleanName(name);
    final err = await _connect(_session);
    if (err != null) {
      await leave();
      return err;
    }
    _ping = Timer.periodic(const Duration(seconds: 2), (_) {
      if (link.value == NearbyLink.ok && DateTime.now().difference(_heard) > const Duration(seconds: 11)) _lost();
    });
    return null;
  }

  Future<String?> _connect(int session) async {
    final first = Completer<String?>();
    try {
      final s = await Socket.connect(_hostAt!, port, timeout: const Duration(seconds: 4));
      if (session != _session) {
        s.destroy();
        return 'online.err.network';
      }
      _sock = s;
      _lines(s, (m) {
        if (_sock != s) return;
        _heard = DateTime.now();
        switch (m['t']) {
          case 'state':
            final old = state.value;
            final raw = m['s'] as Map<String, dynamic>;
            // Someone joining does not restart the clock of the move.
            final same = old != null && old.gameId == raw['gameId'] && old.log.length == (raw['log'] as List).length;
            _set(NearbyState.fromJson(raw, same ? old.updatedAt! : DateTime.now()));
            link.value = NearbyLink.ok;
            if (!first.isCompleted) first.complete(null);
          case 'no':
            if (!first.isCompleted) first.complete('${m['why']}');
          case 'ack':
            _acks.remove(m['n'])?.complete(m['ok'] == true);
          case 'bye':
            _closed();
        }
      }, () {
        if (!first.isCompleted) first.complete('online.err.network');
        if (_sock == s) _lost();
      });
      _write(s, {'t': 'join', 'v': protocol, 'id': uid, 'code': _code, 'name': _myName});
      return await first.future.timeout(const Duration(seconds: 5), onTimeout: () => 'online.err.network');
    } catch (e) {
      debugPrint('nearby connect: $e');
      return 'online.err.network';
    }
  }

  void _lost() {
    _sock?.destroy();
    _sock = null;
    _failAcks();
    if (state.value == null || link.value == NearbyLink.closed) return;
    if (link.value != NearbyLink.lost) _lostAt = DateTime.now();
    link.value = NearbyLink.lost;
    final session = _session;
    _retry?.cancel();
    _retry = Timer(const Duration(milliseconds: 1500), () async {
      if (session != _session) return;
      final err = await _connect(session);
      if (session != _session || link.value == NearbyLink.closed) return;
      if (err == null) return;
      // Our place is gone, or the host has been away for too long.
      if (err != 'online.err.network' || DateTime.now().difference(_lostAt) > const Duration(minutes: 3)) return _closed();
      _lost();
    });
  }

  void _closed() {
    _retry?.cancel();
    _sock?.destroy();
    _sock = null;
    _failAcks();
    link.value = NearbyLink.closed;
  }

  void _failAcks() {
    for (final c in _acks.values) {
      c.complete(false);
    }
    _acks.clear();
  }

  // ------------------------------------------------------------------ both

  /// Adds a move to the game if its log is still [len] long. [value] null
  /// ends a chess game without a move.
  Future<bool> act(String gameId, int len, Object? value, {bool over = false, String? result, String? reason}) async {
    if (isHost) return _accept(uid, gameId, len, value, over: over, result: result, reason: reason);
    final s = _sock;
    if (s == null || link.value != NearbyLink.ok) return false;
    final n = ++_req;
    final c = _acks[n] = Completer<bool>();
    _write(s, {'t': 'act', 'n': n, 'g': gameId, 'len': len, 'v': value, 'over': over, 'result': result, 'reason': reason});
    return c.future.timeout(const Duration(seconds: 5), onTimeout: () {
      _acks.remove(n);
      return false;
    });
  }

  /// The game [gameId]: now, and after every change.
  Stream<NearbyState> watch(String gameId) {
    late final StreamController<NearbyState> c;
    void push() {
      final st = state.value;
      if (st != null && st.gameId == gameId) c.add(st);
    }

    c = StreamController<NearbyState>(
      onListen: () {
        state.addListener(push);
        push();
      },
      onCancel: () => state.removeListener(push),
    );
    return c.stream;
  }

  /// Leaves the room; the host closes it for everybody.
  Future<void> leave() async {
    _session++;
    _ping?.cancel();
    _retry?.cancel();
    final server = _server, sock = _sock;
    _server = null;
    _sock = null;
    for (final p in [..._peers.keys]) {
      _write(p, const {'t': 'bye'});
      unawaited(_close(p));
    }
    _peers.clear();
    if (sock != null) {
      _write(sock, const {'t': 'leave'});
      unawaited(_close(sock));
    }
    _failAcks();
    _set(null);
    link.value = NearbyLink.none;
    await server?.close();
  }

  static Future<void> _close(Socket s) async {
    try {
      await s.flush().timeout(const Duration(seconds: 1));
    } catch (_) {}
    s.destroy();
  }

  void _set(NearbyState? st) {
    state.value = st;
    // No "turn on internet" screen in the middle of a game with friends.
    if (_id == null) OfflineGuard.hold = st?.running ?? false;
  }

  static void _write(Socket s, Map<String, Object?> m) {
    try {
      s.write('${jsonEncode(m)}\n');
    } catch (e) {
      debugPrint('nearby write: $e');
    }
  }

  /// Reads one JSON object per line; anything else ends the connection.
  static void _lines(Socket s, void Function(Map<String, dynamic>) onLine, void Function() onEnd) {
    var buf = <int>[];
    var ended = false;
    void end() {
      if (ended) return;
      ended = true;
      onEnd();
    }

    try {
      s.setOption(SocketOption.tcpNoDelay, true);
    } catch (_) {}
    // Errors of writes end up here.
    s.done.then((_) {}, onError: (_) => end());
    s.listen((data) {
      if (ended) return;
      for (final b in data) {
        if (b != 10) {
          buf.add(b);
          continue;
        }
        final line = buf;
        buf = <int>[];
        try {
          onLine(jsonDecode(utf8.decode(line)) as Map<String, dynamic>);
        } catch (e) {
          debugPrint('nearby message: $e');
          return end();
        }
        if (ended) return;
      }
      if (buf.length > _maxLine) end();
    }, onError: (_) => end(), onDone: end, cancelOnError: true);
  }

  // ---------------------------------------------------------------- search

  static const _channel = MethodChannel('masterg/nearby');

  /// With mobile data on, Android sends our connections there because a
  /// hotspot without data has "no internet"; this keeps them on Wi-Fi.
  static Future<void> useWifi(bool on) async {
    try {
      await _channel.invokeMethod<void>('useWifi', on);
    } catch (_) {
      // Tests, iOS: not needed.
    }
  }

  static final _wifi = RegExp(r'^(wlan|swlan|ap|softap|wifi|eth|en|p2p|bridge|rndis)', caseSensitive: false);

  /// My addresses on Wi-Fi / hotspot (never on mobile data).
  static Future<List<InternetAddress>> wifiAddresses() async {
    try {
      return [
        for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4))
          if (_wifi.hasMatch(i.name))
            for (final a in i.addresses)
              if (_private(a.rawAddress)) a,
      ];
    } catch (e) {
      debugPrint('nearby interfaces: $e');
      return const [];
    }
  }

  static bool _private(List<int> a) => a[0] == 192 && a[1] == 168 || a[0] == 10 || a[0] == 172 && a[1] >= 16 && a[1] < 32;

  /// Asks the phones on my own Wi-Fi network for the room with [code].
  Future<NearbyRoom?> find(List<InternetAddress> mine, String code) async {
    final todo = <String>{
      for (final a in mine)
        for (var i = 1; i < 255; i++) '${a.rawAddress.take(3).join('.')}.$i',
    }.toList();
    NearbyRoom? found;
    var next = 0;
    Future<void> worker() async {
      while (found == null && next < todo.length) {
        final r = await ask(InternetAddress(todo[next++]), code);
        if (r != null) found = r;
      }
    }

    await Future.wait([for (var i = 0; i < 64; i++) worker()]);
    return found;
  }

  /// The room with [code] at [a], or null.
  Future<NearbyRoom?> ask(InternetAddress a, String code) async {
    Socket? s;
    try {
      s = await Socket.connect(a, port, timeout: const Duration(milliseconds: 900));
      final c = Completer<NearbyRoom?>();
      _lines(s, (m) {
        if (m['t'] != 'room' || c.isCompleted) return;
        final game = m['game'];
        c.complete(game is String ? NearbyRoom(host: a, game: game, code: code) : null);
      }, () {
        if (!c.isCompleted) c.complete(null);
      });
      _write(s, {'t': 'who', 'code': code});
      return await c.future.timeout(const Duration(seconds: 2), onTimeout: () => null);
    } catch (_) {
      return null;
    } finally {
      s?.destroy();
    }
  }
}

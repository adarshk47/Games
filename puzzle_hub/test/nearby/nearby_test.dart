import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/ads/offline_guard.dart';
import 'package:puzzle_hub/core/cloud/nearby_service.dart';
import 'package:puzzle_hub/core/cloud/online_service.dart';
import 'package:puzzle_hub/core/i18n/i18n.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:puzzle_hub/games/ludo/online/ludo_online_service.dart';
import 'package:puzzle_hub/games/nearby/nearby_screen.dart';
import 'package:puzzle_hub/games/raja_mantri/logic/raja_mantri_logic.dart';
import 'package:puzzle_hub/games/raja_mantri/raja_mantri_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _lo = InternetAddress.loopbackIPv4;

Future<void> _until(bool Function() ok, [String what = '']) async {
  final end = DateTime.now().add(const Duration(seconds: 10));
  while (!ok()) {
    if (DateTime.now().isAfter(end)) fail('timeout: $what');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

Future<NearbyPlay> _guest(NearbyPlay host, String id) async {
  final g = NearbyPlay.test(id, port: host.port);
  final st = host.state.value!;
  expect(await g.join(NearbyRoom(host: _lo, game: st.game, code: st.code), id), isNull);
  return g;
}

/// A move that is allowed now (any round, any seat).
int _move(RmGame g, math.Random r) {
  if (g.phase == RmPhase.pick) {
    final free = [for (var i = 0; i < 4; i++) if (!g.chitOf.contains(i)) i];
    return RmGame.pickMove(g.picker!, free[r.nextInt(free.length)]);
  }
  if (g.phase == RmPhase.face) return RmGame.faceMove(g.waiting[r.nextInt(g.waiting.length)], RmFace.values[r.nextInt(3)]);
  if (g.phase == RmPhase.guess && !g.isBot(g.mantri)) return g.accuseMove(g.mantri, g.suspects[r.nextInt(2)]);
  return RmGame.nextCode;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
    Storage.userPrefix = '';
    I18n.lang.value = AppLang.en;
  });

  test('Raja Mantri online: a replay of the moves is the same game on every phone', () {
    for (var seed = 1; seed < 60; seed++) {
      for (var n = 2; n <= 4; n++) {
        final r = math.Random(seed);
        final g = RmGame.replay(players: n, seed: seed, log: const [], rounds: 5);
        final log = <int>[];
        while (g.phase != RmPhase.over) {
          final v = _move(g, r);
          expect(v, inInclusiveRange(0, n * 10 - 1));
          expect(g.act(v), isTrue, reason: '$v in ${g.phase}');
          log.add(v);
          final copy = RmGame.replay(players: n, seed: seed, log: log, rounds: 5);
          // The other phone may see a computer Mantri a moment later.
          copy.botGuess();
          final mine = RmGame.replay(players: n, seed: seed, log: log, rounds: 5)..botGuess();
          expect((copy.scores, copy.phase, copy.faces).toString(), (mine.scores, mine.phase, mine.faces).toString());
        }
        expect(g.scores.reduce((a, b) => a + b), 2300 * 5);
        expect(RmGame.replay(players: n, seed: seed, log: log, rounds: 5).scores, g.scores);
      }
    }
  });

  test('Raja Mantri online: nobody moves for another seat or twice', () {
    final g = RmGame.replay(players: 3, seed: 4, log: const []);
    final s = g.picker!;
    expect(g.act(RmGame.pickMove((s + 1) % 3, 0)), isFalse);
    expect(g.act(30), isFalse);
    expect(g.act(-1), isFalse);
    expect(g.act(s * 10 + RmGame.nextCode), isFalse);
    expect(g.act(RmGame.pickMove(s, 0)), isTrue);
  });

  test('room: wrong code, joining, full room, start, leaving', () async {
    final host = NearbyPlay.test('host', port: 0);
    await host.host(game: 'ludo', name: ' Asha\n', max: 3);
    final code = host.state.value!.code;
    expect(code, matches(r'^\d{4}$'));
    expect(host.state.value!.names, ['Asha']);
    final probe = NearbyPlay.test('probe', port: host.port);
    final wrong = code == '1234' ? '4321' : '1234';
    expect(await probe.ask(_lo, wrong), isNull);
    expect((await probe.ask(_lo, code))!.game, 'ludo');
    expect((await probe.find([_lo], code))!.code, code);
    expect(await probe.join(NearbyRoom(host: _lo, game: 'ludo', code: wrong), 'x'), 'near.none');
    final a = await _guest(host, 'aa'), b = await _guest(host, 'bb');
    await _until(() => a.state.value!.players.length == 3);
    expect(await probe.join(NearbyRoom(host: _lo, game: 'ludo', code: code), 'x'), 'ludo.err.full');
    await b.leave();
    await _until(() => a.state.value!.players.length == 2);
    host.start(random: math.Random(1));
    await _until(() => a.state.value!.running);
    expect(a.state.value!.seated, host.state.value!.seated);
    expect(a.state.value!.seed, host.state.value!.seed);
    expect(await probe.join(NearbyRoom(host: _lo, game: 'ludo', code: code), 'x'), 'ludo.err.started');
    await host.leave();
    await _until(() => a.link.value == NearbyLink.closed);
    await a.leave();
  });

  test('moves: only the right seat, only once, everybody sees them', () async {
    final host = NearbyPlay.test('host', port: 0);
    await host.host(game: 'ludo', name: 'H', max: 4);
    final a = await _guest(host, 'aa');
    host.start(random: math.Random(1));
    await _until(() => a.state.value!.running);
    final st = host.state.value!;
    final id = st.gameId!;
    final hs = st.seated.indexOf('host'), as = st.seated.indexOf('aa');
    expect(await a.act(id, 0, hs * 10 + 1), isFalse, reason: 'not my seat');
    expect(await a.act(id, 0, 35), isFalse, reason: 'no such seat');
    expect(await a.act('near_other', 0, as * 10), isFalse);
    expect(await host.act(id, 0, hs * 10 + 1), isTrue);
    expect(await a.act(id, 0, as * 10 + 2), isFalse, reason: 'old position');
    await _until(() => a.state.value!.log.length == 1);
    expect(await a.act(id, 1, as * 10 + 2), isTrue);
    expect(host.state.value!.log, [hs * 10 + 1, as * 10 + 2]);
    host.stopGame();
    await _until(() => a.state.value!.over);
    expect(await a.act(id, 2, as * 10), isFalse);
    await a.leave();
    await host.leave();
  });

  test('a phone that lost the connection comes back to its seat', () async {
    final host = NearbyPlay.test('host', port: 0);
    await host.host(game: 'snakes', name: 'H', max: 4);
    // A phone that joins and drops without saying goodbye.
    final st = host.state.value!;
    final raw = await Socket.connect(_lo, host.port);
    raw.listen((_) {}, onError: (_) {});
    raw.write('${jsonEncode({'t': 'join', 'v': NearbyPlay.protocol, 'id': 'aa', 'code': st.code, 'name': 'A'})}\n');
    await _until(() => host.state.value!.players.length == 2);
    host.start();
    raw.destroy();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(host.state.value!.players.length, 2, reason: 'the seat is kept during the game');
    final a = await _guest(host, 'aa');
    expect(a.state.value!.gameId, host.state.value!.gameId);
    host.stopGame();
    await a.leave();
    await host.leave();
  });

  test('garbage does not disturb the room', () async {
    final host = NearbyPlay.test('host', port: 0);
    await host.host(game: 'ludo', name: 'H', max: 4);
    for (final bad in ['hello\n', '[1]\n', '{"t":"act","len":"x"}\n', '{"t":"join","v":1,"id":5}\n', '{"t":"act","g":1,"v":{}}\n', 'x' * 200000]) {
      final s = await Socket.connect(_lo, host.port);
      s.listen((_) {}, onError: (_) {});
      unawaited(s.done.then((_) {}, onError: (_) {}));
      s.write(bad);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      s.destroy();
    }
    expect(host.state.value!.players, ['host']);
    final a = await _guest(host, 'aa');
    expect(host.state.value!.players.length, 2);
    await a.leave();
    await host.leave();
  });

  test('chess: moves, giving up; the game services use the nearby room', () async {
    final host = NearbyPlay.I..port = 0;
    await host.host(game: 'chess', name: 'H', max: 2);
    final a = await _guest(host, 'aa');
    expect(OfflineGuard.hold, isFalse);
    host.start();
    expect(OfflineGuard.hold, isTrue);
    await _until(() => a.state.value!.running);
    final id = host.state.value!.gameId!;
    expect(NearbyPlay.meIn(id), host.uid);
    var g = (await OnlineService.I.watchGame(id).first)!;
    expect(g.white, host.state.value!.seated[0]);
    if (g.white == host.uid) {
      expect(await OnlineService.I.sendMove(g, 'e2e4'), isTrue);
    } else {
      expect(await OnlineService.I.sendMove(g, 'e2e4'), isFalse);
      expect(await a.act(id, 0, 'e2e4'), isTrue);
    }
    g = (await OnlineService.I.watchGame(id).first)!;
    expect(g.moves, ['e2e4']);
    await OnlineService.I.end(g, '0-1', 'resign');
    await _until(() => a.state.value!.over);
    expect(a.state.value!.result, '0-1');
    expect(OfflineGuard.hold, isFalse);
    await a.leave();
    await host.leave();
  });

  testWidgets('a whole Raja Mantri game between two phones', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    RajaMantriPlayScreen.botDelay = const Duration(milliseconds: 20);
    final host = NearbyPlay.I..port = 0;
    late NearbyPlay a;
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 60));
    }

    await tester.runAsync(() async {
      await host.host(game: 'raja_mantri', name: 'H', max: 4);
      a = await _guest(host, 'aa');
      host.start(random: math.Random(3));
      await _until(() => a.state.value!.running);
    });
    final id = host.state.value!.gameId!;
    await tester.pumpWidget(MaterialApp(home: RajaMantriPlayScreen.online(gameId: id)));
    await settle();
    await tester.pump(const Duration(seconds: 1));
    final me = host.state.value!.seated.indexOf(host.uid), other = 1 - me;
    final r = math.Random(5);
    final seen = <RmPhase>{};
    for (var i = 0; i < 400 && !host.state.value!.over; i++) {
      final log = [for (final v in host.state.value!.log) v as int];
      final g = RmGame.replay(players: 2, seed: host.state.value!.seed, log: log)..botGuess();
      if (g.phase == RmPhase.result) {
        seen.add(g.phase);
        for (var k = 0; k < 10 && find.byKey(const ValueKey('rm_next')).evaluate().isEmpty; k++) {
          await settle();
        }
        await tester.pump(const Duration(milliseconds: 600));
        await tester.tap(find.byKey(const ValueKey('rm_next')));
      } else if (g.waiting.contains(me)) {
        seen.add(g.phase);
        final key = switch (g.phase) {
          RmPhase.pick => 'rm_chit_${[0, 1, 2, 3].firstWhere((c) => !g.chitOf.contains(c))}',
          RmPhase.face => 'rm_face_${RmFace.values[r.nextInt(3)].name}',
          _ => 'rm_seat_${g.suspects[r.nextInt(2)]}',
        };
        await tester.pump(const Duration(milliseconds: 600));
        await tester.tap(find.byKey(ValueKey(key)));
      } else {
        expect(g.waiting, [other]);
        final v = switch (g.phase) {
          RmPhase.pick => RmGame.pickMove(other, [0, 1, 2, 3].firstWhere((c) => !g.chitOf.contains(c))),
          RmPhase.face => RmGame.faceMove(other, RmFace.calm),
          _ => g.accuseMove(other, g.suspects[r.nextInt(2)]),
        };
        await tester.runAsync(() => a.act(id, log.length, v));
      }
      await settle();
      expect(tester.takeException(), isNull);
    }
    expect(host.state.value!.over, isTrue);
    expect(seen, containsAll([RmPhase.pick, RmPhase.face, RmPhase.guess, RmPhase.result]));
    await settle();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('rm_winner')), findsOneWidget);
    expect(find.byKey(const ValueKey('rm_again')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await a.leave();
      await host.leave();
    });
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('screen: make a room, a friend joins with the code, start, stop', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final host = NearbyPlay.I..port = 0;
    Future<void> settle() async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await tester.pumpWidget(MaterialApp(home: NearbyScreen(game: 'ludo', play: host, addresses: () async => [_lo])));
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byKey(const ValueKey('near_name')), 'Asha');
    await tester.ensureVisible(find.byKey(const ValueKey('near_make')));
    await tester.pump();
    await tester.runAsync(() => tester.tap(find.byKey(const ValueKey('near_make'))));
    await settle();
    expect(find.byKey(const ValueKey('near_error')), findsNothing);
    expect(find.text(host.state.value!.code), findsOneWidget);
    expect(find.byKey(const ValueKey('near_start')), findsNothing);
    late NearbyPlay a;
    await tester.runAsync(() async => a = await _guest(host, 'Binod'));
    await settle();
    expect(find.text('Binod'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('near_start')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('near_start')));
    await settle();
    expect(a.state.value!.running, isTrue);
    expect(tester.takeException(), isNull);
    // Back asks first; the host ends the game for everybody.
    await tester.binding.handlePopRoute();
    await settle();
    expect(find.text(tr('near.leave_q')), findsOneWidget);
    await tester.tap(find.text(tr('ludo.leave')));
    await settle();
    await settle();
    expect(a.state.value!.over, isTrue);
    expect(find.byKey(const ValueKey('near_start')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await settle();
    expect(a.link.value, NearbyLink.closed);
    await tester.runAsync(a.leave);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('screen fits in every language with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final l in AppLang.values) {
      I18n.lang.value = l;
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(l),
        builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.3)), child: w!),
        home: NearbyScreen(game: 'raja_mantri', play: NearbyPlay.test('x')),
      ));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: l.name);
      expect(tr('near.step1'), isNot('near.step1'));
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('a nearby game looks like an online one to the screens', () async {
    final host = NearbyPlay.I..port = 0;
    await host.host(game: 'business', name: 'H', max: 4);
    final a = await _guest(host, 'aa');
    host.start();
    final id = host.state.value!.gameId!;
    final s = host.state.value!.seated.indexOf(host.uid);
    expect(await LudoOnline.I.actRaw(id, 0, s * 1000 + 5), isTrue);
    final g = (await LudoOnline.I.watch(id).first)!;
    expect(g.log, [s * 1000 + 5]);
    expect((g.game, g.players.length, g.over), ('business', 2, false));
    await a.leave();
    await host.leave();
  });
}

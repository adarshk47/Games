// Records the real app, frame by frame, for the promo video.
//
// Skipped by default; see tools/promo/make_promo.py. Windows only (fonts).
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/cloud/nearby_service.dart';
import 'package:puzzle_hub/core/i18n/i18n.dart';
import 'package:puzzle_hub/core/rewards.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:puzzle_hub/core/ui/app_layout.dart';
import 'package:puzzle_hub/core/ui/app_theme.dart';
import 'package:puzzle_hub/core/ui/ui.dart';
import 'package:puzzle_hub/games/block_puzzle/block_puzzle_screen.dart';
import 'package:puzzle_hub/games/block_puzzle/logic/block_logic.dart';
import 'package:puzzle_hub/games/brain_age/brain_age_screen.dart';
import 'package:puzzle_hub/games/brain_age/brain_tests.dart';
import 'package:puzzle_hub/games/brain_age/logic/brain_age_logic.dart';
import 'package:puzzle_hub/games/business/business_screen.dart';
import 'package:puzzle_hub/games/four_row/four_row_screen.dart';
import 'package:puzzle_hub/games/ludo/ludo_board.dart';
import 'package:puzzle_hub/games/ludo/ludo_screen.dart';
import 'package:puzzle_hub/games/nearby/nearby_screen.dart';
import 'package:puzzle_hub/games/nonogram/logic/nonogram_logic.dart';
import 'package:puzzle_hub/games/nonogram/nonogram_screen.dart';
import 'package:puzzle_hub/games/raja_mantri/logic/raja_mantri_logic.dart';
import 'package:puzzle_hub/games/raja_mantri/raja_mantri_screen.dart';
import 'package:puzzle_hub/games/solitaire/solitaire_screen.dart';
import 'package:puzzle_hub/games/water_pipes/logic/water_pipes_logic.dart';
import 'package:puzzle_hub/games/water_pipes/water_pipes_screen.dart';
import 'package:puzzle_hub/home/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out = String.fromEnvironment('PROMO');
const _only = String.fromEnvironment('SCENE');

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await l.load();
}

Finder _k(String k) => find.byKey(ValueKey(k));

class _Rec {
  _Rec(this.t, this.id, double secs) : total = (secs * 30).ceil() + 2 {
    final d = Directory('$_out/frames/$id');
    if (d.existsSync()) d.deleteSync(recursive: true);
    d.createSync(recursive: true);
  }
  final WidgetTester t;
  final String id;
  final int total;
  int n = 0;
  final _boundary = GlobalKey();
  final finger = ValueNotifier<(Offset, bool)?>(null);

  Widget wrap(Widget w) => RepaintBoundary(
        key: _boundary,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: [
            MaterialApp(
              key: UniqueKey(),
              debugShowCheckedModeBanner: false,
              theme: ThemeData(fontFamily: 'Roboto', fontFamilyFallback: const ['Deva', 'Emoji'], brightness: Brightness.dark),
              home: w,
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder(
                  valueListenable: finger,
                  builder: (_, v, _) => v == null
                      ? const SizedBox()
                      : Stack(children: [
                          Positioned(
                            left: v.$1.dx - 24,
                            top: v.$1.dy - 24,
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: v.$2 ? 0.55 : 0.28),
                                border: Border.all(color: Colors.white, width: 2.5),
                              ),
                            ),
                          ),
                        ]),
                ),
              ),
            ),
          ]),
        ),
      );

  Future<void> show(Widget w, {int settle = 12}) async {
    await t.pumpWidget(wrap(w));
    for (var i = 0; i < settle; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  bool get full => n >= total;

  Future<void> frames(int count) async {
    for (var i = 0; i < count && !full; i++) {
      await t.pump(const Duration(microseconds: 33333));
      n++;
      await t.runAsync(() async {
        final b = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/frames/$id/${n.toString().padLeft(4, '0')}.png').writeAsBytesSync(d!.buffer.asUint8List());
        img.dispose();
      });
    }
  }

  /// Moves the finger to [to], taps, and waits [after] frames.
  Future<void> tapAt(Offset to, {int travel = 6, int after = 6}) async {
    final from = finger.value?.$1 ?? to + const Offset(40, 80);
    for (var i = 1; i <= travel && !full; i++) {
      finger.value = (Offset.lerp(from, to, Curves.easeInOut.transform(i / travel))!, false);
      await frames(1);
    }
    if (full) return;
    finger.value = (to, true);
    await t.tapAt(to);
    await frames(3);
    finger.value = (to, false);
    await frames(after);
  }

  Future<void> tap(Finder f, {int travel = 6, int after = 6}) => tapAt(t.getCenter(f), travel: travel, after: after);

  Future<void> rest() => frames(total - n);
}

void main() {
  testWidgets('record promo scenes', (t) async {
    await t.runAsync(() async {
      const m = 'D:/flutter/bin/cache/artifacts/material_fonts';
      await _font('Roboto', ['$m/roboto-regular.ttf', '$m/roboto-medium.ttf', '$m/roboto-bold.ttf', '$m/roboto-black.ttf']);
      await _font('MaterialIcons', ['$m/materialicons-regular.otf']);
      await _font('Deva', ['C:/Windows/Fonts/Nirmala.ttc']);
      await _font('Emoji', ['C:/Windows/Fonts/seguiemj.ttf']);
    });
    final secs = (jsonDecode(File('$_out/durations.json').readAsStringSync()) as Map).cast<String, num>();
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
    Storage.userPrefix = '';
    await AppThemeController.init();
    AppLayoutController.current.value = AppLayout.mountain;
    Rewards.reload();
    I18n.lang.value = const String.fromEnvironment('PROMO_LANG') == 'en' ? AppLang.en : AppLang.hi;
    await BrainStore.setGroup(AgeGroup.a21);
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    Future<void> scene(String id, Future<void> Function(_Rec r) body) async {
      if (_only.isNotEmpty && !_only.split(',').contains(id)) return;
      if (!secs.containsKey(id)) return; // not in this video
      final r = _Rec(t, id, secs[id]!.toDouble());
      await body(r);
      await r.rest();
      // ignore: avoid_print
      print('SCENE $id ${r.n} frames, error: ${t.takeException()}');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    }

    await scene('home', (r) async {
      await r.show(const HomeScreen(), settle: 20);
      t.state<NavigatorState>(find.byType(Navigator).first).popUntil((x) => x.isFirst);
      await t.pump(const Duration(milliseconds: 500));
      await r.frames(30);
      final list = t.state<ScrollableState>(find.byType(Scrollable).first);
      for (var i = 0; i < 60 && !r.full; i++) {
        list.position.jumpTo(math.min(list.position.maxScrollExtent, 520 * Curves.easeInOut.transform(i / 59)));
        await r.frames(1);
      }
    });

    await scene('raja', (r) async {
      RajaMantriPlayScreen.botDelay = const Duration(days: 1);
      late RmGame g;
      for (var s = 0;; s++) {
        g = RmGame(rng: math.Random(s));
        for (var i = 0; i < 3; i++) {
          g.pick(0);
          if (g.phase == RmPhase.face) g.showFace(RmFace.calm);
          g.accuse(g.suspects.first);
          g.next();
        }
        if (g.chits[1] == RmRole.mantri) break;
      }
      await r.show(RajaMantriPlayScreen(game: g));
      await r.frames(34);
      await r.tap(_k('rm_chit_1'), travel: 12, after: 62);
      await r.tap(_k('rm_seat_${g.seatOf(RmRole.chor)}'), travel: 16, after: 50);
    });

    await scene('ludo', (r) async {
      LudoPlayScreen.botDelay = const Duration(milliseconds: 10);
      await r.show(const LudoPlayScreen(setup: LudoSetup(mode: LudoMode.cpu, players: 4, level: 1, quick: true, seed: 7)));
      Finder glow() => find.byWidgetPredicate((w) => w is LudoToken && w.glow);
      bool roll() => find.byWidgetPredicate((w) => w is LudoDice && w.enabled).evaluate().isNotEmpty;
      // Off camera: a few rounds, so tokens are out on the board.
      for (var i = 0, mine = 0; i < 1500 && mine < 14; i++) {
        await t.pump(const Duration(milliseconds: 40));
        if (roll()) {
          await t.tap(_k('ludo_dice'));
          mine++;
        } else if (glow().evaluate().isNotEmpty) {
          await t.tap(glow().first, warnIfMissed: false);
        }
      }
      LudoPlayScreen.botDelay = const Duration(milliseconds: 380);
      while (!roll() && !r.full) {
        await t.pump(const Duration(milliseconds: 100));
        if (glow().evaluate().isNotEmpty) await t.tap(glow().first, warnIfMissed: false);
      }
      await r.frames(8);
      while (!r.full) {
        if (roll()) {
          await r.tap(_k('ludo_dice'), travel: 8, after: 20);
        } else if (glow().evaluate().isNotEmpty) {
          await r.tap(glow().last, travel: 8, after: 12);
        } else {
          await r.frames(3);
        }
      }
      LudoPlayScreen.botDelay = const Duration(milliseconds: 650);
    });

    await scene('nearby', (r) async {
      final host = NearbyPlay.test('promo_host', port: 0);
      final guests = <NearbyPlay>[];
      await Storage.setString('near.name', 'Asha');
      Future<void> wait(int n) async {
        for (var i = 0; i < n && !r.full; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
          await r.frames(1);
        }
      }

      Future<void> join(String name) async {
        await t.runAsync(() async {
          final g = NearbyPlay.test(name, port: host.port);
          final st = host.state.value!;
          await g.join(NearbyRoom(host: InternetAddress.loopbackIPv4, game: st.game, code: st.code), name);
          guests.add(g);
        });
      }

      await r.show(NearbyScreen(game: 'ludo', play: host, addresses: () async => [InternetAddress.loopbackIPv4]));
      await r.frames(14);
      await t.ensureVisible(_k('near_make'));
      await t.pump();
      // Finger to the button, then the tap that opens the room.
      final make = t.getCenter(_k('near_make'));
      for (var i = 1; i <= 8; i++) {
        r.finger.value = (Offset.lerp(make + const Offset(60, 120), make, Curves.easeInOut.transform(i / 8))!, i == 8);
        await r.frames(1);
      }
      await t.runAsync(() => t.tap(_k('near_make')));
      r.finger.value = (make, false);
      await wait(22);
      r.finger.value = null;
      await join('Binod');
      await wait(26);
      await join('Chintu');
      await wait(26);
      await join('Deepu');
      // Start at the very end: the game opening is not part of the scene.
      final left = r.total - r.n - 15;
      if (left > 0) await wait(left);
      if (_k('near_start').evaluate().isNotEmpty) {
        await t.ensureVisible(_k('near_start'));
        await t.pump();
        await r.tap(_k('near_start'), travel: 10, after: 1);
      }
      await r.rest();
      await t.runAsync(() async {
        for (final g in guests) {
          await g.leave();
        }
        await host.leave();
      });
    });

    await scene('four', (r) async {
      await r.show(const FourRowScreen());
      await t.tap(_k('fr_friends'));
      await t.pump(const Duration(milliseconds: 600));
      await r.frames(6);
      for (final c in const [3, 4, 2, 4, 1, 5, 0]) {
        await r.tap(_k('fr_col_$c'), travel: 4, after: 5);
      }
    });

    await scene('sol', (r) async {
      await r.show(const SolitaireScreen());
      await t.tap(_k('sol_tier_easy'));
      await t.pump(const Duration(seconds: 1));
      await r.frames(8);
      Finder? top(int c) {
        for (var i = 25; i >= 0; i--) {
          if (_k('sol_col_${c}_$i').evaluate().isNotEmpty) return _k('sol_col_${c}_$i');
        }
        return null;
      }

      for (var i = 0; !r.full && i < 14; i++) {
        if (i.isEven) {
          await r.tap(_k('sol_stock'), travel: 4, after: 5);
        } else if (top(6 - (i ~/ 2) % 7) case final f?) {
          await r.tapAt(t.getTopLeft(f) + const Offset(22, 12), travel: 4, after: 5);
        }
      }
    });

    await scene('nono', (r) async {
      await r.show(const NonogramScreen());
      await t.tap(_k('ng_tier_easy'));
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key! as ValueKey).value}'.endsWith('_1')).first);
      await t.pump(const Duration(milliseconds: 600));
      final p = ngGenerate(NgTier.easy, 1);
      await r.frames(8);
      final box = t.getRect(_k('ng_board'));
      final cell = box.width / p.size;
      final every = ((r.total - 30) / p.filledCount).floor();
      for (var i = 0; i < p.solution.length && !r.full; i++) {
        if (p.solution[i]) await r.tapAt(box.topLeft + Offset((i % p.size + .5) * cell, (i ~/ p.size + .5) * cell), travel: 1, after: math.max(0, every - 4));
      }
    });

    await scene('water', (r) async {
      await r.show(const WaterPipesScreen());
      await t.tap(_k('wp_tier_easy'));
      await t.pump(const Duration(milliseconds: 600));
      await t.tap(find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key! as ValueKey).value}'.endsWith('_1')).first);
      await t.pump(const Duration(milliseconds: 600));
      final lv = wpGenerate(WpTier.easy, 1);
      final taps = [
        for (var i = 0; i < lv.start.length; i++)
          for (var k = 0; k < [0, 1, 2, 3].firstWhere((k) => rotateMask(lv.start[i], k) == lv.solved[i]); k++) i,
      ];
      // Solve all but the last turns off camera, the rest on camera.
      final show = math.min(taps.length, (r.total - 30) ~/ 7);
      for (final i in taps.take(taps.length - show)) {
        await t.tap(_k('wp_tile_$i'));
        await t.pump(const Duration(milliseconds: 300));
      }
      await r.frames(6);
      for (final i in taps.skip(taps.length - show)) {
        await r.tap(_k('wp_tile_$i'), travel: 2, after: 2);
      }
    });

    await scene('biz', (r) async {
      BusinessPlayScreen.botDelay = const Duration(milliseconds: 10);
      await r.show(const BusinessPlayScreen(players: 4, cpu: true, level: 1, world: false, maxRounds: 30, seed: 11));
      for (var i = 0; i < 900; i++) {
        await t.pump(const Duration(milliseconds: 60));
        final ok = find.text(tr('common.ok'));
        final no = find.text(tr('biz.sell_no'));
        if (ok.evaluate().isNotEmpty) {
          await t.tap(ok.first, warnIfMissed: false);
        } else if (no.evaluate().isNotEmpty) {
          await t.tap(no.first, warnIfMissed: false);
        } else if (_k('biz_deals').evaluate().isNotEmpty && _k('biz_news').evaluate().isNotEmpty && _k('biz_pot').evaluate().isNotEmpty) {
          break;
        } else if (_k('biz_buy').evaluate().isNotEmpty) {
          await t.tap(_k('biz_buy'));
        } else if (_k('biz_roll').evaluate().isNotEmpty) {
          await t.tap(_k('biz_roll'));
        }
      }
      BusinessPlayScreen.botDelay = const Duration(milliseconds: 900);
      await r.frames(45);
      await r.tap(_k('biz_deals'), travel: 12, after: 34);
      final buy = find.descendant(of: find.byType(BottomSheet), matching: find.byType(FilledButton));
      if (buy.evaluate().isNotEmpty) await r.tap(buy.first, travel: 12, after: 30);
    });

    await scene('block', (r) async {
      final rnd = math.Random(9);
      // Rows of single gaps and a 2x3 hole; no tray block (2x2) fits well.
      final grid = [
        for (var row = 0; row < 8; row++) [for (var c = 0; c < 8; c++) (row == 0 && c < 4) || (row > 0 && c == row) ? -1 : rnd.nextInt(6)],
      ];
      final g = BlockGame.custom(Tier.medium, grid, rng: math.Random(5));
      final sq = Piece(const [(0, 0), (0, 1), (1, 0), (1, 1)], 2);
      g.tray = [sq, sq, sq];
      g.over = g.isGameOver;
      await Storage.setString('block.medium.save', jsonEncode(g.toJson()));
      await r.show(const BlockPuzzleScreen());
      await t.tap(_k('bp_continue_medium'));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await r.frames(36);
      final box = t.getRect(_k('bp_board'));
      final cell = box.width / 8;
      Offset at(double c) => box.topLeft + Offset((c + .5) * cell, .5 * cell);
      r.finger.value = (at(0), true);
      final p = await t.startGesture(at(0));
      for (var i = 0; i <= 24 && !r.full; i++) {
        final o = at(3 * i / 24);
        await p.moveTo(o);
        r.finger.value = (o, true);
        await r.frames(1);
      }
      await p.up();
      r.finger.value = null;
    });

    await scene('brain', (r) async {
      await r.show(const BrainAgeScreen());
      await r.frames(50);
      final rnd = math.Random(2);
      await r.show(GameScaffold(title: tr('brain.test.arrows'), tint: const Color(0xFFB794FF), body: ArrowsTest(onDone: (_) {}, random: rnd)), settle: 4);
      while (!r.full) {
        await r.frames(10);
        if (r.full) break;
        // The middle arrow of the question decides the answer.
        final q = t.widgetList<Text>(find.byType(Text)).map((x) => x.data ?? '').firstWhere((x) => x.length == 9 && x.contains(RegExp('[←→]')));
        await r.tap(_k(q.split(' ')[2] == '←' ? 'choice_0' : 'choice_1'), travel: 5, after: 4);
      }
    });
    I18n.lang.value = AppLang.en;
  }, skip: _out.isEmpty, timeout: const Timeout(Duration(minutes: 25)));
}

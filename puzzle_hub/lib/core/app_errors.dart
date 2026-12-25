import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'i18n/i18n.dart';
import 'storage.dart';

/// Keeps the app running when something goes wrong: errors are caught, a
/// screen part that fails shows a small friendly note instead of a grey or
/// red box, and the last few errors are kept on this phone only. They leave
/// the phone only inside a "Send feedback" email that the player sends
/// themselves.
class AppErrors {
  AppErrors._();

  static const _key = 'errors.recent';
  static const keep = 5;

  static void install() {
    final old = FlutterError.onError;
    FlutterError.onError = (d) {
      if (kDebugMode) old?.call(d);
      if (!d.silent) record(d.exception, d.stack, where: d.context?.toDescription());
    };
    PlatformDispatcher.instance.onError = (e, s) {
      record(e, s);
      // Handled: the app goes on.
      return true;
    };
    if (kReleaseMode) ErrorWidget.builder = (d) => const FailedPart();
  }

  /// The newest errors first: "date | type: message @ file:line".
  static List<String> recent() {
    try {
      final s = Storage.globalString(_key);
      return s == null ? const [] : [for (final e in jsonDecode(s) as List) '$e'];
    } catch (_) {
      return const [];
    }
  }

  static void record(Object e, StackTrace? s, {String? where}) {
    debugPrint('error: $e');
    try {
      final at = _firstOwnFrame(s);
      var msg = '$e'.replaceAll(RegExp(r'\s+'), ' ');
      if (msg.length > 160) msg = '${msg.substring(0, 160)}…';
      final line = '${DateTime.now().toIso8601String().substring(0, 16)} | ${e.runtimeType}: $msg'
          '${at == null ? '' : ' @ $at'}${where == null ? '' : ' ($where)'}';
      final list = [line, ...recent()].take(keep).toList();
      Storage.setGlobalString(_key, jsonEncode(list));
    } catch (_) {
      // Storage not ready (very early errors): nothing to keep.
    }
  }

  /// "games/ludo/ludo_screen.dart:120" – the first frame in our own code.
  static String? _firstOwnFrame(StackTrace? s) {
    if (s == null) return null;
    final m = RegExp(r'(?:package:puzzle_hub/|/puzzle_hub/(?=lib/|test/))([^ )]+:\d+)').firstMatch('$s');
    return m?.group(1);
  }

  /// Text for the feedback email (empty when nothing went wrong).
  static String forFeedback() {
    final r = recent();
    if (r.isEmpty) return '';
    return '\n\nRecent errors (from this phone):\n${r.map((e) => '- $e').join('\n')}';
  }
}

/// Shown in place of a part of a screen that failed to build.
class FailedPart extends StatelessWidget {
  const FailedPart({super.key});

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.sentiment_dissatisfied_rounded, color: Color(0xFFFFD369), size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  tr('common.part_failed'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFFB8B5D6), fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ]),
          ),
        ),
      );
}

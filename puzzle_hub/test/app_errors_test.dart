import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_hub/core/app_errors.dart';
import 'package:puzzle_hub/core/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
  });

  test('keeps the newest 5 errors, short, with our own file and line', () {
    for (var i = 0; i < 7; i++) {
      try {
        throw StateError('boom $i ${'x' * 300}');
      } catch (e, s) {
        AppErrors.record(e, s);
      }
    }
    final r = AppErrors.recent();
    expect(r.length, 5);
    expect(r.first, contains('StateError: Bad state: boom 6'));
    expect(r.first, contains('@ '));
    expect(r.first.length, lessThan(260));
    expect(r.last, contains('boom 2'));
    expect(AppErrors.forFeedback(), contains('Recent errors'));
  });

  test('nothing in the feedback when all went well', () => expect(AppErrors.forFeedback(), ''));

  testWidgets('a failed part shows a friendly note', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: FailedPart())));
    expect(find.byIcon(Icons.sentiment_dissatisfied_rounded), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}

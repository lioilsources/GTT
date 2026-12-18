import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_kriket/mg_kriket.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  testWidgets('rule cards, a ball and a shot, give up reports aborted', (tester) async {
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const KriketGame().build(
          MinigameContext(cityId: 'sydney', difficulty: 1, seed: 5, locale: 'en'),
          env,
          (r) => result = r,
        ),
      ),
    );
    for (final label in ['Next', 'Next', 'Play']) {
      await tester.tap(find.text(label));
      await tester.pump();
    }
    await tester.pump();
    expect(find.text('Runs 0'), findsOneWidget);
    expect(find.text('Ball 0/18 · Out 0/3'), findsOneWidget);
    // Run-up (1.1 s) and most of the flight, then tap the middle third.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final r = tester.getRect(find.byKey(const ValueKey('kriket-yard')));
    await tester.tapAt(Offset(r.center.dx, r.top + r.height * 0.69));
    await tester.pump();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining(RegExp(r'Ball \d+/18 · Out \d/3')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

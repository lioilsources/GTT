import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_dragonboat/mg_dragonboat.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  testWidgets('rule cards, a stroke on the beat, a missed beat, give up reports aborted', (tester) async {
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    final tm = tuning.minigames.dragonboat;
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const DragonboatGame().build(
          MinigameContext(cityId: 'hongkong', difficulty: 1, seed: 5, locale: 'en'),
          env,
          (r) => result = r,
        ),
      ),
    );
    for (final label in ['Next', 'Next', 'Play']) {
      await tester.tap(find.text(label));
      await tester.pump();
    }
    expect(find.text('Place 1/4'), findsOneWidget);
    // Up to the first beat, then tap it (a tap is a normal stroke).
    await tester.pump();
    for (var ms = 0; ms < tm.leadInMs; ms += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const ValueKey('dragonboat-field')));
    await tester.pump();
    expect(find.textContaining(RegExp(r'^(Perfect!|Good|OK)$')), findsOneWidget);
    // Let the next beat pass without a stroke: a miss.
    for (var i = 0; i < (tm.startGapMs[0] + tm.okMs) ~/ 100 + 2; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Out of time!'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

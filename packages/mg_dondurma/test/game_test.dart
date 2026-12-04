import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_dondurma/mg_dondurma.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  testWidgets('an early tap misses, a tap on the real offer catches, give up reports aborted', (tester) async {
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    final tm = tuning.minigames.dondurma;
    final cfg = DondurmaConfig.fromTuning(tm, 1);
    // When the first real offer is at the hand (same rules, same seed).
    final rules = DondurmaRules();
    var s = rules.start(cfg, 3);
    var ticks = 0;
    while (!catchable(cfg, s)) {
      s = rules.apply(s, const DondurmaAction.tick(1));
      ticks++;
    }
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const DondurmaGame().build(
          MinigameContext(cityId: 'istanbul', difficulty: 1, seed: 3, locale: 'en'),
          env,
          (r) => result = r,
        ),
      ),
    );
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Round 1/${cfg.rounds} · Caught 0'), findsOneWidget);
    final stall = find.byKey(const ValueKey('stall'));
    await tester.tapAt(tester.getCenter(stall));
    await tester.pump();
    expect(find.text('Missed!'), findsOneWidget);
    // Past the lock and into the middle of the window.
    final ms = 1000 * (ticks + cfg.windowTicks[0] ~/ 2) ~/ tm.tickHz;
    for (var t = 0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.tapAt(tester.getCenter(stall));
    await tester.pump();
    expect(find.text('Round 2/${cfg.rounds} · Caught 1'), findsOneWidget);
    expect(find.text('Score ${tm.catchPoints}'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

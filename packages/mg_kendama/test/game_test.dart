import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_kendama/mg_kendama.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  testWidgets('rule cards, a tap on the catch, a missed catch drops, give up reports aborted', (tester) async {
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    final tm = tuning.minigames.kendama;
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const KendamaGame().build(
          MinigameContext(cityId: 'tokyo', difficulty: 1, seed: 5, locale: 'en'),
          env,
          (r) => result = r,
        ),
      ),
    );
    for (final label in ['Next', 'Next', 'Play']) {
      await tester.tap(find.text(label));
      await tester.pump();
    }
    expect(find.text('Drops 0/${tm.maxDrops}'), findsOneWidget);
    // Up to the first catch, then tap it (a tap is input 0; level 1 has no spikes).
    await tester.pump();
    for (var ms = 0; ms < tm.leadInMs; ms += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const ValueKey('kendama-field')));
    await tester.pump();
    expect(find.textContaining(RegExp(r'^(Perfect!|Good|OK)$')), findsOneWidget);
    expect(find.text('Drops 0/${tm.maxDrops}'), findsOneWidget);
    // Let the next catch pass without input: a drop (level 1 gap plus ok_ms).
    for (var i = 0; i < (tm.startGapMs[0] + tm.okMs) ~/ 100 + 2; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Drops 1/${tm.maxDrops}'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_daruma/mg_daruma.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  testWidgets('rule cards, a swipe strikes the bottom block, give up reports aborted', (tester) async {
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const DarumaGame().build(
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
    expect(find.text('Tower 1/${tuning.minigames.daruma.towers}'), findsOneWidget);
    // A long horizontal swipe is a strike: some verdict shows.
    await tester.drag(find.byKey(const ValueKey('daruma-field')), const Offset(200, 0));
    await tester.pump();
    expect(find.textContaining(RegExp(r'^(Perfect!|Good|OK|Too soft|Too hard!)$')), findsOneWidget);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_pipa/mg_pipa.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  testWidgets('holding pulls the kite up and tires the arm, give up reports aborted', (tester) async {
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const PipaGame().build(
          MinigameContext(cityId: 'rio', difficulty: 1, seed: 5, locale: 'en'),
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
    expect(find.text('Round 1 · Rounds 0 : 0'), findsOneWidget);
    final sky = find.byKey(const ValueKey('sky'));
    final g = await tester.startGesture(tester.getCenter(sky));
    for (var i = 0; i < 60; i++) {
      await g.moveBy(const Offset(2, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump();
    expect(find.text('Score 0'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_futevolei/mg_futevolei.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  testWidgets('serve by a swipe, the rally plays on, give up reports aborted', (tester) async {
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const FutevoleiGame().build(
          MinigameContext(cityId: 'rio', difficulty: 2, seed: 3, locale: 'en'),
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
    expect(find.text('Your turn · Serve'), findsOneWidget);
    expect(find.text('You 0 : 0 Rival'), findsOneWidget);
    final court = find.byType(CustomPaint).last;
    await tester.dragFrom(tester.getCenter(court) + const Offset(0, 120), const Offset(-60, -160));
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Your turn · Serve'), findsNothing);
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

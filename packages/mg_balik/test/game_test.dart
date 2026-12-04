import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_balik/mg_balik.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  test('a slingshot drag aims opposite to the pull and sets the power', () {
    final l = BalikLayout(const Size(400, 800));
    expect(l.aimOf(0, 5).power, 0);
    expect(l.aimOf(-160, 280), (aim: 100, power: 100));
    expect(l.aimOf(80, 140), (aim: -50, power: 50));
  });

  testWidgets('cast, wait for the bite, strike and give up', (tester) async {
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const BalikGame().build(
          MinigameContext(cityId: 'istanbul', difficulty: 1, seed: 7, locale: 'en'),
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
    expect(find.text('Pull down and let go'), findsOneWidget);
    final water = find.byKey(const ValueKey('water'));
    final g = await tester.startGesture(tester.getCenter(water));
    await g.moveBy(const Offset(0, 60));
    await tester.pump();
    await g.moveBy(const Offset(0, 60));
    await g.up();
    await tester.pump();
    expect(find.text('Wait for a bite…'), findsOneWidget);
    for (var i = 0; i < 600 && find.text('Bite! Tap!').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Bite! Tap!'), findsOneWidget);
    await tester.tapAt(tester.getCenter(water));
    await tester.pump();
    expect(find.text('Hold to reel, let go to ease off'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

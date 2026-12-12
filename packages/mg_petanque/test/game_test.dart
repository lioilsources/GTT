import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_petanque/mg_petanque.dart';
import 'package:shared_gen/shared_gen.dart';

final _tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

/// Opens the game in a window of [size] and goes through the rule cards.
Future<List<MinigameResult>> _open(WidgetTester tester, Size size) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final results = <MinigameResult>[];
  await tester.pumpWidget(
    MaterialApp(
      home: const PetanqueGame().build(
        MinigameContext(cityId: 'paris', difficulty: 3, seed: 4, locale: 'en'),
        MinigameEnv(tuning: _tuning, locale: 'en'),
        results.add,
      ),
    ),
  );
  for (final label in const ['Next', 'Next', 'Play']) {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    await tester.pump();
  }
  await tester.pump();
  return results;
}

/// Plays the animation until [f] shows up (at most [n] frames).
Future<void> _pumpUntil(WidgetTester tester, Finder f, int n) async {
  for (var i = 0; i < n && f.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

const _portrait = Size(430, 932), _landscape = Size(932, 430);

void main() {
  for (final size in const [_portrait, _landscape]) {
    testWidgets('a drag up the lane throws a boule, the rival answers ($size)', (tester) async {
      final results = await _open(tester, size);
      expect(find.text('Your turn'), findsOneWidget);
      final lane = find.byKey(const ValueKey('lane'));
      expect(tester.getSize(lane).longestSide, greaterThan(size.longestSide * 0.6));
      await tester.tap(find.text(tr('en', MessageKey.petanqueLob)));
      await tester.pump();
      await tester.tap(find.text(tr('en', MessageKey.petanqueRoll)));
      await tester.pump();

      // Up the lane is up in portrait and to the right in landscape.
      final up = size == _portrait ? const Offset(0, -1) : const Offset(1, 0);
      final cancelled = await tester.startGesture(tester.getCenter(lane));
      await cancelled.moveBy(up * 90);
      await cancelled.moveBy(up * -90);
      await cancelled.up();
      await tester.pump();
      expect(find.text('Your turn'), findsOneWidget);

      final g = await tester.startGesture(tester.getCenter(lane));
      for (var i = 0; i < 10; i++) {
        await g.moveBy(up * 16);
        await tester.pump();
      }
      await g.up();
      await tester.pump();
      final tm = _tuning.minigames.petanque;
      // The player's boule is the only one on the lane, so it holds the point and the rival throws.
      final wait = ['Opponent is thinking…', tr('en', MessageKey.petanqueHoldPlayer)].join(' · ');
      await _pumpUntil(tester, find.text(wait), tm.maxSteps ~/ tm.stepsPerFrame + 5);
      expect(find.text(wait), findsOneWidget);

      await tester.tap(find.byIcon(Icons.pause));
      await tester.pump();
      await tester.ensureVisible(find.text('Give up'));
      await tester.tap(find.text('Give up'));
      await tester.pump();
      expect(results.single.aborted, isTrue);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }
}

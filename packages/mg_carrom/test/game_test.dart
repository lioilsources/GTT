import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_carrom/mg_carrom.dart';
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
      home: const CarromGame().build(
        MinigameContext(cityId: 'mumbai', difficulty: 3, seed: 4, locale: 'en'),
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

Future<void> _pumpFrames(WidgetTester tester, int n) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

const _portrait = Size(430, 932), _landscape = Size(932, 430);

void main() {
  final ready = [tr('en', MessageKey.carromPlace), tr('en', MessageKey.carromQueenBoard)].join(' · ');

  for (final size in const [_portrait, _landscape]) {
    testWidgets('the power bar shoots along the aim, pulling back cancels ($size)', (tester) async {
      final results = await _open(tester, size);
      expect(find.text(ready), findsOneWidget);
      final board = find.byKey(const ValueKey('board')), power = find.byKey(const ValueKey('power'));
      expect(tester.getSize(board).shortestSide, greaterThan(size.shortestSide * 0.6));
      final width = tester.getSize(power).width;

      final cancelled = await tester.startGesture(tester.getCenter(power));
      await cancelled.moveBy(Offset(width * 0.4, 0));
      await tester.pump();
      expect(find.text('50'), findsOneWidget);
      await cancelled.moveBy(Offset(-width * 0.4, 0));
      await cancelled.up();
      await tester.pump();
      expect(find.text(ready), findsOneWidget);

      final g = await tester.startGesture(tester.getCenter(power));
      await g.moveBy(Offset(width * 0.4, 0));
      await tester.pump();
      await g.up();
      await tester.pump();
      final tm = _tuning.minigames.carrom;
      await _pumpFrames(tester, tm.maxSteps ~/ tm.stepsPerFrame + 5);
      // The break changed something: the turn passed, a coin dropped or the queen is waiting.
      final start = tr('en', MessageKey.carromScore, {'player': 0, 'ai': 0});
      expect(find.text(ready).evaluate().isNotEmpty && find.text(start).evaluate().isNotEmpty, isFalse);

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

  testWidgets('sliding the striker along the baseline, the game plays on to the time limit', (tester) async {
    final results = await _open(tester, _portrait);
    final rect = tester.getRect(find.byKey(const ValueKey('board')));
    final c = CarromConfig.fromTuning(_tuning.minigames.carrom);
    const margin = 60000.0;
    final v = WorldView.fit(rect.size, -margin, -margin, c.board + margin, c.board + margin, pad: 2);
    Offset at(int x, int y) => rect.topLeft + v.p(x, y);
    final g = await tester.startGesture(at(c.mid, c.baseY));
    await g.moveTo(at(c.mid + c.baseHalf ~/ 2, c.baseY));
    await tester.pump();
    await g.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
    for (var t = 0; t < _tuning.minigames.carrom.timeCapS + 2 && results.isEmpty; t++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

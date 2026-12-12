import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_snooker/mg_snooker.dart';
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
      home: const SnookerGame().build(
        MinigameContext(cityId: 'london', difficulty: 3, seed: 4, locale: 'en'),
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
  for (final size in const [_portrait, _landscape]) {
    testWidgets('the power bar shoots along the aim, pulling back cancels ($size)', (tester) async {
      final results = await _open(tester, size);
      final ready = [tr('en', MessageKey.snookerInHand), tr('en', MessageKey.snookerOnRed)].join(' · ');
      expect(find.text(ready), findsOneWidget);
      final table = find.byKey(const ValueKey('table')), power = find.byKey(const ValueKey('power'));
      expect(tester.getSize(table).longestSide, greaterThan(size.longestSide * 0.6));
      final width = tester.getSize(power).width;

      final cancelled = await tester.startGesture(tester.getCenter(power));
      await cancelled.moveBy(Offset(width * 0.4, 0));
      await tester.pump();
      expect(find.text('50'), findsOneWidget);
      await cancelled.moveBy(Offset(-width * 0.4, 0));
      await cancelled.up();
      await tester.pump();
      expect(find.text(ready), findsOneWidget);

      // The aim starts on a red: a firm shot always reaches the pack.
      final g = await tester.startGesture(tester.getCenter(power));
      await g.moveBy(Offset(width * 0.4, 0));
      await tester.pump();
      await g.up();
      await tester.pump();
      final tm = _tuning.minigames.snooker;
      await _pumpFrames(tester, tm.maxSteps ~/ tm.stepsPerFrame + 5);
      expect(find.text(ready), findsNothing);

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

  testWidgets('dragging the white moves it inside the D, the game plays on to the time limit', (tester) async {
    final results = await _open(tester, _portrait);
    final table = find.byKey(const ValueKey('table'));
    final rect = tester.getRect(table);
    final c = SnookerConfig.fromTuning(_tuning.minigames.snooker);
    final cue = SnookerRules().start(c).balls[0];
    const margin = 62000;
    final v = LongView.fit(rect.size, -margin, -margin, c.tableW + margin, c.tableH + margin, pad: 2);
    Offset at(int x, int y) => rect.topLeft + v.p(x, y);
    final g = await tester.startGesture(at(cue.x, cue.y));
    await g.moveTo(at(c.mid, c.baulkY - c.dR ~/ 2));
    await tester.pump();
    await g.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
    for (var t = 0; t < _tuning.minigames.snooker.timeCapS + 2 && results.isEmpty; t++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

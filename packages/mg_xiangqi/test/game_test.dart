import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_xiangqi/mg_xiangqi.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  testWidgets('rule cards, first move, AI answers, give up reports aborted', (tester) async {
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const XiangqiGame().build(
          MinigameContext(cityId: 'hongkong', difficulty: 3, seed: 5, locale: 'en'),
          env,
          (r) => result = r,
        ),
      ),
    );
    for (final label in ['Next', 'Next', 'Play']) {
      await tester.tap(find.text(label));
      await tester.pump();
    }
    await tester.pump();
    expect(find.text('Material 47 : 47'), findsOneWidget);
    expect(find.text('Your turn'), findsOneWidget);
    final rect = tester.getRect(find.byKey(const ValueKey('xiangqi-board')));
    final cell = rect.width / 9;
    Future<void> tapCell(int i) => tester.tapAt(rect.topLeft + Offset((i % 9 + 0.5) * cell, (i ~/ 9 + 0.5) * cell));
    await tapCell(6 * 9); // soldier on (6,0)
    await tester.pump();
    await tapCell(5 * 9);
    await tester.pump();
    expect(find.text('Your turn'), findsNothing);
    await tester.pump(Duration(milliseconds: (tuning.minigames.xiangqi.aiThinkS * 1000).round() + 50));
    expect(find.text('Your turn'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

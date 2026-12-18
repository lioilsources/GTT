import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_makruk/mg_makruk.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  // Real glyph widths (the default test font makes every glyph a square and overflows rows).
  setUpAll(() async {
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final loader = FontLoader('Roboto');
    for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
      loader.addFont(File('$fonts/Roboto-$w.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await loader.load();
  });

  // Phones in portrait and landscape; any overflow fails the test.
  for (final size in const [Size(390, 844), Size(360, 640), Size(932, 430)]) {
    testWidgets('rule cards, first move, AI answers, give up reports aborted ($size)', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
      final env = MinigameEnv(tuning: tuning, locale: 'en');
      MinigameResult? result;
      await tester.pumpWidget(
        MaterialApp(
          home: const MakrukGame().build(
            MinigameContext(cityId: 'bangkok', difficulty: 3, seed: 5, locale: 'en'),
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
      expect(find.text('Material 32 : 32'), findsOneWidget);
      expect(find.text('Your turn'), findsOneWidget);
      final rect = tester.getRect(find.byKey(const ValueKey('makruk-board')));
      final cell = rect.width / 8;
      Future<void> tapCell(int i) => tester.tapAt(rect.topLeft + Offset((i % 8 + 0.5) * cell, (i ~/ 8 + 0.5) * cell));
      await tapCell(5 * 8); // bia on (5,0)
      await tester.pump();
      await tapCell(4 * 8);
      await tester.pump();
      expect(find.text('Your turn'), findsNothing);
      await tester.pump(Duration(milliseconds: (tuning.minigames.makruk.aiThinkS * 1000).round() + 50));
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
}

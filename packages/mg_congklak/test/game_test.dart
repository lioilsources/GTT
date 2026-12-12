import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_congklak/mg_congklak.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

  // The default test font is twice as wide as a real one: measure with the Roboto of the Flutter SDK.
  setUpAll(() async {
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final loader = FontLoader('Roboto');
    for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
      loader.addFont(File('$fonts/Roboto-$w.ttf').readAsBytes().then(ByteData.sublistView));
    }
    await loader.load();
    WidgetController.hitTestWarningShouldBeFatal = true;
  });

  /// Plays a whole game through the screen next to the rules; any overflow fails the test.
  Future<void> play(WidgetTester tester, Size size, String locale) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final env = MinigameEnv(tuning: tuning, locale: locale);
    const seed = 7;
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const CongklakGame().build(
          MinigameContext(cityId: 'jakarta', difficulty: 3, seed: seed, locale: locale),
          env,
          (r) => result = r,
        ),
      ),
    );
    for (final k in [MessageKey.next, MessageKey.next, MessageKey.play]) {
      await tester.tap(find.text(env.t(k)));
      await tester.pump();
    }
    final think = Duration(milliseconds: (tuning.minigames.congklak.aiThinkS * 1000).round() + 10);
    final r = CongklakRules();
    final ai = aiPrng(seed);
    final me = Prng(3);
    var s = r.start(CongklakConfig.fromTuning(tuning.minigames.congklak), seed);
    Future<void> tapHole(int k) async {
      final box = tester.getRect(find.byKey(const ValueKey('congklak-board')));
      final b = CongklakBoard(box.size);
      final (u, v) = CongklakBoard.cellAt(k);
      expect(b.hit(b.at(u, v)), k);
      await tester.tapAt(box.topLeft + b.at(u, v));
      await tester.pump();
    }

    var plies = 0;
    while (!s.over) {
      if (s.turn != 0) {
        final a = r.aiAction(s, 3, ai);
        await tester.pump(think);
        s = r.apply(s, a);
      } else {
        final a = r.choose(s, 3, me);
        await tapHole(a.hole);
        s = r.apply(s, a);
      }
      // Every other sowing is skipped by a tap, the rest is watched to its end.
      if (plies++ % 2 == 0) {
        await tapHole(3);
      } else {
        final left = [...s.holes[0], ...s.holes[1]].fold<int>(0, (a, b) => a + b);
        final settled = find.textContaining(env.t(MessageKey.congklakLeft, {'n': left}));
        for (var i = 0; i < 46 && settled.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 110));
        }
      }
    }
    await tester.pump(const Duration(seconds: 1));
    final out = r.result(s)!;
    expect(find.text(env.t(MessageKey.scoreValue, {'score': out.score})), findsOneWidget);
    await tester.tap(find.text(env.t(MessageKey.back)));
    await tester.pump();
    expect([result?.stars, result?.score, result?.aborted], [out.stars, out.score, false]);
    await tester.pumpWidget(const SizedBox());
  }

  for (final (size, locale) in const [
    (Size(430, 932), 'en'),
    (Size(375, 667), 'cs'),
    (Size(932, 430), 'en'),
    (Size(812, 375), 'cs'),
    (Size(800, 600), 'en'),
  ]) {
    testWidgets(
      'a whole game at ${size.width.round()}×${size.height.round()} ($locale)',
      (tester) => play(tester, size, locale),
    );
  }
}

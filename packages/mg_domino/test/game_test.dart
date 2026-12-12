import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_domino/mg_domino.dart';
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
        home: const DominoGame().build(
          MinigameContext(cityId: 'nyc', difficulty: 3, seed: seed, locale: locale),
          env,
          (r) => result = r,
        ),
      ),
    );
    for (final k in [MessageKey.next, MessageKey.next, MessageKey.play]) {
      await tester.tap(find.text(env.t(k)));
      await tester.pump();
    }
    final think = Duration(milliseconds: (tuning.minigames.domino.aiThinkS * 1000).round() + 10);
    final r = DominoRules();
    final ai = aiPrng(seed);
    final me = Prng(3);
    var s = r.start(DominoConfig.fromTuning(tuning.minigames.domino), seed);
    Future<void> tap(DominoAction a) => switch (a.op) {
      'pass' => tester.tap(find.byKey(const ValueKey('pass'))),
      'next' => tester.tap(find.byKey(const ValueKey('deal-next'))),
      _ => tester.tap(find.byKey(ValueKey('tile-${a.tile}'))),
    };
    while (!s.over) {
      if (r.actor(s) != 0) {
        await tester.pump(think);
        s = r.apply(s, r.aiAction(s, 3, ai));
        continue;
      }
      if (s.phase == 'score') await tester.pump(const Duration(seconds: 1));
      final a = s.phase == 'score' ? const DominoAction.next() : r.choose(s, 3, me);
      await tap(a);
      // A tile that fits both ends asks for the end.
      if (a.op == 'play' && r.legalActions(s).where((x) => x.tile == a.tile).length == 2) {
        await tester.pump();
        await tester.tap(find.byKey(ValueKey('end-${a.side}')));
      }
      await tester.pump();
      s = r.apply(s, a);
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

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_loteria/mg_loteria.dart';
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

  /// Plays a whole game through the screen next to the rules (beans, a wrong cell, a false shout);
  /// any overflow fails the test.
  Future<void> play(WidgetTester tester, Size size, String locale) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final env = MinigameEnv(tuning: tuning, locale: locale);
    const seed = 7;
    const level = 3;
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const LoteriaGame().build(
          MinigameContext(cityId: 'mexicocity', difficulty: level, seed: seed, locale: locale),
          env,
          (r) => result = r,
        ),
      ),
    );
    for (final k in [MessageKey.next, MessageKey.next, MessageKey.play]) {
      await tester.tap(find.text(env.t(k)));
      await tester.pump();
    }
    final tm = tuning.minigames.loteria;
    final call = Duration(milliseconds: (tm.callS[level - 1] * 1000).round());
    final r = LoteriaRules();
    final ai = aiPrng(seed);
    var s = r.start(LoteriaConfig.fromTuning(tm), seed);
    var first = true;
    Future<void> act(LoteriaAction a, Finder f) async {
      await tester.tap(f);
      await tester.pump();
      s = r.apply(s, a);
    }

    while (!s.over) {
      if (s.phase == 'score') {
        await tester.pump(const Duration(seconds: 1));
        await act(const LoteriaAction.next(), find.byKey(const ValueKey('deal-next')));
        continue;
      }
      if (first) {
        first = false;
        final wrong = s.boards[0].indexWhere((c) => c != s.current);
        await act(LoteriaAction.mark(wrong), find.byKey(ValueKey('cell-$wrong')));
        await act(const LoteriaAction.loteria(), find.byKey(const ValueKey('shout')));
      }
      final at = s.boards[0].indexOf(s.current);
      if (at >= 0) await act(LoteriaAction.mark(at), find.byKey(ValueKey('cell-$at')));
      if (shapeOf(s.marks[0]) >= 0) {
        await act(const LoteriaAction.loteria(), find.byKey(const ValueKey('shout')));
        continue;
      }
      await tester.pump(call);
      s = r.apply(s, r.aiAction(s, level, ai));
    }
    await tester.pump(const Duration(seconds: 1));
    final out = r.result(s)!;
    expect(s.fouls, 2);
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

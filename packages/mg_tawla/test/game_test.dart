import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_nard/mg_nard.dart' show NardBoard;
import 'package:mg_tawla/mg_tawla.dart';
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
        home: const TawlaGame().build(
          MinigameContext(cityId: 'cairo', difficulty: 3, seed: seed, locale: locale),
          env,
          (r) => result = r,
        ),
      ),
    );
    for (final k in [MessageKey.next, MessageKey.next, MessageKey.play]) {
      await tester.tap(find.text(env.t(k)));
      await tester.pump();
    }
    final think = Duration(milliseconds: (tuning.minigames.tawla.aiThinkS * 1000).round() + 10);
    final r = TawlaRules();
    final ai = aiPrng(seed);
    final me = Prng(3);
    var s = r.start(TawlaConfig.fromTuning(tuning.minigames.tawla), seed);
    Future<void> tapPoint(int k) async {
      final box = tester.getRect(find.byKey(const ValueKey('tawla-board')));
      final b = NardBoard(box.size);
      const half = NardBoard.across / 2;
      final (u, v) = switch (k) {
        -1 => (NardBoard.tray / 2, half / 2),
        _ => (NardBoard.pointU(k), k < 12 ? 12.0 : NardBoard.across - 12),
      };
      expect(b.hit(b.at(u, v)), k);
      await tester.tapAt(box.topLeft + b.at(u, v));
      await tester.pump();
    }

    while (!s.over) {
      if (s.turn != 0) {
        await tester.pump(think);
        s = r.apply(s, r.aiAction(s, 3, ai));
        continue;
      }
      var a = r.choose(s, 3, me);
      if (a.op == 'pass') {
        await tester.tap(find.byKey(const ValueKey('tawla-pass')));
        await tester.pump();
        s = r.apply(s, a);
        continue;
      }
      // With one movable man it is picked already; bearing off plays the lower of the dice that do.
      final legal = r.legalActions(s);
      if ({for (final m in legal) m.from}.length > 1) await tapPoint(a.from);
      int to(TawlaAction m) => math.max(-1, m.from - m.die);
      a = legal.where((m) => m.from == a.from && to(m) == to(a)).reduce((x, y) => y.die < x.die ? y : x);
      await tapPoint(to(a));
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

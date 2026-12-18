import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_yutnori/mg_yutnori.dart';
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
        home: const YutnoriGame().build(
          MinigameContext(cityId: 'seoul', difficulty: 3, seed: seed, locale: locale),
          env,
          (r) => result = r,
        ),
      ),
    );
    for (final k in [MessageKey.next, MessageKey.next, MessageKey.play]) {
      await tester.tap(find.text(env.t(k)));
      await tester.pump();
    }
    final think = Duration(milliseconds: (tuning.minigames.yutnori.aiThinkS * 1000).round() + 10);
    final r = YutnoriRules();
    final ai = aiPrng(seed);
    final me = Prng(3);
    var s = r.start(YutnoriConfig.fromTuning(tuning.minigames.yutnori), seed);
    Future<void> tapAt(int k) async {
      final box = tester.getRect(find.byKey(const ValueKey('yutnori-board')));
      final b = YutnoriLayout(box.size);
      final o = switch (k) {
        yutHome => b.at(10, YutnoriLayout.ownTray),
        yutDone => b.at(YutnoriLayout.goal.$1, YutnoriLayout.goal.$2),
        _ => b.stationAt(k),
      };
      expect(b.hit(o), k);
      await tester.tapAt(box.topLeft + o);
      await tester.pump();
    }

    while (!s.over) {
      if (s.turn != 0) {
        await tester.pump(think);
        s = r.apply(s, r.aiAction(s, 3, ai));
        continue;
      }
      if (s.phase == 'throw') {
        await tester.tap(find.byKey(const ValueKey('yutnori-throw')));
        await tester.pump();
        s = r.apply(s, const YutnoriAction.throwSticks('player'));
        continue;
      }
      final pick = r.aiAction(s, 3, me);
      // With one movable source it is picked already; into the goal the smallest throw is played.
      final legal = r.legalActions(s);
      if ({for (final m in legal) m.from}.length > 1) await tapAt(pick.from);
      final to = yutDest(pick.from, pick.steps);
      final a = legal
          .where((m) => m.from == pick.from && yutDest(m.from, m.steps) == to)
          .reduce((x, y) => y.steps < x.steps ? y : x);
      await tapAt(to);
      s = r.apply(s, YutnoriAction.move('player', a.from, a.steps));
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

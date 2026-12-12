import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_skat/mg_skat.dart';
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
        home: const SkatGame().build(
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
    final think = Duration(milliseconds: (tuning.minigames.skat.aiThinkS * 1000).round() + 10);
    final hold = Duration(milliseconds: (tuning.minigames.skat.trickHoldS * 1000).round() + 10);
    final r = SkatRules();
    final ai = aiPrng(seed);
    final me = Prng(3);
    var s = r.start(SkatConfig.fromTuning(tuning.minigames.skat), seed);
    Future<void> tap(SkatAction a) => switch (a.op) {
      'next' => tester.tap(find.byKey(const ValueKey('deal-next'))),
      'bid' => tester.tap(find.byKey(ValueKey('bid-${a.value}'))),
      'trump' => tester.tap(find.byKey(ValueKey('trump-${a.value}'))),
      'discard' => tester.tap(find.byKey(ValueKey('card-${a.cards.first}'))),
      _ => tester.tap(find.byKey(ValueKey('card-${a.value}'))),
    };
    while (!s.over) {
      if (r.actor(s) != 0) {
        await tester.pump(s.phase == 'play' && s.trick.isEmpty && s.lastTrick.winner >= 0 ? hold : think);
        s = r.apply(s, r.aiAction(s, 3, ai));
        continue;
      }
      if (s.phase == 'score') await tester.pump(const Duration(seconds: 1));
      final a = s.phase == 'score' ? const SkatAction.next() : r.choose(s, 3, me);
      await tap(a);
      if (a.op == 'discard') {
        await tester.pump();
        await tester.tap(find.byKey(ValueKey('card-${a.cards.last}')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('discard')));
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

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_botao/mg_botao.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  testWidgets('rule cards, a drag flicks a button, the shot plays out, give up reports aborted', (tester) async {
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const BotaoGame().build(
          MinigameContext(cityId: 'nyc', difficulty: 3, seed: 4, locale: 'en'),
          env,
          (r) => result = r,
        ),
      ),
    );
    expect(find.text(tr('en', MessageKey.botaoRules1)), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.pump();
    expect(find.text('0 : 0 · Flicks 0/40'), findsOneWidget);
    expect(find.text('Your turn'), findsOneWidget);
    // Press the right forward (button 3) and drag up towards the ball.
    final pitch = find.byKey(const ValueKey('pitch'));
    final rect = tester.getRect(pitch);
    final tm = tuning.minigames.botao;
    final v = WorldView.fit(rect.size, -4000, -4000, tm.w + 4000.0, tm.h + 4000.0, pad: 8);
    final g = await tester.startGesture(rect.topLeft + v.p(tm.formation[6], tm.formation[7]));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(0, -40));
      await tester.pump();
    }
    expect(tester.widget<PowerBar>(find.byType(PowerBar)).power, greaterThan(0));
    await g.up();
    await tester.pump();
    expect(find.text('Your turn'), findsOneWidget);
    expect(tester.widget<PowerBar>(find.byType(PowerBar)).power, 0);
    // Playback: at most max_steps / steps_per_frame frames.
    for (var i = 0; i <= tuning.minigames.botao.maxSteps ~/ tuning.minigames.botao.stepsPerFrame; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      find.text('Opponent is thinking…').evaluate().isNotEmpty || find.text('Your turn').evaluate().isNotEmpty,
      isTrue,
    );
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

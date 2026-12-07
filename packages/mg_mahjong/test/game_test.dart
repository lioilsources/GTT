import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_mahjong/mg_mahjong.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  testWidgets('rule cards, the table on a phone, NPC turns, a discard by tap, give up reports aborted', (tester) async {
    // Wide enough for the shell header in the test font (as in mg_okey); the hand fits 14 tiles at any width.
    tester.view.physicalSize = const Size(600 * 3, 1000 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    final think = Duration(milliseconds: (tuning.minigames.mahjong.aiThinkS * 1000).round() + 50);
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const MahjongGame().build(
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
    expect(find.text('Player 1'), findsOneWidget);
    expect(find.text('Player 2'), findsOneWidget);
    expect(find.text('Player 3'), findsOneWidget);
    expect(find.textContaining('in the wall'), findsOneWidget);

    final tiles = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('tile-'),
    );
    expect(tiles.evaluate().length, inInclusiveRange(13, 14));

    // Let the NPCs play (passing any claim offered) until the player has to discard.
    for (var i = 0; i < 40 && find.text('Your turn: discard a tile').evaluate().isEmpty; i++) {
      if (find.text('Pass').evaluate().isNotEmpty) {
        await tester.tap(find.text('Pass'));
        await tester.pump();
      } else {
        await tester.pump(think);
      }
    }
    if (find.text('Your turn: discard a tile').evaluate().isNotEmpty) {
      final before = tiles.evaluate().length;
      await tester.tap(tiles.at(0));
      await tester.pump();
      await tester.tap(tiles.at(0));
      await tester.pump();
      expect(tiles.evaluate().length, before - 1);
      expect(find.text('Your turn: discard a tile'), findsNothing);
      await tester.pump(think);
    }
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

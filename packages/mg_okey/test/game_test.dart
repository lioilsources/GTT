import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_okey/mg_okey.dart';
import 'package:shared_gen/shared_gen.dart';

void main() {
  testWidgets('rule cards, a full turn by tap and drag, give up reports aborted', (tester) async {
    tester.view.physicalSize = const Size(600 * 3, 1000 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
    final env = MinigameEnv(tuning: tuning, locale: 'en');
    final think = Duration(milliseconds: (tuning.minigames.okey.aiThinkS * 1000).round() + 50);
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const OkeyGame().build(
          MinigameContext(cityId: 'istanbul', difficulty: 3, seed: 5, locale: 'en'),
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
    expect(find.text('Indicator'), findsOneWidget);
    expect(find.text('Sort runs'), findsOneWidget);

    // Let the NPCs play until it is the player's turn to draw.
    for (
      var i = 0;
      i < 12 && find.text('Draw from the pile or take the discard on your left').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(think);
    }
    if (find.text('Draw from the pile or take the discard on your left').evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const ValueKey('stock')));
      await tester.pump();
    }
    expect(find.text('Arrange your rack and discard a tile'), findsOneWidget);
    await tester.tap(find.text('Sort groups'));
    await tester.pump();

    // Tap a tile, tap another to swap, then drag one onto the own pile to discard it.
    final tiles = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('tile-'),
    );
    expect(tiles, findsNWidgets(15));
    await tester.tap(tiles.at(0));
    await tester.pump();
    await tester.tap(tiles.at(1));
    await tester.pump();
    final from = tester.getCenter(tiles.at(2));
    final to = tester.getCenter(find.byKey(const ValueKey('own-pile')));
    final g = await tester.startGesture(from);
    await g.moveBy(const Offset(0, -20));
    await tester.pump();
    await g.moveTo(to);
    await tester.pump();
    await g.up();
    await tester.pump();
    expect(tiles, findsNWidgets(14));
    expect(find.text('Arrange your rack and discard a tile'), findsNothing);
    await tester.pump(think);

    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(result?.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mg_api/mg_api.dart';
import 'package:mg_dama/mg_dama.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// A seat at one table without a network: records what the game sends, the test plays the other side.
class FakeSeat implements TableSeat {
  FakeSeat(this.side, {this.history = const []});

  @override
  final TableSide side;
  @override
  final String peer = 'Bob';
  @override
  final List<Map<String, Object?>> history;

  final sent = <(Map<String, Object?>, Map<String, Object?>, TableSide?)>[];
  final applies = <(Map<String, Object?>?, TableSide?)>[];
  bool left = false, closed = false;
  double? clock;

  @override
  void Function(Map<String, Object?> action)? onMove;
  @override
  void Function(List<Map<String, Object?>> history)? onReset;
  @override
  void Function(TableEnd end)? onEnd;

  @override
  void played(Map<String, Object?> action, Map<String, Object?> state, TableSide? next) =>
      sent.add((action, state, next));

  @override
  void applied(Map<String, Object?>? state, TableSide? next) => applies.add((state, next));

  @override
  TableEnd outcome(String winner) => TableEnd(
    outcome: winner == 'draw' ? TableOutcome.draw : (winner == side.name ? TableOutcome.win : TableOutcome.lose),
    stars: winner == side.name ? 3 : 0,
  );

  @override
  void leave() => left = true;

  @override
  double? moveLeftS() => clock;

  @override
  void close() => closed = true;
}

void main() {
  final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
  final ctx = MinigameContext(cityId: 'nyc', difficulty: 3, seed: 5, locale: 'en');

  Future<MinigameResult? Function()> mount(WidgetTester tester, FakeSeat seat) async {
    MinigameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: const DamaGame().build(ctx, MinigameEnv(tuning: tuning, locale: 'en', table: seat), (r) => result = r),
      ),
    );
    await tester.pump();
    return () => result;
  }

  /// The centre of square [i] on screen; [flip] = the board turned for the guest.
  Offset at(WidgetTester tester, int i, {required bool flip}) {
    final rect = tester.getRect(find.byKey(const ValueKey('dama-board')));
    final cell = rect.width / 8;
    var r = rowOf(i), c = colOf(i);
    if (flip) {
      r = 7 - r;
      c = 7 - c;
    }
    return rect.topLeft + Offset((c + 0.5) * cell, (r + 0.5) * cell);
  }

  DamaState replay(List<Map<String, Object?>> moves) {
    final rules = DamaRules();
    var s = rules.start(DamaConfig.fromTuning(tuning.minigames.dama), ctx.seed);
    for (final m in moves) {
      s = rules.apply(s, rules.actionFromJson(m));
    }
    return s;
  }

  testWidgets('guest: no rule cards, turned board, input only on own turn, moves both ways', (tester) async {
    final seat = FakeSeat(TableSide.ai);
    final result = await mount(tester, seat);
    expect(find.text('Next'), findsNothing);
    expect(find.text('Bob to move'), findsOneWidget);
    expect(find.text('Pieces 12 : 12'), findsOneWidget);

    // The other side's turn: an own piece does not take a tap.
    await tester.tapAt(at(tester, 9, flip: true));
    await tester.pump();
    await tester.tapAt(at(tester, 13, flip: true));
    await tester.pump();
    expect(seat.sent, isEmpty);

    // The host's move arrives and is applied like a tap; the ack carries the rules state.
    const host = {
      'by': 'player',
      'path': [22, 17],
    };
    seat.onMove!(host);
    await tester.pump();
    expect(seat.applies.single.$1, DamaRules().stateToJson(replay([host])));
    expect(seat.applies.single.$2, TableSide.ai);
    expect(find.text('Your turn'), findsOneWidget);

    // The move clock shows near the end of a move.
    seat.clock = 12.2;
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Your turn · 13 s left for the move'), findsOneWidget);

    // Own pieces are at the bottom: tap 9 then 13 on the turned board.
    await tester.tapAt(at(tester, 9, flip: true));
    await tester.pump();
    await tester.tapAt(at(tester, 13, flip: true));
    await tester.pump();
    const guest = {
      'by': 'ai',
      'path': [9, 13],
    };
    expect(seat.sent, hasLength(1));
    expect(seat.sent.single.$1, guest);
    expect(seat.sent.single.$2, DamaRules().stateToJson(replay([host, guest])));
    expect(seat.sent.single.$3, TableSide.player);
    expect(find.text('Bob to move'), findsOneWidget);

    // Not the host's side, or not legal: refused with a null ack.
    seat.onMove!({
      'by': 'ai',
      'path': [10, 14],
    });
    seat.onMove!({
      'by': 'player',
      'path': [21, 9],
    });
    expect(seat.applies.skip(1).toList(), [(null, null), (null, null)]);

    // No AI answers at one table.
    await tester.pump(const Duration(seconds: 3));
    expect(seat.sent, hasLength(1));
    expect(find.text('Bob to move'), findsOneWidget);

    // The server ends the game: the result screen with the note, no "again".
    seat.onEnd!(const TableEnd(outcome: TableOutcome.win, stars: 3, note: 'Bob left'));
    await tester.pump();
    expect(find.text('You win!'), findsOneWidget);
    expect(find.text('Bob left'), findsOneWidget);
    expect(find.text('Play again'), findsNothing);
    await tester.tap(find.text('Back'));
    expect(result()!.stars, 3);
    expect(result()!.aborted, isFalse);
    await tester.pumpWidget(const SizedBox());
    expect(seat.closed, isTrue);
  });

  testWidgets('host: history replayed, no time cap, a void end is aborted, give up leaves', (tester) async {
    const moves = [
      {
        'by': 'player',
        'path': [22, 17],
      },
    ];
    var seat = FakeSeat(TableSide.player, history: moves);
    var result = await mount(tester, seat);
    expect(find.text('Bob to move'), findsOneWidget);
    // Past the game's time cap nothing happens (the server keeps the move clock).
    await tester.pump(Duration(seconds: tuning.minigames.dama.timeCapS + 5));
    expect(find.text('Bob to move'), findsOneWidget);
    expect(find.text('You lose'), findsNothing);

    seat.onEnd!(const TableEnd(outcome: TableOutcome.voided, stars: 0, note: 'void'));
    await tester.pump();
    expect(find.text('Draw'), findsOneWidget);
    await tester.tap(find.text('Back'));
    expect(result()!.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());

    seat = FakeSeat(TableSide.player);
    result = await mount(tester, seat);
    expect(find.text('Your turn'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.tap(find.text('Give up'));
    await tester.pump();
    expect(seat.left, isTrue);
    expect(result()!.aborted, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(seat.closed, isTrue);
  });

  testWidgets('the rules end the game: the seat decides the outcome after the last move', (tester) async {
    // A short game played out by the rules from both sides until it is over.
    final rules = DamaRules();
    var s = rules.start(DamaConfig.fromTuning(tuning.minigames.dama), ctx.seed);
    final moves = <Map<String, Object?>>[];
    final ai = aiPrng(ctx.seed);
    while (!s.over && moves.length < 400) {
      final a = rules.aiAction(s, 1, ai);
      moves.add(a.toJson());
      s = rules.apply(s, a);
    }
    expect(s.over, isTrue);
    final seat = FakeSeat(TableSide.player, history: moves.sublist(0, moves.length - 1));
    final result = await mount(tester, seat);
    final last = moves.last;
    if (last['by'] == 'ai') {
      seat.onMove!(last);
      await tester.pump();
      expect(seat.applies.single.$2, isNull);
    } else {
      final path = (last['path']! as List).cast<int>();
      for (final i in path) {
        await tester.tapAt(at(tester, i, flip: false));
        await tester.pump();
      }
      expect(seat.sent.single.$3, isNull);
    }
    await tester.pump(const Duration(seconds: 1));
    final won = rules.result(s)!.winner == 'player';
    expect(find.text(won ? 'You win!' : (rules.result(s)!.winner == 'draw' ? 'Draw' : 'You lose')), findsOneWidget);
    await tester.tap(find.text('Back'));
    expect(result()!.stars, won ? 3 : 0);
    await tester.pumpWidget(const SizedBox());
  });
}

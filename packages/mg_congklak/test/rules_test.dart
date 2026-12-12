import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mg_congklak/mg_congklak.dart';
import 'package:rules_core/vector_test_support.dart';

const cfg = {
  'shells': 7,
  'turnMoves': 2,
  'firstMoves': 1,
  'aiErrorPct': [40, 25, 12, 5, 0],
  'aiDepth': [1, 2, 3, 4, 5],
  'aiNodes': 20000,
  'starMargins': [16, 6],
};

void main() {
  test('sowing goes through the own store and skips the store of the rival', () {
    final b = [0, 0, 0, 0, 0, 0, 9, 0, 1, 1, 1, 1, 1, 1, 1, 5];
    final out = congklakSow(b, 0, 6);
    expect(b[15], 5);
    expect(b[7], greaterThan(0));
    expect(b.fold(0, (a, x) => a + x), 21);
    expect(out.laps, greaterThan(0));
  });

  test('the last shell into an own empty hole captures the hole opposite', () {
    final b = [0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0];
    final out = congklakSow(b, 0, 1);
    expect([out.end, out.taken, b[7]], ['take', 5, 5]);
  });

  test('a move into the own store gives one more move, never more than the limit', () {
    final r = CongklakRules();
    final s = r
        .init(cfg, 1)
        .copyWith(
          holes: [
            [1, 1, 3, 3, 3, 3, 3],
            [3, 3, 3, 3, 3, 3, 3],
          ],
          turn: 0,
          left: 2,
        );
    final n = r.apply(s, const CongklakAction('player', 0));
    expect([n.move.end, n.turn, n.left], ['store', 0, 1]);
    final m = r.apply(n.copyWith(holes: s.holes), const CongklakAction('player', 0));
    expect([m.move.end, m.turn], ['store', 1]);
  });

  final vectors = File('$repoRoot/vectors/congklak.json').existsSync();
  test(
    'vectors/congklak.json',
    () => expect(checkVectors(CongklakRules()), isEmpty),
    skip: !vectors || !flutterDone('vectors/congklak.json') ? 'pending in parity.yaml' : false,
  );
}

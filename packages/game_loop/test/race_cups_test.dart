import 'dart:convert';
import 'dart:io';

import 'package:game_loop/game_loop.dart';
import 'package:rules_core/rules_core.dart' show canonical;
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart';
import 'package:test/test.dart';

/// vectors/racecups.json (specs/racecups.md v1, P0) in client F and the device helpers.
void main() {
  final v = jsonDecode(File('$repoRoot/vectors/racecups.json').readAsStringSync()) as Map<String, Object?>;
  group('vectors/racecups.json', skip: !flutterDone('vectors/racecups.json') ? 'pending in parity.yaml' : null, () {
    test('spec version', () => expect(v['specVersion'], racecupsSpecVersion));
    for (final c in (v['cases'] as List).cast<Map<String, Object?>>()) {
      test(c['name'] as String, () {
        final got = racecupsReplay(c);
        final steps = (c['steps'] as List).cast<Map<String, Object?>>();
        for (var i = 0; i < steps.length; i++) {
          expect(canonical(got[i]), canonical(steps[i]['state']), reason: 'step $i');
        }
      });
    }
  });

  final nyc = raceTrackIds['nyc']!;

  test('generated track ids per city', () {
    expect(nyc, ['nyc_midtown', 'nyc_broadway_eight', 'nyc_manhattan_grand']);
    expect(raceTrackIds['prague'], hasLength(3));
  });

  test('a third gold makes City master and a new trophy', () {
    Map<String, Object?> race(int third, int finishes) => {
      'finishes': finishes,
      'cups': {nyc[0]: 1, nyc[1]: 1, nyc[2]: third},
    };
    final before = cupsSummary(['nyc'], [(city: 'nyc', tracks: nyc, race: race(2, 0))]);
    final after = cupsSummary(['nyc'], [(city: 'nyc', tracks: nyc, race: race(1, 1))]);
    expect(newTrophies(before, after), ['cup:${nyc[2]}:1', 'master:nyc', 'tour']);
  });

  test('podium cards: newest first, max kept, colours round-trip, bad entries dropped', () {
    var cards = readPodiumCards([
      {'t': 1, 'city': 'nyc', 'track': 'a', 'place': 2, 'cars': ['#F4C430', 'x']},
      {'t': 'x'},
      null,
    ]);
    expect(cards, hasLength(1));
    expect(cards.first.cars, [0xFFF4C430]);
    expect(cards.first.toJson()['cars'], ['#F4C430']);
    for (var i = 2; i < 20; i++) {
      cards = addPodiumCard(cards, PodiumCard(t: i, city: 'nyc', track: 'a', place: 1, cars: const []), 12);
    }
    expect(cards, hasLength(12));
    expect(cards.first.t, 19);
    expect(readPodiumCards('nonsense'), isEmpty);
  });

  test('a record day counts once', () {
    expect(raceHeldDay(-1, 100), (count: true, last: 100));
    expect(raceHeldDay(100, 100).count, isFalse);
    expect(raceHeldDay(100, 99).count, isFalse);
  });
}

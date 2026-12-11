import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:radio_core/radio_core.dart';
import 'package:rules_core/rules_core.dart';
import 'package:rules_core/vector_test_support.dart';
import 'package:shared_gen/shared_gen.dart';
import 'package:test/test.dart';

// specs/radiotalk.md v2.
void main() {
  final tuning = Tuning.fromYaml(File('$repoRoot/content/tuning.yaml').readAsStringSync());
  final manifest = jsonDecode(File('$repoRoot/assets/radio/talk.json').readAsStringSync());

  test(
    'vectors/radiotalk.json (parity gate)',
    () => expect(checkVectors(RadioTalkRules()), isEmpty),
    skip: !flutterDone('vectors/radiotalk.json') ? 'pending in parity.yaml' : false,
  );

  test('vectors/radiotalk.json replay', () {
    final v = jsonDecode(File('$repoRoot/vectors/radiotalk.json').readAsStringSync()) as Map<String, Object?>;
    for (final c in (v['cases'] as List).cast<Map<String, Object?>>()) {
      final got = replayCase(RadioTalkRules(), c);
      final steps = (c['steps'] as List).cast<Map<String, Object?>>();
      for (var i = 0; i < steps.length; i++) {
        expect(canonical(got.states[i]), canonical(steps[i]['state']), reason: '${c['name']} step $i');
      }
    }
  });

  test('every joke once per round, never twice in a row', () {
    final r = RadioTalkRules();
    var s = r.start(jokes: 10, intros: 3, every: 1, seed: 99);
    final seen = <int>[];
    for (var i = 0; i < 50; i++) {
      s = r.apply(s, const RadioTalkAction.song());
      seen.add(s.play!.joke);
    }
    for (var k = 0; k < 5; k++) {
      expect(seen.sublist(k * 10, k * 10 + 10).toSet(), hasLength(10));
    }
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], isNot(seen[i - 1]));
    }
    expect(() => r.actionFromJson({'by': 'ai', 'op': 'song'}), throwsA(isA<IllegalAction>()));
  });

  test('cities: the first six speak their language, every clip on disk', () {
    const langs = {'prague': 'cs', 'nyc': 'en', 'tokyo': 'ja', 'moscow': 'ru', 'istanbul': 'tr', 'rio': 'pt'};
    for (final e in langs.entries) {
      expect(talkCity(manifest, e.key)?.lang, e.value, reason: e.key);
    }
    for (final id in ((manifest as Map)['cities'] as Map).keys.cast<String>()) {
      final c = talkCity(manifest, id)!;
      expect(c.jokes, hasLength(10), reason: id);
      // radio/<folder>/<id>.mp3, one folder per city
      final folder = c.intros.first.split('/')[1];
      for (final p in [...c.intros, ...c.jokes]) {
        expect(p, startsWith('radio/$folder/'), reason: id);
        expect(File('$repoRoot/assets/$p').existsSync(), isTrue, reason: p);
      }
    }
    expect(talkCity(manifest, 'atlantis'), isNull);
    expect(talkCity('nope', 'nyc'), isNull);
    final s = TalkSession(talkCity(manifest, 'tokyo')!, everySongs: 1, seed: 3);
    final (intro, joke) = s.song()!;
    expect(intro, startsWith('radio/ja/i'));
    expect(joke, startsWith('radio/ja/j'));
  });

  test('v2: jokes per city, not per language', () {
    String folder(String city) => talkCity(manifest, city)!.jokes.first.split('/')[1];
    for (final (a, b, lang) in [('havana', 'buenosaires', 'es'), ('london', 'nyc', 'en')]) {
      expect([talkCity(manifest, a)?.lang, talkCity(manifest, b)?.lang], [lang, lang]);
      expect(folder(a), isNot(folder(b)));
    }
    for (final c in ['havana', 'paris', 'london', 'berlin', 'rome', 'jakarta', 'buenosaires']) {
      expect(folder(c), c);
    }
    expect(talkCity(manifest, 'tehran'), isNull); // no Persian TTS: plays without breaks
  });

  test('the synth counts songs on the tuned station', () {
    final stations = radioStations(tuning.radio);
    final i = stations.indexWhere((s) => s.id == 'techno');
    final st = stations[i];
    const sr = 4000.0;
    final synth = RadioSynth(sr, stations, radioMix(tuning.radio), 5)
      ..setVolume(1)
      ..setRunning(true)
      ..tune(i);
    final barS = 60 / st.sound.bpm * 4;
    final songS = barS * st.rules.phrase * st.rules.form.length;
    final l = Float32List(256), r = Float32List(256);
    for (var n = 0; n < (songS * 2 + barS) * sr; n += 256) {
      synth.render(l, r, 256);
    }
    expect(synth.songs, inInclusiveRange(1, 2));
    expect(math.max(0, synth.songs), greaterThan(0));
  });
}

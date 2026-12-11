// specs/radiotalk.md, version 2: which host break comes after a song (P0, module `radiotalk`).
// Bit-identical to web/src/radio/talk.ts.
import 'package:rules_core/rules_core.dart';

class RadioTalkState {
  const RadioTalkState({
    required this.songs,
    required this.order,
    required this.pos,
    required this.last,
    required this.play,
    required this.rng,
  });

  final int songs, pos, last, rng;
  final List<int> order;

  /// (intro, joke) indices of the break to play now, or null.
  final ({int intro, int joke})? play;

  Map<String, Object?> toJson() => {
    'songs': songs,
    'order': order,
    'pos': pos,
    'last': last,
    'play': play == null ? null : {'intro': play!.intro, 'joke': play!.joke},
    'rng': rng,
  };
}

class RadioTalkAction {
  const RadioTalkAction.song();
  Map<String, Object?> toJson() => {'by': 'player', 'op': 'song'};
  @override
  bool operator ==(Object other) => other is RadioTalkAction;
  @override
  int get hashCode => 1;
}

class RadioTalkRules extends MgRules<RadioTalkState, RadioTalkAction, Map<String, Object?>> {
  @override
  String get id => 'radiotalk';
  @override
  int get specVersion => 2;

  int _jokes = 0, _intros = 0, _every = 0;

  RadioTalkState start({required int jokes, required int intros, required int every, required int seed}) {
    if (jokes < 1 || intros < 1 || every < 1) throw ArgumentError('radiotalk: bad config');
    _jokes = jokes;
    _intros = intros;
    _every = every;
    return RadioTalkState(songs: 0, order: const [], pos: 0, last: -1, play: null, rng: Prng(seed).state);
  }

  @override
  RadioTalkState init(Map<String, Object?> config, int seed) => start(
    jokes: config['jokes'] as int,
    intros: config['intros'] as int,
    every: config['every'] as int,
    seed: seed,
  );

  @override
  List<RadioTalkAction> legalActions(RadioTalkState s) => const [RadioTalkAction.song()];

  @override
  RadioTalkState apply(RadioTalkState s, RadioTalkAction a) {
    if (_every == 0) throw StateError('radiotalk: init first');
    final songs = s.songs + 1;
    if (songs < _every) {
      return RadioTalkState(songs: songs, order: s.order, pos: s.pos, last: s.last, play: null, rng: s.rng);
    }
    final r = Prng(s.rng);
    var order = s.order;
    var pos = s.pos;
    if (pos >= order.length) {
      order = r.shuffle([for (var i = 0; i < _jokes; i++) i]);
      if (_jokes > 1 && order[0] == s.last) {
        final t = order[0];
        order[0] = order[_jokes - 1];
        order[_jokes - 1] = t;
      }
      pos = 0;
    }
    final joke = order[pos];
    final intro = r.nextInt(_intros);
    return RadioTalkState(
      songs: 0,
      order: List.unmodifiable(order),
      pos: pos + 1,
      last: joke,
      play: (intro: intro, joke: joke),
      rng: r.state,
    );
  }

  @override
  RadioTalkAction aiAction(RadioTalkState state, int level, Prng ai) => throw UnsupportedError('radiotalk: no opponent');

  @override
  Map<String, Object?>? result(RadioTalkState state) => null;

  @override
  RadioTalkAction actionFromJson(Map<String, Object?> j) {
    if (j['by'] != 'player' || j['op'] != 'song') throw IllegalAction(id, j);
    return const RadioTalkAction.song();
  }

  @override
  Map<String, Object?> stateToJson(RadioTalkState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(Map<String, Object?> r) => r;
}

/// Host breaks of one city: the clips of assets/radio/talk.json (`radio/<city>/<id>.mp3`; v1 clips in `radio/<lang>/`).
class TalkCity {
  const TalkCity({required this.lang, required this.intros, required this.jokes});
  final String lang;
  final List<String> intros, jokes;
}

/// The city entry of a decoded talk.json, or null (unknown city, broken file, empty lists).
TalkCity? talkCity(Object? manifest, String cityId) {
  try {
    final c = ((manifest as Map)['cities'] as Map)[cityId] as Map?;
    if (c == null) return null;
    final intros = (c['intros'] as List).cast<String>(), jokes = (c['jokes'] as List).cast<String>();
    if (intros.isEmpty || jokes.isEmpty) return null;
    return TalkCity(lang: c['lang'] as String, intros: intros, jokes: jokes);
  } catch (_) {
    return null;
  }
}

class TalkSession {
  TalkSession(this.city, {required int everySongs, required int seed}) {
    _state = _rules.start(jokes: city.jokes.length, intros: city.intros.length, every: everySongs, seed: seed);
  }

  final TalkCity city;
  final _rules = RadioTalkRules();
  late RadioTalkState _state;

  /// A song ended: the clips of the break to play now (intro, joke), or null.
  (String, String)? song() {
    _state = _rules.apply(_state, const RadioTalkAction.song());
    final p = _state.play;
    return p == null ? null : (city.intros[p.intro], city.jokes[p.joke]);
  }
}

// specs/radio.md, version 1: the radio sequencer (P0, module `radio`). One `bar` action writes the
// next bar of the tuned station: drum step masks, bass and lead notes and the pad chord, as
// semitones above the station's `root`. Bit-identical to web/src/radio/rules.ts.
import 'package:rules_core/rules_core.dart';

/// Steps per bar (sixteenth notes in 4/4).
const radioSteps = 16;

/// Layer bits of `mask` (spec "Vrstvy").
abstract final class RadioLayer {
  static const kick = 1, clap = 2, hat = 4, bass = 8, pad = 16, lead = 32;
}

/// Generation rules of one station (the P0 part of `radio.stations.<id>`).
class RadioStationRules {
  const RadioStationRules({
    required this.scale,
    required this.degrees,
    required this.keys,
    required this.phrase,
    required this.form,
    required this.fill,
    required this.kick,
    required this.clap,
    required this.hat,
    required this.stab,
    required this.bass,
    required this.lead,
    required this.bassMoves,
    required this.leadTones,
    required this.padTones,
  });

  factory RadioStationRules.fromJson(Map<String, Object?> j) {
    List<int> l(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return RadioStationRules(
      scale: l('scale'),
      degrees: l('degrees'),
      keys: l('keys'),
      phrase: j['phrase'] as int,
      form: l('form'),
      fill: l('fill'),
      kick: l('kick'),
      clap: l('clap'),
      hat: l('hat'),
      stab: l('stab'),
      bass: l('bass'),
      lead: l('lead'),
      bassMoves: l('bassMoves'),
      leadTones: l('leadTones'),
      padTones: l('padTones'),
    );
  }

  final List<int> scale, degrees, keys, form, fill, kick, clap, hat, stab, bass, lead, bassMoves, leadTones, padTones;
  final int phrase;

  bool get valid {
    bool ok16(List<int> a) => a.length == radioSteps;
    bool nonNeg(List<int> a) => a.every((x) => x >= 0);
    return phrase >= 1 &&
        [kick, clap, hat, stab, bass, lead].every(ok16) &&
        [scale, degrees, keys, form, bassMoves, leadTones, padTones].every((a) => a.isNotEmpty) &&
        [degrees, bassMoves, leadTones, padTones].every(nonNeg) &&
        fill.every((i) => i >= 0 && i < radioSteps);
  }
}

class RadioState {
  const RadioState({
    required this.station,
    required this.bar,
    required this.key,
    required this.prog,
    required this.kickPat,
    required this.clapPat,
    required this.hatPat,
    required this.stabPat,
    required this.bassPat,
    required this.leadPat,
    required this.mask,
    required this.chord,
    required this.kick,
    required this.clap,
    required this.hat,
    required this.stab,
    required this.bass,
    required this.lead,
    required this.pad,
    required this.rng,
  });

  final int station, bar, key, kickPat, clapPat, hatPat, stabPat, mask, chord, kick, clap, hat, stab, rng;
  final List<int> prog, bassPat, leadPat, bass, lead, pad;

  RadioState copyWith({
    int? station,
    int? bar,
    int? key,
    List<int>? prog,
    int? kickPat,
    int? clapPat,
    int? hatPat,
    int? stabPat,
    List<int>? bassPat,
    List<int>? leadPat,
    int? mask,
    int? chord,
    int? kick,
    int? clap,
    int? hat,
    int? stab,
    List<int>? bass,
    List<int>? lead,
    List<int>? pad,
    int? rng,
  }) => RadioState(
    station: station ?? this.station,
    bar: bar ?? this.bar,
    key: key ?? this.key,
    prog: prog ?? this.prog,
    kickPat: kickPat ?? this.kickPat,
    clapPat: clapPat ?? this.clapPat,
    hatPat: hatPat ?? this.hatPat,
    stabPat: stabPat ?? this.stabPat,
    bassPat: bassPat ?? this.bassPat,
    leadPat: leadPat ?? this.leadPat,
    mask: mask ?? this.mask,
    chord: chord ?? this.chord,
    kick: kick ?? this.kick,
    clap: clap ?? this.clap,
    hat: hat ?? this.hat,
    stab: stab ?? this.stab,
    bass: bass ?? this.bass,
    lead: lead ?? this.lead,
    pad: pad ?? this.pad,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'station': station,
    'bar': bar,
    'key': key,
    'prog': prog,
    'kickPat': kickPat,
    'clapPat': clapPat,
    'hatPat': hatPat,
    'stabPat': stabPat,
    'bassPat': bassPat,
    'leadPat': leadPat,
    'mask': mask,
    'chord': chord,
    'kick': kick,
    'clap': clap,
    'hat': hat,
    'stab': stab,
    'bass': bass,
    'lead': lead,
    'pad': pad,
    'rng': rng,
  };
}

/// `bar` or `tune` ([station]).
class RadioAction {
  const RadioAction.bar() : op = 'bar', station = null;
  const RadioAction.tune(int this.station) : op = 'tune';

  final String op;
  final int? station;

  Map<String, Object?> toJson() => {'by': 'player', 'op': op, if (station != null) 'station': station};

  @override
  bool operator ==(Object other) => other is RadioAction && other.op == op && other.station == station;
  @override
  int get hashCode => Object.hash(op, station);
  @override
  String toString() => toJson().toString();
}

List<int> _rests() => List.filled(radioSteps, -1);

/// Semitones of scale degree d ≥ 0: scale[d mod L] + 12·floor(d / L).
int radioSemi(List<int> scale, int d) => scale[d % scale.length] + 12 * (d ~/ scale.length);

int _draw(Prng r, List<int> p) {
  var m = 0;
  for (var i = 0; i < radioSteps; i++) {
    if (r.nextInt(100) < p[i]) m |= 1 << i;
  }
  return m;
}

List<int> _notes(Prng r, List<int> p, List<int> moves) {
  final out = _rests();
  for (var i = 0; i < radioSteps; i++) {
    if (r.nextInt(100) < p[i]) out[i] = moves[r.nextInt(moves.length)];
  }
  return out;
}

class RadioRules extends MgRules<RadioState, RadioAction, Map<String, Object?>> {
  @override
  String get id => 'radio';
  @override
  int get specVersion => 1;

  List<RadioStationRules>? _stations;
  List<RadioStationRules> get stations => _stations ?? (throw StateError('radio: init first'));

  RadioState start(List<RadioStationRules> stations, int seed) {
    if (stations.isEmpty || !stations.every((s) => s.valid)) throw ArgumentError('radio: bad config');
    _stations = List.unmodifiable(stations);
    return RadioState(
      station: 0,
      bar: 0,
      key: 0,
      prog: const [0, 0, 0, 0],
      kickPat: 0,
      clapPat: 0,
      hatPat: 0,
      stabPat: 0,
      bassPat: _rests(),
      leadPat: _rests(),
      mask: 0,
      chord: 0,
      kick: 0,
      clap: 0,
      hat: 0,
      stab: 0,
      bass: _rests(),
      lead: _rests(),
      pad: const [],
      rng: Prng(seed).state,
    );
  }

  @override
  RadioState init(Map<String, Object?> config, int seed) => start(
    [for (final s in (config['stations'] as List).cast<Map<String, Object?>>()) RadioStationRules.fromJson(s)],
    seed,
  );

  @override
  List<RadioAction> legalActions(RadioState s) => [
    const RadioAction.bar(),
    for (var i = 0; i < stations.length; i++) RadioAction.tune(i),
  ];

  @override
  RadioState apply(RadioState s, RadioAction a) {
    if (a.op == 'tune') {
      final n = a.station;
      if (n == null || n < 0 || n >= stations.length) throw IllegalAction(id, a);
      // Tuning in joins the song at a random section, in a random key.
      final st = stations[n];
      final r = Prng(s.rng);
      final key = st.keys[r.nextInt(st.keys.length)];
      final bar = st.phrase * r.nextInt(st.form.length);
      return s.copyWith(
        station: n,
        bar: bar,
        key: key,
        mask: 0,
        chord: 0,
        kick: 0,
        clap: 0,
        hat: 0,
        stab: 0,
        bass: _rests(),
        lead: _rests(),
        pad: const [],
        rng: r.state,
      );
    }
    if (a.op != 'bar') throw IllegalAction(id, a);
    final st = stations[s.station];
    final r = Prng(s.rng);
    final n = s.bar % st.phrase;
    final sec = s.bar ~/ st.phrase;
    var key = s.key;
    var prog = s.prog;
    var kickPat = s.kickPat, clapPat = s.clapPat, hatPat = s.hatPat, stabPat = s.stabPat;
    var bassPat = s.bassPat, leadPat = s.leadPat;
    if (n == 0) {
      if (sec % st.form.length == 0) key = st.keys[r.nextInt(st.keys.length)];
      prog = [st.degrees[0], for (var k = 1; k < 4; k++) st.degrees[r.nextInt(st.degrees.length)]];
      kickPat = _draw(r, st.kick);
      clapPat = _draw(r, st.clap);
      hatPat = _draw(r, st.hat);
      stabPat = _draw(r, st.stab);
      bassPat = _notes(r, st.bass, st.bassMoves);
      leadPat = _notes(r, st.lead, st.leadTones);
    }
    final c = prog[n * 4 ~/ st.phrase];
    int semi(int d) => key + radioSemi(st.scale, c + d);
    var fill = 0;
    if (n == st.phrase - 1) {
      for (final i in st.fill) {
        fill |= 1 << i;
      }
    }
    return RadioState(
      station: s.station,
      bar: s.bar + 1,
      key: key,
      prog: List.unmodifiable(prog),
      kickPat: kickPat,
      clapPat: clapPat,
      hatPat: hatPat,
      stabPat: stabPat,
      bassPat: bassPat,
      leadPat: leadPat,
      mask: st.form[sec % st.form.length],
      chord: semi(0),
      kick: kickPat,
      clap: clapPat | fill,
      hat: hatPat,
      stab: stabPat,
      bass: [for (final d in bassPat) d < 0 ? -1 : semi(d)],
      lead: [for (final d in leadPat) d < 0 ? -1 : semi(d)],
      pad: [for (final t in st.padTones) semi(t)],
      rng: r.state,
    );
  }

  @override
  RadioAction aiAction(RadioState state, int level, Prng ai) => throw UnsupportedError('radio: no opponent');

  @override
  Map<String, Object?>? result(RadioState state) => null;

  /// Strict JSON: an unknown op, a non-integer station or `by ≠ player` is illegal.
  @override
  RadioAction actionFromJson(Map<String, Object?> j) {
    if (j['by'] != 'player') throw IllegalAction(id, j);
    switch (j['op']) {
      case 'bar':
        return const RadioAction.bar();
      case 'tune':
        final n = j['station'];
        if (n is! int) throw IllegalAction(id, j);
        return RadioAction.tune(n);
      default:
        throw IllegalAction(id, j);
    }
  }

  @override
  Map<String, Object?> stateToJson(RadioState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(Map<String, Object?> r) => r;
}

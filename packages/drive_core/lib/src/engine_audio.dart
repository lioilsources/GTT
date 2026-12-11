/// Engine and tyre sound, specs/audio.md v1: the P0 module `audio` (virtual gearbox, rpm, load,
/// squeal, rumble), the pure glue of "Ve hře" (output mode, device setting, the step action) and
/// the P2 synthesiser. Pure Dart; the same code as web/src/audio (rules.ts, sound.ts, synth.ts).
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

// ---------- P0

class AudioConfig {
  const AudioConfig({
    required this.gearCms,
    required this.idleRpm,
    required this.maxRpm,
    required this.upLowRpm,
    required this.upHighRpm,
    required this.downRpm,
    required this.revRpm,
    required this.stopCms,
    required this.loadStepPm,
    required this.rpmUpStep,
    required this.rpmDownStep,
    required this.shiftSteps,
    required this.slipMinCms,
    required this.slipFullCms,
    required this.squealMinPm,
    required this.brakePm,
    required this.brakeMinCms,
    required this.attackPm,
    required this.releasePm,
  });

  static const _ints = [
    'idleRpm', 'maxRpm', 'upLowRpm', 'upHighRpm', 'downRpm', 'revRpm', 'stopCms', 'loadStepPm', 'rpmUpStep', //
    'rpmDownStep',
    'shiftSteps',
    'slipMinCms',
    'slipFullCms',
    'squealMinPm',
    'brakePm',
    'brakeMinCms',
    'attackPm',
    'releasePm',
  ];

  /// Throws [ArgumentError] when a field is missing or not an integer, or the spec's "init selže" list.
  factory AudioConfig.fromJson(Map<String, Object?> j) {
    final g = j['gearCms'];
    if (g is! List || g.any((x) => x is! int)) throw ArgumentError('audio: bad config');
    for (final k in _ints) {
      if (j[k] is! int) throw ArgumentError('audio: bad config');
    }
    int i(String k) => j[k]! as int;
    return AudioConfig(
      gearCms: List.unmodifiable(g.cast<int>()),
      idleRpm: i('idleRpm'),
      maxRpm: i('maxRpm'),
      upLowRpm: i('upLowRpm'),
      upHighRpm: i('upHighRpm'),
      downRpm: i('downRpm'),
      revRpm: i('revRpm'),
      stopCms: i('stopCms'),
      loadStepPm: i('loadStepPm'),
      rpmUpStep: i('rpmUpStep'),
      rpmDownStep: i('rpmDownStep'),
      shiftSteps: i('shiftSteps'),
      slipMinCms: i('slipMinCms'),
      slipFullCms: i('slipFullCms'),
      squealMinPm: i('squealMinPm'),
      brakePm: i('brakePm'),
      brakeMinCms: i('brakeMinCms'),
      attackPm: i('attackPm'),
      releasePm: i('releasePm'),
    )..check();
  }

  final List<int> gearCms;
  final int idleRpm, maxRpm, upLowRpm, upHighRpm, downRpm, revRpm, stopCms;
  final int loadStepPm, rpmUpStep, rpmDownStep, shiftSteps;
  final int slipMinCms, slipFullCms, squealMinPm, brakePm, brakeMinCms, attackPm, releasePm;

  void check() {
    Never bad() => throw ArgumentError('audio: bad config');
    if (gearCms.isEmpty) bad();
    var prev = 0;
    for (final g in gearCms) {
      if (g <= prev) bad();
      prev = g;
    }
    if (idleRpm < 0 || idleRpm >= maxRpm) bad();
    if (downRpm >= upLowRpm || upLowRpm > upHighRpm || upHighRpm > maxRpm) bad();
    if (slipMinCms >= slipFullCms) bad();
    if (squealMinPm < 0 || squealMinPm > 1000 || brakePm < 0 || brakePm > 1000) bad();
    if (loadStepPm < 1 || rpmUpStep < 1 || rpmDownStep < 1 || attackPm < 1 || releasePm < 1 || shiftSteps < 0) bad();
  }

  Map<String, Object?> toJson() => {
    'gearCms': gearCms,
    'idleRpm': idleRpm,
    'maxRpm': maxRpm,
    'upLowRpm': upLowRpm,
    'upHighRpm': upHighRpm,
    'downRpm': downRpm,
    'revRpm': revRpm,
    'stopCms': stopCms,
    'loadStepPm': loadStepPm,
    'rpmUpStep': rpmUpStep,
    'rpmDownStep': rpmDownStep,
    'shiftSteps': shiftSteps,
    'slipMinCms': slipMinCms,
    'slipFullCms': slipFullCms,
    'squealMinPm': squealMinPm,
    'brakePm': brakePm,
    'brakeMinCms': brakeMinCms,
    'attackPm': attackPm,
    'releasePm': releasePm,
  };
}

class AudioState {
  AudioState({
    this.gear = 1,
    this.rpm = 0,
    this.load = 0,
    this.shift = 0,
    this.squeal = 0,
    this.rumble = 0,
    this.last = '',
  });

  int gear, rpm, load, shift, squeal, rumble;

  /// `''`, `'up'` or `'down'`.
  String last;

  AudioState copy() =>
      AudioState(gear: gear, rpm: rpm, load: load, shift: shift, squeal: squeal, rumble: rumble, last: last);

  Map<String, Object?> toJson() => {
    'gear': gear,
    'rpm': rpm,
    'load': load,
    'shift': shift,
    'squeal': squeal,
    'rumble': rumble,
    'last': last,
  };
}

class AudioAction {
  const AudioAction({
    this.speedCms = 0,
    this.throttlePm = 0,
    this.slipCms = 0,
    this.brake = false,
    this.surface = 'asphalt',
  });

  final int speedCms, throttlePm, slipCms;
  final bool brake;
  final String surface;

  Map<String, Object?> toJson() => {
    'by': 'player',
    'op': 'step',
    'speedCms': speedCms,
    'throttlePm': throttlePm,
    'slipCms': slipCms,
    'brake': brake,
    'surface': surface,
  };
}

/// Engine character of one car (tuning `engine_audio.classes` / `engine_audio.cars`).
class EngineProfile {
  const EngineProfile({
    required this.kind,
    required this.cyl,
    required this.idleRpm,
    required this.maxRpm,
    required this.gears,
    required this.pitch,
    required this.rough,
    required this.tone,
    required this.gain,
  });

  factory EngineProfile.fromJson(Map<String, Object?> j) => EngineProfile(
    kind: j['kind'] == 'electric' || j['kind'] == 'none' ? j['kind']! as String : 'piston',
    cyl: j['cyl']! as int,
    idleRpm: j['idle_rpm']! as int,
    maxRpm: j['max_rpm']! as int,
    gears: j['gears']! as int,
    pitch: (j['pitch']! as num).toDouble(),
    rough: (j['rough']! as num).toDouble(),
    tone: (j['tone']! as num).toDouble(),
    gain: (j['gain']! as num).toDouble(),
  );

  /// `piston`, `electric` or `none`.
  final String kind;
  final int cyl, idleRpm, maxRpm, gears;
  final double pitch, rough, tone, gain;
}

/// Profile of a car: `engine_audio.cars.<id>`, else its class, else `sedan` (spec "Config").
EngineProfile engineProfile(Tuning t, String carId, String carClass) {
  final cars = t.engineAudio.cars.toJson(), classes = t.engineAudio.classes.toJson();
  final raw = cars[carId] ?? classes[carClass] ?? classes['sedan'];
  return EngineProfile.fromJson((raw! as Map).cast<String, Object?>());
}

/// The P0 config of the driven car ([topSpeed] m/s after garage upgrades).
AudioConfig audioConfig(Tuning t, EngineProfile p, double topSpeed) {
  final e = t.engineAudio, hz = t.drive.stepHz;
  final topCms = (topSpeed * 100).round();
  int perStep(num total, double s) => math.max(1, (total / (s * hz)).round());
  return AudioConfig(
    gearCms: [
      for (var g = 1; g <= p.gears; g++)
        math.max(1, (topCms * e.topMargin * math.pow(g / p.gears, e.gearCurve)).round()),
    ],
    idleRpm: p.idleRpm,
    maxRpm: p.maxRpm,
    upLowRpm: (e.upLow * p.maxRpm).round(),
    upHighRpm: (e.upHigh * p.maxRpm).round(),
    downRpm: (e.down * p.maxRpm).round(),
    revRpm: (e.rev * p.maxRpm).round(),
    stopCms: (e.stopMps * 100).round(),
    loadStepPm: perStep(1000, e.loadS),
    rpmUpStep: perStep(p.maxRpm, e.rpmUpS),
    rpmDownStep: perStep(p.maxRpm, e.rpmDownS),
    shiftSteps: (e.shiftS * hz).round(),
    slipMinCms: (t.skids.minSlipMps * 100).round(),
    slipFullCms: (e.fullSlipMps * 100).round(),
    squealMinPm: (e.squealMin * 1000).round(),
    brakePm: (e.brakeSqueal * 1000).round(),
    brakeMinCms: (t.skids.brakeMinMps * 100).round(),
    attackPm: perStep(1000, e.attackS),
    releasePm: perStep(1000, e.releaseS),
  );
}

int _clamp(int x, int lo, int hi) => math.min(hi, math.max(lo, x));
int _approach(int x, int target, int up, int down) =>
    x < target ? math.min(target, x + up) : math.max(target, x - down);

/// One step (spec "Pravidla step"); mutates and returns [s].
AudioState audioStep(AudioConfig c, AudioState s, AudioAction a) {
  s
    ..last = ''
    ..shift = math.max(0, s.shift - 1);
  s.load += _clamp(a.throttlePm - s.load, -c.loadStepPm, c.loadStepPm);
  final v = a.speedCms.abs(), gears = c.gearCms.length;
  int r(int g) => (v * c.maxRpm) ~/ c.gearCms[g - 1];
  if (v < c.stopCms || a.speedCms < 0) {
    s.gear = 1;
  } else if (s.shift == 0) {
    final up = c.upLowRpm + ((c.upHighRpm - c.upLowRpm) * s.load) ~/ 1000;
    if (s.gear < gears && r(s.gear) >= up) {
      s
        ..gear += 1
        ..last = 'up'
        ..shift = c.shiftSteps;
    } else if (s.gear > 1 && r(s.gear) < c.downRpm) {
      s
        ..gear -= 1
        ..last = 'down'
        ..shift = c.shiftSteps;
    }
  }
  final launch = s.gear == 1 ? c.idleRpm + ((c.revRpm - c.idleRpm) * s.load) ~/ 1000 : c.idleRpm;
  final target = math.min(v < c.stopCms ? launch : math.max(launch, r(s.gear)), c.maxRpm);
  s.rpm += _clamp(target - s.rpm, -c.rpmDownStep, c.rpmUpStep);
  var sq = 0;
  if (a.slipCms >= c.slipMinCms) {
    final span = c.slipFullCms - c.slipMinCms;
    sq = c.squealMinPm + ((1000 - c.squealMinPm) * math.min(a.slipCms - c.slipMinCms, span)) ~/ span;
  }
  if (a.brake && v > c.brakeMinCms) sq = math.max(sq, c.brakePm);
  final hard = a.surface == 'asphalt';
  s
    ..squeal = _approach(s.squeal, hard ? sq : 0, c.attackPm, c.releasePm)
    ..rumble = _approach(s.rumble, hard ? 0 : sq, c.attackPm, c.releasePm);
  return s;
}

class AudioRules extends MgRules<AudioState, AudioAction, Map<String, Object?>> {
  @override
  String get id => 'audio';
  @override
  int get specVersion => 1;

  AudioConfig? _cfg;
  AudioConfig get config => _cfg ?? (throw StateError('audio: init first'));

  @override
  AudioState init(Map<String, Object?> config, int seed) => initWith(AudioConfig.fromJson(config));

  AudioState initWith(AudioConfig c) {
    c.check();
    _cfg = c;
    return AudioState(rpm: c.idleRpm);
  }

  @override
  List<AudioAction> legalActions(AudioState s) => const [AudioAction()];

  @override
  AudioState apply(AudioState state, AudioAction a) {
    if (a.throttlePm < 0 || a.throttlePm > 1000 || a.slipCms < 0 || a.surface.isEmpty) {
      throw IllegalAction(id, a.toJson());
    }
    return audioStep(config, state.copy(), a);
  }

  @override
  AudioAction aiAction(AudioState state, int level, Prng ai) => throw UnsupportedError('audio: no opponent');

  @override
  Map<String, Object?>? result(AudioState state) => null;

  @override
  AudioAction actionFromJson(Map<String, Object?> j) {
    if (j['by'] != 'player' ||
        j['op'] != 'step' ||
        j['speedCms'] is! int ||
        j['throttlePm'] is! int ||
        j['slipCms'] is! int ||
        j['brake'] is! bool ||
        j['surface'] is! String) {
      throw IllegalAction(id, j);
    }
    return AudioAction(
      speedCms: j['speedCms']! as int,
      throttlePm: j['throttlePm']! as int,
      slipCms: j['slipCms']! as int,
      brake: j['brake']! as bool,
      surface: j['surface']! as String,
    );
  }

  @override
  Map<String, Object?> stateToJson(AudioState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(Map<String, Object?> r) => r;
}

// ---------- P1 glue

enum EngineOutput { play, duck, pause }

/// pause: the world stands or the app is in the background; duck: the radio speaks; play otherwise.
EngineOutput engineOutput({required bool paused, required bool hidden, required bool talking}) {
  if (paused || hidden) return EngineOutput.pause;
  return talking ? EngineOutput.duck : EngineOutput.play;
}

class SoundPrefs {
  const SoundPrefs({required this.engine, required this.engineVolume, required this.tyres, required this.tyresVolume});

  factory SoundPrefs.defaults(TuningEngineAudio t) =>
      SoundPrefs(engine: true, engineVolume: t.engineVolume, tyres: true, tyresVolume: t.tyresVolume);

  final bool engine, tyres;
  final double engineVolume, tyresVolume;

  SoundPrefs copyWith({bool? engine, double? engineVolume, bool? tyres, double? tyresVolume}) => SoundPrefs(
    engine: engine ?? this.engine,
    engineVolume: engineVolume ?? this.engineVolume,
    tyres: tyres ?? this.tyres,
    tyresVolume: tyresVolume ?? this.tyresVolume,
  );

  @override
  bool operator ==(Object other) =>
      other is SoundPrefs &&
      other.engine == engine &&
      other.engineVolume == engineVolume &&
      other.tyres == tyres &&
      other.tyresVolume == tyresVolume;

  @override
  int get hashCode => Object.hash(engine, engineVolume, tyres, tyresVolume);

  @override
  String toString() => serializeSoundPrefs(this);
}

/// Reads the setting text; an unreadable text or field is the default, volumes are clamped to 0..1.
SoundPrefs parseSoundPrefs(String? text, TuningEngineAudio t) {
  final d = SoundPrefs.defaults(t);
  if (text == null) return d;
  try {
    final j = jsonDecode(text);
    if (j is! Map) return d;
    double vol(Object? v, double def) => v is num && v.isFinite ? v.toDouble().clamp(0.0, 1.0) : def;
    return SoundPrefs(
      engine: j['engine'] is bool ? j['engine'] as bool : d.engine,
      engineVolume: vol(j['engineVolume'], d.engineVolume),
      tyres: j['tyres'] is bool ? j['tyres'] as bool : d.tyres,
      tyresVolume: vol(j['tyresVolume'], d.tyresVolume),
    );
  } catch (_) {
    return d;
  }
}

String serializeSoundPrefs(SoundPrefs p) =>
    jsonEncode({'engine': p.engine, 'engineVolume': p.engineVolume, 'tyres': p.tyres, 'tyresVolume': p.tyresVolume});

/// The step action from what the car did in its last drive step (spec "Akce"); [power] =
/// `spec.power × powerScale`.
AudioAction audioAction({
  required double forwardSpeed,
  required double accel,
  required double power,
  required bool fullThrottle,
  required double rearSlip,
  required bool braking,
  required String surface,
}) {
  final throttle = fullThrottle
      ? 1000
      : accel > 0 && power > 0
      ? math.min(1000, (1000 * accel / power).floor())
      : 0;
  return AudioAction(
    speedCms: (forwardSpeed * 100).floor(),
    throttlePm: math.max(0, throttle),
    slipCms: math.max(0, (rearSlip * 100).floor()),
    brake: braking,
    surface: surface,
  );
}

// ---------- P2 synthesiser

const _tau = math.pi * 2;

/// Samples between retunes of the body resonances.
const _resEvery = 64;
const _engineLevel = 3.0;

class _Res {
  const _Res(this.g, this.a1, this.a2);
  final double g, a1, a2;
}

/// Two-pole resonator at [f] Hz with quality [q]; gain normalised to ~1 at the peak.
_Res _resonator(double f, double q, double sr) {
  final w = _tau * math.min(f, sr * 0.45) / sr;
  final r = math.exp(-w / (2 * q));
  return _Res((1 - r * r) * 0.5, 2 * r * math.cos(w), r * r);
}

/// The synthesiser of specs/audio.md "Zvuk" (P2), mono; the same arithmetic as web/src/audio/synth.ts.
class EngineSynth {
  EngineSynth(this.rate, EngineProfile profile, {required this.master, required double smoothS})
    : _profile = profile,
      _maxRpm = math.max(1, profile.maxRpm).toDouble(),
      _k = 1 - math.exp(-1 / (rate * smoothS)),
      _rumC = 1 - math.exp(-_tau * 150 / rate) {
    _kRun = _k;
    _cylinders(profile);
    _rpm = _tRpm = profile.idleRpm.toDouble();
  }

  final double rate;
  final double master;
  EngineProfile _profile;
  double _maxRpm;
  final List<double> _cylVar = [];
  final double _k;
  late double _kRun;
  final double _rumC;
  double _rpm = 0, _load = 0, _sq = 0, _rum = 0, _engineVol = 0, _tyresVol = 0, _run = 0;
  double _tRpm = 0, _tLoad = 0, _tSq = 0, _tRum = 0, _tEngineVol = 0, _tTyresVol = 0, _tRun = 1;
  double _phase = 0, _amp = 1, _lp1 = 0, _lp2 = 0, _r1a = 0, _r1b = 0, _r2a = 0, _r2b = 0, _lpC = 0;
  int _cyl = 0, _resCount = 0;
  _Res _tune1 = const _Res(0, 0, 0), _tune2 = const _Res(0, 0, 0);
  double _sqPhase = 0, _walk = 0, _roughLp = 0, _hissLp = 0, _rum1 = 0, _rum2 = 0;
  int _rng = 1;

  /// xorshift32 → [0, 1).
  double _rand() {
    var x = _rng;
    x = (x ^ (x << 13)) & 0xFFFFFFFF;
    x ^= x >> 17;
    x = (x ^ (x << 5)) & 0xFFFFFFFF;
    _rng = x;
    return x / 4294967296;
  }

  void _cylinders(EngineProfile p) {
    _cylVar.clear();
    for (var i = 0; i < math.max(1, p.cyl); i++) {
      _cylVar.add(_rand());
    }
    _cyl = 0;
  }

  /// A new car: its profile; rpm keeps gliding from where it is.
  void setProfile(EngineProfile p) {
    _profile = p;
    _maxRpm = math.max(1, p.maxRpm).toDouble();
    _cylinders(p);
  }

  void set({required int rpm, required int load, required int shift, required int squeal, required int rumble}) {
    _tRpm = rpm.toDouble();
    _tLoad = load / 1000 * (shift > 0 ? 0.25 : 1);
    _tSq = squeal / 1000;
    _tRum = rumble / 1000;
  }

  void setVolumes(double engine, double tyres) {
    _tEngineVol = engine;
    _tTyresVol = tyres;
  }

  /// Run (1) or fade to silence over [fadeS] (0).
  void setRunning(bool on, [double fadeS = 0]) {
    _tRun = on ? 1 : 0;
    _kRun = fadeS > 0 ? 1 - math.exp(-1 / (rate * fadeS / 4)) : 1;
  }

  /// True when faded out: the caller may stop calling [render].
  bool get silent => _tRun == 0 && _run < 1e-4 && _hitsOn == 0;

  // Impact voices (specs/audio.md "Rána", tank specs/ram.md): up to four at once.
  final List<_Hit> _hits = List.generate(4, (_) => _Hit());
  int _hitRng = 7, _hitsOn = 0;
  double _hitLp = 0, _hitHp = 0, _hitPrev = 0;

  /// A thump of strength [a] (0…1) now; it goes to the tyre branch (tyre volume and toggle).
  void impact(double a) {
    if (a <= 0) return;
    var v = _hits.first;
    for (final h in _hits) {
      if (h.t < 0) {
        v = h;
        break;
      }
      if (h.t > v.t) v = h;
    }
    if (v.t < 0) _hitsOn++;
    v
      ..t = 0
      ..a = a;
  }

  double _hitNoise() {
    var x = _hitRng;
    x = (x ^ (x << 13)) & 0xFFFFFFFF;
    x ^= x >> 17;
    x = (x ^ (x << 5)) & 0xFFFFFFFF;
    _hitRng = x;
    return x / 4294967296 * 2 - 1;
  }

  /// One sample of the impact voices.
  double _impactSample(double sr) {
    if (_hitsOn == 0) return 0;
    var out = 0.0;
    for (final h in _hits) {
      if (h.t < 0) continue;
      final t = h.t;
      out += h.a * math.sin(_tau * 70 * t) * math.exp(-t / 0.09);
      h.t += 1 / sr;
      if (h.t >= 0.25) {
        h.t = -1;
        _hitsOn--;
      }
    }
    final n = _hitNoise();
    _hitLp += (n - _hitLp) * (1 - math.exp(-_tau * 400 / sr));
    final hp = n - _hitPrev + _hitHp * math.exp(-_tau * 2000 / sr);
    _hitPrev = n;
    _hitHp = hp;
    for (final h in _hits) {
      if (h.t < 0) continue;
      out += h.a * (_hitLp * 3 * math.exp(-h.t / 0.06) + 0.3 * _hitHp * math.exp(-h.t / 0.02));
    }
    return out;
  }

  void render(Float32List out, int n, [int offset = 0]) {
    final p = _profile, k = _k, sr = rate;
    final piston = p.kind == 'piston', electric = p.kind == 'electric';
    for (var i = 0; i < n; i++) {
      _rpm += (_tRpm - _rpm) * k;
      _load += (_tLoad - _load) * k;
      _sq += (_tSq - _sq) * k;
      _rum += (_tRum - _rum) * k;
      _engineVol += (_tEngineVol - _engineVol) * k;
      _tyresVol += (_tTyresVol - _tyresVol) * k;
      _run += (_tRun - _run) * _kRun;
      final l = _load, r = math.max(0.0, _rpm) / _maxRpm;
      final noise = _rand() * 2 - 1;
      var eng = 0.0;
      if (piston) {
        final f = math.max(0.0, _rpm) / 60 * (p.cyl / 2) * p.pitch;
        _phase += f / sr;
        var kick = 0.0;
        if (_phase >= 1) {
          _phase -= _phase.floorToDouble();
          _cyl = (_cyl + 1) % _cylVar.length;
          _amp = 1 - p.rough * (0.5 * _cylVar[_cyl] + 0.5 * _rand());
          kick = _amp * math.sqrt(30 / math.max(f, 30));
        }
        if (_resCount-- <= 0) {
          _resCount = _resEvery;
          _lpC = 1 - math.exp(-_tau * p.tone * (1500 + 3000 * r) / sr);
          _tune1 = _resonator(p.tone * (220 + 260 * r), 4, sr);
          _tune2 = _resonator(p.tone * (650 + 1400 * r * (0.5 + 0.5 * l)), 3, sr);
        }
        final pulse = _amp * (math.exp(-12 * _phase) - (1 - math.exp(-12)) / 12);
        final x = kick + noise * (0.03 + 0.12 * l) * (0.3 + r);
        final r1 = _tune1, r2 = _tune2;
        final y1 = r1.g * x + r1.a1 * _r1a - r1.a2 * _r1b;
        _r1b = _r1a;
        _r1a = y1;
        final y2 = r2.g * x + r2.a1 * _r2a - r2.a2 * _r2b;
        _r2b = _r2a;
        _r2a = y2;
        final v = 0.15 * pulse + y1 + (1.5 + l) * y2;
        final c = _lpC;
        _lp1 += (v - _lp1) * c;
        _lp2 += (_lp1 - _lp2) * c;
        eng = _engineLevel * _lp2 * p.gain * (0.7 + 0.3 * l) * (0.85 + 0.15 * r);
      } else if (electric) {
        final f = math.max(0.0, _rpm) / 60 * p.pitch;
        _phase += f / sr;
        if (_phase >= 1) _phase -= _phase.floorToDouble();
        final w = math.sin(_tau * _phase) + 0.3 * math.sin(2 * _tau * _phase) + noise * 0.05;
        eng = 0.45 * w * p.gain * (0.15 + 0.85 * l) * math.min(1.0, 20 * r);
      }
      var tyres = 0.0;
      if (_sq > 1e-4) {
        _walk = math.max(-120.0, math.min(120.0, _walk + (_rand() * 2 - 1) * 6));
        _sqPhase += (1100 + 400 * _sq + _walk) / sr;
        if (_sqPhase >= 1) _sqPhase -= _sqPhase.floorToDouble();
        final ph = _tau * _sqPhase;
        final tone = math.sin(ph) + 0.4 * math.sin(2 * ph + 0.3) + 0.15 * math.sin(3 * ph + 1.1);
        _roughLp += (noise - _roughLp) * 0.005;
        final am = math.max(0.25, math.min(1.2, 0.75 + 2.5 * _roughLp));
        _hissLp += (noise - _hissLp) * 0.3;
        tyres += _sq * math.sqrt(_sq) * (tone * am * 0.5 + (noise - _hissLp) * 0.2);
      }
      if (_rum > 1e-4) {
        final c = _rumC;
        _rum1 += (noise - _rum1) * c;
        _rum2 += (_rum1 - _rum2) * c;
        tyres += _rum2 * _rum * 4;
      }
      tyres += _impactSample(sr);
      final x = master * _run * (eng * _engineVol + tyres * _tyresVol);
      final y = x * (27 + x * x) / (27 + 9 * x * x);
      out[offset + i] = y > 1
          ? 1
          : y < -1
          ? -1
          : y;
    }
  }
}

/// One impact voice: time since its start (s, −1 = idle) and strength.
class _Hit {
  double t = -1;
  double a = 0;
}

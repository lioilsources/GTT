// specs/radio.md "Zvuk" (P2): the synthesiser behind the sequencer, a port of
// web/src/radio/synth.ts. Pure Dart (runs in the radio isolate of the app and in tests); nothing
// allocates per sample, only once per bar (rules.apply).
import 'dart:math' as math;
import 'dart:typed_data';

import 'rules.dart';

/// Sound of one station (the P2 part of `radio.stations.<id>`).
class RadioSound {
  const RadioSound({
    required this.bpm,
    required this.swing,
    required this.root,
    required this.padOctave,
    required this.leadOctave,
    required this.leadWave,
    required this.bassWave,
    required this.snare,
    required this.kickLevel,
    required this.kickDecay,
    required this.clapLevel,
    required this.hatLevel,
    required this.hatOpen,
    required this.bassLevel,
    required this.bassCutoff,
    required this.bassEnv,
    required this.bassLen,
    required this.padLevel,
    required this.padCutoff,
    required this.padAttack,
    required this.padLen,
    required this.leadLevel,
    required this.leadCutoff,
    required this.leadLen,
    required this.delayMix,
    required this.reverbMix,
    required this.pump,
    required this.gainDb,
  });

  final int bpm, swing, root, padOctave, leadOctave, leadWave, bassWave;
  final bool snare;
  final double kickLevel, kickDecay, clapLevel, hatLevel, hatOpen, bassLevel, bassCutoff, bassEnv, bassLen;
  final double padLevel, padCutoff, padAttack, padLen, leadLevel, leadCutoff, leadLen, delayMix, reverbMix, pump, gainDb;
}

class RadioStation {
  const RadioStation({required this.id, required this.rules, required this.sound});
  final String id;
  final RadioStationRules rules;
  final RadioSound sound;
}

/// Mixer numbers shared by all stations (`radio.*`).
class RadioMix {
  const RadioMix({
    required this.fadeS,
    required this.pauseFadeS,
    required this.ceilingDb,
    required this.masterDb,
    required this.reverbSize,
    required this.reverbDamp,
  });
  final double fadeS, pauseFadeS, ceilingDb, masterDb, reverbSize, reverbDamp;
}

const _tau = math.pi * 2;
double _midiHz(num m) => 440 * math.pow(2, (m - 69) / 12).toDouble();
double _dbGain(double db) => math.pow(10, db / 20).toDouble();

/// Per-sample multiplier that decays to 1/e in [s] seconds.
double _decay(double s, double sr) => s <= 0 ? 0 : math.exp(-1 / (s * sr));

double _tanh(double x) {
  if (x > 20) return 1;
  if (x < -20) return -1;
  final e = math.exp(2 * x);
  return (e - 1) / (e + 1);
}

/// Fast deterministic white noise in [-1, 1) (sound only, not the rules PRNG).
class _Noise {
  int _x = 0x2545f491;
  double next() {
    var x = _x;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= x >> 17;
    x ^= (x << 5) & 0xFFFFFFFF;
    _x = x;
    return x.toSigned(32) / 2147483648;
  }
}

double _blep(double t, double dt) {
  if (t < dt) {
    t /= dt;
    return t + t - t * t - 1;
  }
  if (t > 1 - dt) {
    t = (t - 1) / dt;
    return t * t + t + t + 1;
  }
  return 0;
}

/// Band-limited oscillator: 0 sine, 1 triangle, 2 saw, 3 square.
double _osc(int wave, double ph, double dt) {
  switch (wave) {
    case 0:
      return math.sin(_tau * ph);
    case 1:
      return ph < 0.5 ? 4 * ph - 1 : 3 - 4 * ph;
    case 2:
      return 2 * ph - 1 - _blep(ph, dt);
    default:
      var v = ph < 0.5 ? 1.0 : -1.0;
      v += _blep(ph, dt);
      final p2 = ph + 0.5 >= 1 ? ph - 0.5 : ph + 0.5;
      v -= _blep(p2, dt);
      return v;
  }
}

/// Topology-preserving state variable filter (Zavalishin).
class _Svf {
  double _ic1 = 0, _ic2 = 0, _a1 = 0, _a2 = 0, _a3 = 0, _k = 1;
  double low = 0, band = 0, high = 0;

  void set(double fc, double q, double sr) {
    final g = math.tan(math.pi * math.min(fc, sr * 0.45) / sr);
    _k = 1 / q;
    _a1 = 1 / (1 + g * (g + _k));
    _a2 = g * _a1;
    _a3 = g * _a2;
  }

  void run(double x) {
    final v3 = x - _ic2;
    final v1 = _a1 * _ic1 + _a2 * v3;
    final v2 = _ic2 + _a2 * _ic1 + _a3 * v3;
    _ic1 = 2 * v1 - _ic1;
    _ic2 = 2 * v2 - _ic2;
    low = v2;
    band = v1;
    high = x - _k * v1 - v2;
  }
}

class _Kick {
  _Kick(this.sr) : _tailK = _decay(0.001, sr);
  final double sr;
  final double _tailK;
  double _ph = 0, _amp = 0, _pitch = 0, _click = 0, _ampK = 0, _pitchK = 0, _clickK = 0, _last = 0, _tail = 0;

  void trigger(double vel, double decayS) {
    // The previous hit's last sample dies in 1 ms instead of jumping to zero (no click).
    _tail = _last;
    _amp = vel;
    _pitch = 1;
    _click = vel * 0.5;
    _ph = 0;
    _ampK = _decay(decayS, sr);
    _pitchK = _decay(0.03, sr);
    _clickK = _decay(0.002, sr);
  }

  double run(_Noise n) {
    _tail *= _tailK;
    if (_amp < 1e-4) return _last = _tail;
    final f = 48 + 110 * _pitch;
    _ph += f / sr;
    if (_ph >= 1) _ph -= 1;
    final v = _tanh(1.6 * math.sin(_tau * _ph)) * _amp + n.next() * _click + _tail;
    _amp *= _ampK;
    _pitch *= _pitchK;
    _click *= _clickK;
    return _last = v;
  }
}

/// Clap (three quick bursts through a band-pass) or snare (noise + tone).
class _Clap {
  _Clap(this.sr) {
    _bp.set(1300, 1.2, sr);
    _hp.set(1800, 0.7, sr);
  }
  final double sr;
  final _bp = _Svf(), _hp = _Svf();
  int _t = 0;
  double _amp = 0, _tone = 0, _ph = 0, _ampK = 0, _toneK = 0;
  bool _snare = false;

  void trigger(double vel, bool snare) {
    _snare = snare;
    _t = 0;
    _amp = vel;
    _tone = snare ? vel * 0.9 : 0;
    _ph = 0;
    _ampK = _decay(snare ? 0.11 : 0.13, sr);
    _toneK = _decay(0.045, sr);
  }

  double run(_Noise n) {
    if (_amp < 1e-4) return 0;
    final ms = _t++ * 1000 / sr;
    double v;
    if (_snare) {
      _hp.run(n.next());
      _ph += 185 / sr;
      if (_ph >= 1) _ph -= 1;
      v = _hp.high * _amp * 0.8 + math.sin(_tau * _ph) * _tone;
      _tone *= _toneK;
    } else {
      _bp.run(n.next());
      final m = ms % 10;
      final burst = ms < 30 ? (m < 1 ? 1.0 : math.exp(-m / 2.5)) : 1.0;
      v = _bp.band * _amp * burst * 2.2;
    }
    _amp *= _ampK;
    return v;
  }
}

class _Hat {
  _Hat(this.sr) {
    _hp.set(7600, 0.9, sr);
  }
  final double sr;
  final _hp = _Svf();
  double _amp = 0, _ampK = 0;

  void trigger(double vel, double decayS) {
    _amp = vel;
    _ampK = _decay(decayS, sr);
  }

  double run(_Noise n) {
    if (_amp < 1e-4) return 0;
    _hp.run(n.next());
    final v = _hp.high * _amp;
    _amp *= _ampK;
    return v;
  }
}

/// Mono synth voice with a filter envelope (bass and lead).
class _Mono {
  _Mono(this.sr);
  final double sr;
  final _lp = _Svf();
  double _ph = 0, _sub = 0, _hz = 0, _amp = 0, _target = 0, _env = 0, _envK = 0, _gate = 0;
  int _ctl = 0;

  void trigger(int midi, double gateSamples, double envS) {
    _hz = _midiHz(midi);
    _target = 1;
    _env = 1;
    _gate = gateSamples;
    _envK = _decay(envS, sr);
  }

  double run(int wave, double cutoff, double envAmt, double q, double subMix) {
    if (_gate > 0) {
      _gate--;
      if (_gate <= 0) _target = 0;
    }
    // ~2 ms attack, ~25 ms release: no clicks at note edges.
    _amp += (_target - _amp) * (_target > _amp ? 0.012 : 0.0018);
    if (_amp < 1e-5 && _target == 0) return 0;
    final dt = _hz / sr;
    _ph += dt;
    if (_ph >= 1) _ph -= 1;
    _sub += dt * 0.5;
    if (_sub >= 1) _sub -= 1;
    if ((_ctl++ & 15) == 0) _lp.set(cutoff * (1 + envAmt * _env), q, sr);
    _env *= _envK;
    _lp.run(_osc(wave, _ph, dt) + subMix * math.sin(_tau * _sub));
    return _lp.low * _amp;
  }
}

/// Chord pad: two detuned saws per note, stereo; held chords swell, stabs pluck and release.
class _Pad {
  _Pad(this.sr) : _offK = _decay(0.25, sr), _stabK = _decay(0.12, sr), _envK = _decay(0.12, sr);
  final double sr;
  final _ph = Float64List(16), _hz = Float64List(16);
  final double _offK, _stabK, _envK;
  final _lpL = _Svf(), _lpR = _Svf();
  int _count = 0, _gate = -1, _ctl = 0;
  double _amp = 0, _atk = 0, _relK = 0, _env = 0, _lfo = 0;
  bool _release = false;
  double outL = 0, outR = 0;

  void _notes(List<int> midis) {
    _release = false;
    if (_amp < 1e-3) _amp = 0;
    _count = math.min(8, midis.length);
    for (var i = 0; i < _count; i++) {
      final f = _midiHz(midis[i]);
      _hz[2 * i] = f * 0.9965;
      _hz[2 * i + 1] = f * 1.0035;
    }
  }

  void chord(List<int> midis, double attackS) {
    _notes(midis);
    _gate = -1;
    _atk = 1 / math.max(1, attackS * sr);
  }

  void stab(List<int> midis, double gateSamples) {
    _notes(midis);
    _gate = math.max(1, gateSamples.round());
    _atk = 1 / (0.004 * sr);
    _env = 1;
  }

  void off() {
    _release = true;
    _relK = _offK;
  }

  void run(double cutoff) {
    if (_count == 0) {
      outL = outR = 0;
      return;
    }
    if (_gate > 0 && --_gate == 0) {
      _release = true;
      _relK = _stabK;
    }
    if (_release) {
      _amp *= _relK;
      if (_amp < 1e-4) {
        _count = 0;
        _amp = 0;
        outL = outR = 0;
        return;
      }
    } else if (_amp < 1) {
      _amp = math.min(1, _amp + _atk);
    }
    _env *= _envK;
    var l = 0.0, r = 0.0;
    for (var i = 0; i < _count * 2; i++) {
      final dt = _hz[i] / sr;
      var p = _ph[i] + dt;
      if (p >= 1) p -= 1;
      _ph[i] = p;
      final v = 2 * p - 1 - _blep(p, dt);
      if (i & 1 == 1) {
        r += v;
      } else {
        l += v;
      }
    }
    if ((_ctl++ & 31) == 0) {
      _lfo += 32 * 0.08 / sr;
      if (_lfo >= 1) _lfo -= 1;
      final c = cutoff * (1 + 0.35 * math.sin(_tau * _lfo) + 2 * _env);
      _lpL.set(c, 0.8, sr);
      _lpR.set(c * 1.04, 0.8, sr);
    }
    final g = _amp * 0.5 / math.sqrt(_count);
    _lpL.run(l);
    _lpR.run(r);
    outL = _lpL.low * g;
    outR = _lpR.low * g;
  }
}

class _Comb {
  _Comb(int len) : _buf = Float32List(len);
  final Float32List _buf;
  int _i = 0;
  double _store = 0;
  double run(double x, double fb, double damp) {
    final y = _buf[_i];
    _store = y * (1 - damp) + _store * damp;
    _buf[_i] = x + _store * fb;
    if (++_i >= _buf.length) _i = 0;
    return y;
  }
}

class _Allpass {
  _Allpass(int len) : _buf = Float32List(len);
  final Float32List _buf;
  int _i = 0;
  double run(double x) {
    final b = _buf[_i];
    final y = b - x;
    _buf[_i] = x + b * 0.5;
    if (++_i >= _buf.length) _i = 0;
    return y;
  }
}

/// Freeverb-style stereo reverb.
class _Reverb {
  _Reverb(double sr, this.fb, this.damp) {
    final k = sr / 44100;
    const combs = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617];
    const aps = [556, 441, 341, 225];
    _cl = [for (final c in combs) _Comb((c * k).round())];
    _cr = [for (final c in combs) _Comb(((c + 23) * k).round())];
    _al = [for (final a in aps) _Allpass((a * k).round())];
    _ar = [for (final a in aps) _Allpass(((a + 23) * k).round())];
  }
  final double fb, damp;
  late final List<_Comb> _cl, _cr;
  late final List<_Allpass> _al, _ar;
  double outL = 0, outR = 0;

  void run(double inL, double inR) {
    final x = (inL + inR) * 0.015;
    var l = 0.0, r = 0.0;
    for (var i = 0; i < 8; i++) {
      l += _cl[i].run(x, fb, damp);
      r += _cr[i].run(x, fb, damp);
    }
    for (var i = 0; i < 4; i++) {
      l = _al[i].run(l);
      r = _ar[i].run(r);
    }
    outL = l;
    outR = r;
  }
}

/// Tempo-synced ping-pong delay with a darkening feedback path.
class _Delay {
  _Delay(double sr) : _l = Float32List((sr * 1.5).ceil()), _r = Float32List((sr * 1.5).ceil());
  final Float32List _l, _r;
  int _i = 0, _len = 1;
  double _lpL = 0, _lpR = 0, outL = 0, outR = 0;

  void setTime(double samples) => _len = math.max(1, math.min(_l.length - 1, samples.round()));

  void run(double inL, double inR) {
    var j = _i - _len;
    if (j < 0) j += _l.length;
    final dl = _l[j], dr = _r[j];
    _lpL += (dl - _lpL) * 0.35;
    _lpR += (dr - _lpR) * 0.35;
    _l[_i] = inL + _lpR * 0.42;
    _r[_i] = inR * 0.3 + _lpL * 0.42;
    if (++_i >= _l.length) _i = 0;
    outL = dl;
    outR = dr;
  }
}

/// One station on the air: its rules state, voices and the current bar.
class _Channel {
  _Channel(this.station, this.s, List<RadioStationRules> stations, int seed, this.sr)
    : _kick = _Kick(sr),
      _clap = _Clap(sr),
      _hat = _Hat(sr),
      _bass = _Mono(sr),
      _lead = _Mono(sr),
      _pad = _Pad(sr),
      stepLen = sr * 60 / s.sound.bpm / 4,
      _pumpK = 1 - math.exp(-1 / (0.09 * sr)),
      _trim = _dbGain(s.sound.gainDb) {
    state = rules.apply(rules.start(stations, seed), RadioAction.tune(station));
  }

  final int station;
  final RadioStation s;
  final double sr;
  final rules = RadioRules();
  late RadioState state;
  final _Kick _kick;
  final _Clap _clap;
  final _Hat _hat;
  final _Mono _bass, _lead;
  final _Pad _pad;
  final _noise = _Noise();
  final double stepLen, _pumpK, _trim;
  double _stepPos = 0, _pump = 1;
  int _step = radioSteps;
  int? _lastChord;
  bool _lastPad = false;
  bool _firstBar = true;

  /// Called when a new song starts (specs/radiotalk.md; not the bar the station was tuned in on).
  void Function()? onSong;
  double fade = 0, outL = 0, outR = 0, sendDelay = 0, sendRevL = 0, sendRevR = 0;

  void _onStep() {
    if (_step >= radioSteps) {
      _step = 0;
      state = rules.apply(state, const RadioAction.bar());
      final r = s.rules;
      final idx = state.bar - 1;
      if (!_firstBar && idx % r.phrase == 0 && (idx ~/ r.phrase) % r.form.length == 0) onSong?.call();
      _firstBar = false;
    }
    final st = state;
    final snd = s.sound;
    final i = _step;
    final bit = 1 << i;
    final m = st.mask;
    final rnd = 0.88 + 0.12 * _noise.next().abs();
    if (m & RadioLayer.kick != 0 && st.kick & bit != 0) {
      _kick.trigger(snd.kickLevel, snd.kickDecay);
      _pump = 1 - snd.pump;
    }
    if (m & RadioLayer.clap != 0 && st.clap & bit != 0) _clap.trigger(snd.clapLevel * rnd, snd.snare);
    if (m & RadioLayer.hat != 0 && st.hat & bit != 0) {
      final off = i % 4 == 2;
      _hat.trigger(snd.hatLevel * (off ? 1 : 0.55) * rnd, off ? snd.hatOpen : 0.028);
    }
    if (m & RadioLayer.bass != 0) {
      final b = st.bass[i];
      if (b >= 0) _bass.trigger(snd.root + b, snd.bassLen * stepLen, 0.08 + 0.02 * snd.bassLen);
    }
    if (m & RadioLayer.lead != 0) {
      final l = st.lead[i];
      if (l >= 0) _lead.trigger(snd.root + 12 * snd.leadOctave + l, snd.leadLen * stepLen, 0.12 + 0.03 * snd.leadLen);
    }
    final padOn = m & RadioLayer.pad != 0;
    List<int> padMidis() => [for (final p in st.pad) snd.root + 12 * snd.padOctave + p];
    if (snd.padLen > 0) {
      if (padOn && st.stab & bit != 0) _pad.stab(padMidis(), snd.padLen * stepLen);
    } else if (i == 0) {
      if (padOn && (st.chord != _lastChord || !_lastPad)) {
        _pad.chord(padMidis(), snd.padAttack);
        _lastChord = st.chord;
      }
      if (!padOn && _lastPad) _pad.off();
      _lastPad = padOn;
    }
    _step++;
  }

  void run() {
    final snd = s.sound;
    if (_stepPos <= 0) {
      _onStep();
      // Swing: odd sixteenths come later by `swing` % of a step.
      final swing = snd.swing / 100 * stepLen;
      _stepPos += _step % 2 == 1 ? stepLen + swing : stepLen - swing;
    }
    _stepPos -= 1;
    _pump += (1 - _pump) * _pumpK;
    final n = _noise;
    final k = _kick.run(n);
    final c = _clap.run(n);
    final h = _hat.run(n);
    final b = _bass.run(snd.bassWave, snd.bassCutoff, snd.bassEnv, 1.1, 0.6) * snd.bassLevel;
    final l = _lead.run(snd.leadWave, snd.leadCutoff, 1.5, 0.9, 0) * snd.leadLevel;
    _pad.run(snd.padCutoff);
    final pl = _pad.outL * snd.padLevel;
    final pr = _pad.outR * snd.padLevel;
    final duck = _pump;
    final t = _trim;
    final mono = k + c + b * duck;
    outL = (mono + h * 0.8 + pl * duck + l * 0.9) * t;
    outR = (mono + h * 1.0 + pr * duck + l * 0.9) * t;
    sendDelay = (l + (snd.padLen > 0 ? (pl + pr) * 0.5 : 0)) * snd.delayMix * t;
    sendRevL = (pl + l + c * 0.5 + h * 0.3) * snd.reverbMix * t;
    sendRevR = (pr + l + c * 0.5 + h * 0.3) * snd.reverbMix * t;
  }
}

/// The radio: up to two stations on the air (the tuned one and the one fading out), the shared
/// reverb and delay, the master volume and a look-ahead limiter under `ceilingDb`.
class RadioSynth {
  RadioSynth(this.sr, this.stations, this.mix, int seed)
    : _seed = seed & 0xFFFFFFFF,
      _rules = [for (final s in stations) s.rules],
      _reverb = _Reverb(sr, 0.7 + 0.28 * mix.reverbSize, mix.reverbDamp),
      _delay = _Delay(sr),
      _volK = 1 - math.exp(-1 / (0.05 * sr)),
      _runK = 1 - math.exp(-1 / (math.max(0.005, mix.pauseFadeS / 4) * sr)),
      _fadeStep = 1 / math.max(1, mix.fadeS * sr),
      _ceiling = _dbGain(mix.ceilingDb),
      _master = _dbGain(mix.masterDb),
      _look = Float32List((sr * 0.003).round() * 2),
      _envK = math.exp(-1 / (0.12 * sr)),
      _gainK = 1 - math.exp(-1 / (0.0008 * sr));

  final double sr;
  final List<RadioStation> stations;
  final RadioMix mix;
  final List<RadioStationRules> _rules;
  final _channels = <_Channel>[];
  final _Reverb _reverb;
  final _Delay _delay;
  final double _volK, _runK, _fadeStep, _ceiling, _master, _envK, _gainK;
  final Float32List _look;
  int _seed, _lookI = 0;
  double _volume = 0, _volumeTarget = 0, _running = 0, _runningTarget = 0, _env = 0, _gain = 1;
  double _dcL = 0, _dcR = 0, _dcXl = 0, _dcXr = 0;

  /// Peak absolute output before the safety clip, for tests.
  double peak = 0;

  /// Songs started on the tuned station since this synth was made (specs/radiotalk.md).
  int songs = 0;
  double _volStep = 0;

  /// Index of the tuned station, -1 when nothing is on the air.
  int get station => _channels.isEmpty ? -1 : _channels.last.station;

  /// The tuned station's sequencer state (tests, debug).
  RadioState? get state => _channels.isEmpty ? null : _channels.last.state;

  /// True while paused and faded out (nothing to render but silence).
  bool get silent => _runningTarget == 0 && _running == 0;

  /// Tunes in station [i]: it fades in over `fadeS` while the previous one fades out.
  void tune(int i) {
    if (i < 0 || i >= stations.length) return;
    _seed = (_seed * 1664525 + 1013904223) & 0xFFFFFFFF;
    final ch = _Channel(i, stations[i], _rules, _seed, sr);
    ch.fade = _channels.isEmpty || _running < 1e-3 ? 1 : 0;
    while (_channels.length > 1) {
      _channels.removeAt(0);
    }
    _channels.add(ch);
    ch.onSong = () {
      if (identical(_channels.last, ch)) songs++;
    };
    _delay.setTime(3 * ch.stepLen);
  }

  /// Master volume 0..1: smoothed over 50 ms, or a linear ramp over [fadeS] seconds.
  void setVolume(double v, [double fadeS = 0]) {
    _volumeTarget = v.clamp(0.0, 1.0);
    _volStep = fadeS > 0 ? (_volumeTarget - _volume).abs() / (fadeS * sr) : 0;
  }

  /// Plays or pauses: a pause fades out in `pauseFadeS`, then the sequencer stops where it was.
  void setRunning(bool on) => _runningTarget = on ? 1 : 0;

  /// Renders [n] stereo frames into [l] and [r] from [offset].
  void render(Float32List l, Float32List r, int n, [int offset = 0]) {
    final look = _look;
    final half = look.length ~/ 2;
    final c = _ceiling;
    for (var f = 0; f < n; f++) {
      _running += (_runningTarget - _running) * _runK;
      if (_runningTarget == 0 && _running < 1e-4) _running = 0;
      if (_volStep > 0) {
        final d = _volumeTarget - _volume;
        _volume = d.abs() <= _volStep ? _volumeTarget : _volume + d.sign * _volStep;
        if (_volume == _volumeTarget) _volStep = 0;
      } else {
        _volume += (_volumeTarget - _volume) * _volK;
      }
      var x = 0.0, y = 0.0;
      if (_running > 0) {
        var dl = 0.0, rl = 0.0, rr = 0.0;
        final last = _channels.length - 1;
        for (var k = 0; k <= last; k++) {
          final ch = _channels[k];
          ch.fade = k == last ? math.min(1, ch.fade + _fadeStep) : math.max(0, ch.fade - _fadeStep);
          // Equal-power cross-fade.
          final g = math.sin(ch.fade * math.pi / 2);
          ch.run();
          x += ch.outL * g;
          y += ch.outR * g;
          dl += ch.sendDelay * g;
          rl += ch.sendRevL * g;
          rr += ch.sendRevR * g;
        }
        if (last > 0 && _channels[0].fade <= 0) _channels.removeAt(0);
        _delay.run(dl, 0);
        _reverb.run(rl + _delay.outL * 0.5, rr + _delay.outR * 0.5);
        x += _delay.outL + _reverb.outL;
        y += _delay.outR + _reverb.outR;
      }
      // DC blocker.
      _dcL = x - _dcXl + 0.9995 * _dcL;
      _dcXl = x;
      _dcR = y - _dcXr + 0.9995 * _dcR;
      _dcXr = y;
      final g = _master * _volume * _running;
      x = _dcL * g;
      y = _dcR * g;
      // Look-ahead limiter: the gain is computed on the input and applied 3 ms later.
      final a = math.max(x.abs(), y.abs());
      _env = math.max(a, _env * _envK);
      final want = _env > c ? c / _env : 1.0;
      _gain += (want - _gain) * (want < _gain ? _gainK : _gainK * 0.02);
      final i2 = _lookI * 2;
      final ox = look[i2], oy = look[i2 + 1];
      look[i2] = x;
      look[i2 + 1] = y;
      if (++_lookI >= half) _lookI = 0;
      var ol = ox * _gain, or = oy * _gain;
      final p = math.max(ol.abs(), or.abs());
      if (p > peak) peak = p;
      // Safety: soft knee above 90 % of the ceiling, never past it.
      if (ol.abs() > c * 0.9) ol = ol.sign * (c * 0.9 + c * 0.1 * _tanh((ol.abs() - c * 0.9) / (c * 0.1)));
      if (or.abs() > c * 0.9) or = or.sign * (c * 0.9 + c * 0.1 * _tanh((or.abs() - c * 0.9) / (c * 0.1)));
      l[offset + f] = ol;
      r[offset + f] = or;
    }
  }
}

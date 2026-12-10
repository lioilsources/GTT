// Engine and tyre sound of client F (specs/audio.md): the P0 module `audio` once per drive step,
// the synthesiser of packages/drive_core on the UI isolate in blocks of 512 samples (a few
// hundred microseconds per frame, no isolate hop, low latency), a flutter_soloud buffer stream
// kept `engine_audio.buffer_s` ahead, the device setting `sound.json` and the Settings block.
import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart' show AudioInterruptionType;
import 'package:drive_core/drive_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener, AppLifecycleState;
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_gen/shared_gen.dart' show Tuning;

import '../radio/radio_controller.dart' show radio;
import 'audio_out.dart';

/// What the controller needs from an output; a fake in tests.
abstract class EngineAudioDevice {
  /// Starts the voice (idempotent); false when audio is not available.
  Future<bool> start();

  /// Queues [pcm] (mono float at [audioRate]).
  void add(Float32List pcm);

  /// Seconds of PCM queued and not yet played.
  double get queuedS;

  /// Pause (no consumption) or resume the voice.
  void run(bool on);

  /// System events: interruption (a call) pauses.
  Stream<bool> get interrupted;
  Future<void> dispose();
}

class SoloudEngineDevice implements EngineAudioDevice {
  AudioSource? _source;
  SoundHandle? _handle;
  double _addedS = 0;
  bool _running = true;
  Future<bool>? _starting;
  final _interrupted = StreamController<bool>.broadcast();
  StreamSubscription<Object?>? _sub;

  @override
  Stream<bool> get interrupted => _interrupted.stream;

  @override
  Future<bool> start() => _starting ??= _start();

  Future<bool> _start() async {
    try {
      final s = await ensureAudioOutput();
      _sub = s.interruptionEventStream.listen((e) {
        if (e.type != AudioInterruptionType.duck) _interrupted.add(e.begin);
      });
      final so = SoLoud.instance;
      final source = so.setBufferStream(
        maxBufferSizeDuration: const Duration(seconds: 10),
        bufferingType: BufferingType.released,
        bufferingTimeNeeds: 0.02,
        sampleRate: audioRate,
        channels: Channels.mono,
        format: BufferType.f32le,
      );
      _handle = so.play(source, paused: !_running);
      _source = source;
      return true;
    } catch (e) {
      debugPrint('engine audio: no audio ($e)');
      _starting = null;
      return false;
    }
  }

  @override
  double get queuedS {
    final src = _source;
    if (src == null) return double.infinity;
    try {
      return _addedS - SoLoud.instance.getStreamTimeConsumed(src).inMicroseconds / 1e6;
    } catch (_) {
      return double.infinity;
    }
  }

  @override
  void add(Float32List pcm) {
    final src = _source;
    if (src == null) return;
    try {
      SoLoud.instance.addAudioDataStream(src, pcm.buffer.asUint8List(pcm.offsetInBytes, pcm.lengthInBytes));
      _addedS += pcm.length / audioRate;
    } catch (e) {
      debugPrint('engine audio: stream ($e)');
    }
  }

  @override
  void run(bool on) {
    if (on == _running) return;
    _running = on;
    final h = _handle;
    if (h != null) SoLoud.instance.setPause(h, !on);
  }

  @override
  Future<void> dispose() async {
    await _sub?.cancel();
    final src = _source;
    _source = null;
    _handle = null;
    _starting = null;
    if (src != null) {
      try {
        await SoLoud.instance.disposeSource(src);
      } catch (_) {}
    }
  }
}

/// What a frame of the game tells the sound (MetropoleGame fills it).
class EngineAudioFrame {
  EngineAudioFrame({
    required this.carId,
    required this.carClass,
    required this.topSpeed,
    required this.steps,
    required this.paused,
    required this.action,
    this.impacts = const [],
  });

  final String carId, carClass;
  final double topSpeed;

  /// Fixed drive steps this frame (0 when paused).
  final int steps;

  /// The world stands (specs/pause.md: an overlay, a minigame).
  final bool paused;
  final AudioAction action;

  /// Tank impacts this frame, strength 0…1 (specs/audio.md "Rána").
  final List<double> impacts;
}

/// One per app (device setting, keeps going across city switches).
class EngineAudioController extends ChangeNotifier {
  EngineAudioController({
    EngineAudioDevice Function()? device,
    Future<Directory> Function()? dir,
    bool Function()? talking,
  }) : _makeDevice = device ?? SoloudEngineDevice.new,
       _dir = dir ?? getApplicationDocumentsDirectory,
       _talking = talking ?? (() => radio.talking);

  final EngineAudioDevice Function() _makeDevice;
  final Future<Directory> Function() _dir;
  final bool Function() _talking;
  EngineAudioDevice? _device;
  bool _ready = false;
  StreamSubscription<bool>? _intSub;
  AppLifecycleListener? _life;
  Timer? _pump;

  Tuning? _t;
  String? _stored;
  SoundPrefs? _prefs;
  SoundPrefs get prefs => _prefs ?? const SoundPrefs(engine: true, engineVolume: 0.6, tyres: true, tyresVolume: 0.7);

  final _rules = AudioRules();
  AudioState? _state;
  String _carKey = '';
  EngineSynth? _synth;
  final Float32List _block = Float32List(_blockSize);
  static const _blockSize = 512;

  bool _paused = true, _background = false, _interrupted = false, _suspended = false, _noAudio = false;
  EngineOutput? _applied;
  double _appliedEngine = -1, _appliedTyres = -1;

  /// The P0 state of the driven car (tests, debug).
  AudioState? get state => _state;

  bool get _on => prefs.engine || prefs.tyres;

  /// play / duck / pause now, or null when off.
  EngineOutput? get output => !_on || _suspended || !(_t?.engineAudio.enabled ?? false)
      ? null
      : engineOutput(paused: _paused, hidden: _background || _interrupted, talking: _talking());

  Future<File> _file() async => File('${(await _dir()).path}/sound.json');

  /// Reads the stored setting text (before the first game; parsed in [attach]).
  Future<void> load() async {
    try {
      final f = await _file();
      if (await f.exists()) _stored = await f.readAsString();
    } catch (_) {}
  }

  Future<void> _saveChain = Future.value();

  /// Completes when every setting change so far is on disk.
  Future<void> get saved => _saveChain;

  void _save() {
    final text = serializeSoundPrefs(prefs);
    _saveChain = _saveChain.then((_) async {
      try {
        final f = await _file();
        final tmp = File('${f.path}.tmp');
        await tmp.writeAsString(text, flush: true);
        await tmp.rename(f.path);
      } catch (_) {}
    });
  }

  /// Numbers from the game's tuning (first game only).
  void attach(Tuning t) {
    if (_t != null) return;
    _t = t;
    _prefs = parseSoundPrefs(_stored, t.engineAudio);
    _life ??= AppLifecycleListener(
      onStateChange: (s) {
        _background = s != AppLifecycleState.resumed && s != AppLifecycleState.inactive;
        _apply();
      },
    );
    notifyListeners();
  }

  /// Once per game frame after the drive (MetropoleGame.audioHook).
  void frame(EngineAudioFrame f) {
    final t = _t;
    if (t == null) return;
    _paused = f.paused;
    if (output == null) {
      _apply();
      return;
    }
    if (_device == null && !_noAudio) unawaited(_ensure());
    final key = '${f.carId}|${f.topSpeed}';
    if (key != _carKey || _state == null) {
      _carKey = key;
      final p = engineProfile(t, f.carId, f.carClass);
      _state = _rules.initWith(audioConfig(t, p, f.topSpeed));
      final syn = _synth;
      if (syn == null) {
        _synth = EngineSynth(audioRate.toDouble(), p, master: t.engineAudio.master, smoothS: t.engineAudio.smoothS);
        _appliedEngine = -1;
      } else {
        syn.setProfile(p);
      }
    }
    var s = _state!;
    if (!f.paused) {
      for (var i = 0; i < f.steps; i++) {
        s = _rules.apply(s, f.action);
      }
      _state = s;
      _synth?.set(rpm: s.rpm, load: s.load, shift: s.shift, squeal: s.squeal, rumble: s.rumble);
      for (final a in f.impacts) {
        _synth?.impact(a);
      }
    }
    _apply();
    _fill();
  }

  /// No game feeds the sound (a city switch, the game screen left): fade out and pause.
  void standBy() {
    _paused = true;
    _apply();
  }

  /// Keeps `engine_audio.buffer_s` queued; a paused voice consumes nothing, so nothing is made.
  void _fill() {
    final d = _device, syn = _synth, t = _t;
    if (d == null || syn == null || t == null || !_ready) return;
    if (_applied != EngineOutput.play && _applied != EngineOutput.duck && syn.silent) return;
    var guard = 0;
    while (d.queuedS < t.engineAudio.bufferS && guard++ < 16) {
      syn.render(_block, _blockSize);
      d.add(_block);
    }
  }

  Future<void> _ensure() async {
    if (_device != null || _suspended) return;
    final d = _device = _makeDevice();
    _intSub = d.interrupted.listen((on) {
      _interrupted = on;
      _apply();
    });
    if (!await d.start()) {
      // No audio on this device: no new attempt every frame (a settings change tries again).
      _noAudio = true;
      await _intSub?.cancel();
      _device = null;
      return;
    }
    if (!identical(_device, d)) return;
    _ready = true;
    // Frames stop while paused or in the background; the timer still tops the queue up (the fade).
    _pump = Timer.periodic(const Duration(milliseconds: 20), (_) => _fill());
    _applied = null;
    _apply();
  }

  void _apply() {
    final d = _device, syn = _synth, t = _t;
    if (d == null || syn == null || t == null || !_ready) return;
    final o = output;
    final on = o == EngineOutput.play || o == EngineOutput.duck;
    if (o != _applied) {
      syn.setRunning(on, t.engineAudio.pauseFadeS);
      // Pause the voice once the fade has been played out; resume at once.
      if (on) {
        d.run(true);
      } else {
        _fill();
        final delay = Duration(milliseconds: ((t.engineAudio.pauseFadeS + t.engineAudio.bufferS) * 1000).round());
        Future<void>.delayed(delay, () {
          if (identical(_device, d) && output != EngineOutput.play && output != EngineOutput.duck) d.run(false);
        });
      }
      _applied = o;
    }
    final duck = o == EngineOutput.duck ? t.engineAudio.talkDuck : 1.0;
    final ev = prefs.engine ? prefs.engineVolume * duck : 0.0, tv = prefs.tyres ? prefs.tyresVolume * duck : 0.0;
    if (ev != _appliedEngine || tv != _appliedTyres) {
      syn.setVolumes(ev, tv);
      _appliedEngine = ev;
      _appliedTyres = tv;
    }
  }

  void _set(SoundPrefs p) {
    _prefs = p;
    _noAudio = false;
    _apply();
    _save();
    notifyListeners();
  }

  void setEngine(bool on) => _set(prefs.copyWith(engine: on));
  void setEngineVolume(double v) => _set(prefs.copyWith(engineVolume: v.clamp(0.0, 1.0)));
  void setTyres(bool on) => _set(prefs.copyWith(tyres: on));
  void setTyresVolume(double v) => _set(prefs.copyWith(tyresVolume: v.clamp(0.0, 1.0)));

  /// The `audio` switch of specs/diag.md v2: suspended = the voice is disposed and nothing renders.
  bool get suspended => _suspended;
  set suspended(bool v) {
    if (v == _suspended) return;
    _suspended = v;
    if (v) _release();
    notifyListeners();
  }

  void _release() {
    final d = _device;
    _device = null;
    _ready = false;
    _applied = null;
    _pump?.cancel();
    _pump = null;
    unawaited(_intSub?.cancel());
    unawaited(d?.dispose());
  }

  @override
  void dispose() {
    _life?.dispose();
    _release();
    super.dispose();
  }
}

/// The app's one engine sound.
final engineAudio = EngineAudioController();

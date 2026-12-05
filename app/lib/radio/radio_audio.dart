// Audio output of the radio in client F (specs/radio.md "Klienti"): the synthesiser of
// packages/radio_core runs in a background isolate and keeps a short queue of float PCM in a
// flutter_soloud buffer stream; the UI isolate only sends messages. The audio session
// (audio_session) mixes with other music, follows the silent switch on iOS and reports
// interruptions (a call) and system ducking.
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:isolate';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:radio_core/radio_core.dart';

/// What the controller needs from an output; a fake in tests.
abstract class RadioDevice {
  /// Starts the engine and the feeder (idempotent); false when audio is not available.
  Future<bool> start(List<RadioStation> stations, RadioMix mix, int seed, double bufferS);
  void tune(int station);

  /// Volume 0..1 at once (duck and the slider need no buffer latency), or ramped over [fade].
  void volume(double v, [Duration fade = Duration.zero]);

  /// Songs started on the tuned station (specs/radiotalk.md), a running count.
  Stream<int> get songs;

  /// Plays the asset clips one after another with [gap] between them at volume [gain];
  /// completes true when they ended, false when stopped or a clip failed to load.
  Future<bool> speak(List<String> assets, double gain, Duration gap, Duration delay);

  /// Stops a running [speak] at once (completes it with false).
  void stopSpeech();
  void speechVolume(double gain);

  /// Pause fades out in [fade] and stops consuming (the sequencer stands); resume fades in.
  void run(bool on, Duration fade);

  /// System events: interruption (a call: pause) and ducking (another app speaks).
  Stream<({bool interrupted, bool ducked})> get system;
  Future<void> dispose();
}

/// What the synth isolate starts from (sendable).
class _FeedConfig {
  _FeedConfig(this.stations, this.mix, this.seed, this.reply);
  final List<RadioStation> stations;
  final RadioMix mix;
  final int seed;
  final SendPort reply;
}

/// Share of one core the synth isolate took for its last request (render time / audio time,
/// specs/diag.md v2); null while no synth runs.
double? radioSynthLoad;

const _rate = 48000;
const _chunk = 1024;

/// The radio isolate: owns the synthesiser. An int message `tune:<n>` tunes; a plain int n
/// renders n chunks and answers with their interleaved float PCM (transferred, not copied).
void _synthMain(_FeedConfig c) {
  final port = ReceivePort();
  c.reply.send(port.sendPort);
  final synth = RadioSynth(_rate.toDouble(), c.stations, c.mix, c.seed)
    ..setVolume(1)
    ..setRunning(true);
  final l = Float32List(_chunk), r = Float32List(_chunk);
  port.listen((m) {
    if (m is String && m.startsWith('tune:')) {
      synth.tune(int.parse(m.substring(5)));
    } else if (m is int) {
      final sw = Stopwatch()..start();
      final songs = synth.songs;
      final out = Float32List(_chunk * 2 * m);
      for (var k = 0; k < m; k++) {
        synth.render(l, r, _chunk);
        final o = k * _chunk * 2;
        for (var i = 0; i < _chunk; i++) {
          out[o + 2 * i] = l[i];
          out[o + 2 * i + 1] = r[i];
        }
      }
      c.reply.send(TransferableTypedData.fromList([out]));
      if (synth.songs != songs) c.reply.send(synth.songs);
      c.reply.send(sw.elapsedMicroseconds / 1e6 / (m * _chunk / _rate));
    } else if (m == 'stop') {
      port.close();
    }
  });
}

class SoloudRadioDevice implements RadioDevice {
  AudioSource? _source;
  SoundHandle? _handle;
  SendPort? _port;
  ReceivePort? _reply;
  Timer? _pump;
  bool _tuned = false, _pending = false, _logged = false;
  int _chunks = 0;
  Future<bool>? _starting;
  double _volume = 1;
  bool _running = true;
  final _system = StreamController<({bool interrupted, bool ducked})>.broadcast();
  final _songs = StreamController<int>.broadcast();
  _Speech? _speech;
  final _subs = <StreamSubscription<Object?>>[];

  @override
  Stream<({bool interrupted, bool ducked})> get system => _system.stream;

  @override
  Stream<int> get songs => _songs.stream;

  @override
  Future<bool> speak(List<String> assets, double gain, Duration gap, Duration delay) async {
    stopSpeech();
    final so = SoLoud.instance;
    final sp = _speech = _Speech();
    try {
      for (final a in assets) {
        sp.sources.add(await so.loadAsset(a));
      }
    } catch (e) {
      debugPrint('radio: speech asset ($e)');
      await sp.release();
      if (identical(_speech, sp)) _speech = null;
      return false;
    }
    if (!identical(_speech, sp)) {
      await sp.release();
      return false;
    }
    await Future<void>.delayed(delay);
    for (var i = 0; i < sp.sources.length && identical(_speech, sp); i++) {
      final src = sp.sources[i];
      sp.handle = so.play(src, volume: gain);
      debugPrint('radio: speech ${assets[i]} (${so.getLength(src).inMilliseconds} ms)');
      await Future<void>.delayed(so.getLength(src) + (i + 1 < sp.sources.length ? gap : Duration.zero));
    }
    final ok = identical(_speech, sp);
    if (ok) _speech = null;
    await sp.release();
    return ok;
  }

  @override
  void stopSpeech() {
    final sp = _speech;
    _speech = null;
    final h = sp?.handle;
    if (h != null) unawaited(SoLoud.instance.stop(h));
  }

  @override
  void speechVolume(double gain) {
    final h = _speech?.handle;
    if (h != null) SoLoud.instance.setVolume(h, gain);
  }

  @override
  Future<bool> start(List<RadioStation> stations, RadioMix mix, int seed, double bufferS) =>
      _starting ??= _start(stations, mix, seed, bufferS);

  Future<bool> _start(List<RadioStation> stations, RadioMix mix, int seed, double bufferS) async {
    try {
      await _session();
      final so = SoLoud.instance;
      if (!so.isInitialized) {
        await so.init(sampleRate: _rate, channels: Channels.stereo, lowLatency: false);
      }
      final source = so.setBufferStream(
        maxBufferSizeDuration: const Duration(seconds: 10),
        bufferingType: BufferingType.released,
        bufferingTimeNeeds: 0.05,
        sampleRate: _rate,
        channels: Channels.stereo,
        format: BufferType.f32le,
      );
      final handle = so.play(source, volume: _running ? _volume : 0, paused: !_running);
      final reply = ReceivePort();
      await Isolate.spawn(_synthMain, _FeedConfig(stations, mix, seed, reply.sendPort), debugName: 'radio');
      final port = Completer<SendPort>();
      _reply = reply;
      reply.listen((m) {
        if (m is SendPort) {
          port.complete(m);
        } else if (m is int) {
          _songs.add(m);
        } else if (m is double) {
          radioSynthLoad = m;
        } else if (m is TransferableTypedData && _source != null) {
          _pending = false;
          SoLoud.instance.addAudioDataStream(_source!, m.materialize().asUint8List());
        }
      });
      _port = await port.future;
      _source = source;
      _handle = handle;
      // Keeps `bufferS` queued: a paused voice consumes nothing, so the synth stands still.
      _pump = Timer.periodic(const Duration(milliseconds: 20), (_) => _top(bufferS));
      return true;
    } catch (e) {
      debugPrint('radio: no audio ($e)');
      _starting = null;
      return false;
    }
  }

  Future<void> _session() async {
    final s = await AudioSession.instance;
    await s.configure(
      const AudioSessionConfiguration(
        // Ambient: mixes with other music and is muted by the silent switch (iOS).
        avAudioSessionCategory: AVAudioSessionCategory.ambient,
        avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.mixWithOthers,
        avAudioSessionMode: AVAudioSessionMode.defaultMode,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.music,
          usage: AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType: AndroidAudioFocusGainType.gainTransientMayDuck,
        androidWillPauseWhenDucked: false,
      ),
    );
    // iOS: activating an ambient session never stops other audio. Android: no focus request, so
    // music of other apps keeps playing.
    if (Platform.isIOS) await s.setActive(true);
    _subs
      ..add(
        s.interruptionEventStream.listen((e) {
          final pause = e.type != AudioInterruptionType.duck;
          _system.add((interrupted: e.begin && pause, ducked: e.begin && !pause));
        }),
      )
      ..add(s.becomingNoisyEventStream.listen((_) => _system.add((interrupted: true, ducked: false))));
  }

  void _top(double bufferS) {
    final src = _source;
    if (src == null || !_tuned || _pending) return;
    try {
      final consumed = SoLoud.instance.getStreamTimeConsumed(src).inMicroseconds / 1e6;
      final queued = _chunks * _chunk / _rate - consumed;
      if (!_logged && consumed > 2) {
        _logged = true;
        debugPrint('radio: playing, ${consumed.toStringAsFixed(1)} s played, ${queued.toStringAsFixed(2)} s queued');
      }
      final need = ((bufferS - queued) * _rate / _chunk).ceil();
      if (need <= 0) return;
      _pending = true;
      _chunks += need;
      _port?.send(need);
    } catch (e) {
      debugPrint('radio: pump ($e)');
      _pump?.cancel();
    }
  }

  @override
  void tune(int station) {
    _tuned = true;
    _port?.send('tune:$station');
  }

  @override
  void volume(double v, [Duration fade = Duration.zero]) {
    _volume = v;
    final h = _handle;
    if (h == null || !_running) return;
    if (fade > Duration.zero) {
      SoLoud.instance.fadeVolume(h, v, fade);
    } else {
      SoLoud.instance.setVolume(h, v);
    }
  }

  @override
  void run(bool on, Duration fade) {
    if (on == _running) return;
    _running = on;
    if (!on) radioSynthLoad = null;
    final h = _handle;
    if (h == null) return;
    final so = SoLoud.instance;
    if (on) {
      so.setPause(h, false);
      so.fadeVolume(h, _volume, fade);
    } else {
      so.fadeVolume(h, 0, fade);
      so.schedulePause(h, fade);
    }
  }

  @override
  Future<void> dispose() async {
    stopSpeech();
    for (final s in _subs) {
      await s.cancel();
    }
    _pump?.cancel();
    _port?.send('stop');
    radioSynthLoad = null;
    _reply?.close();
    _port = null;
    final src = _source;
    if (src != null) await SoLoud.instance.disposeSource(src);
    _source = null;
    _handle = null;
    _starting = null;
  }
}

/// One host break being played: its loaded clips and the voice of the current one.
class _Speech {
  final sources = <AudioSource>[];
  SoundHandle? handle;

  Future<void> release() async {
    for (final s in sources) {
      try {
        await SoLoud.instance.disposeSource(s);
      } catch (_) {}
    }
    sources.clear();
  }
}

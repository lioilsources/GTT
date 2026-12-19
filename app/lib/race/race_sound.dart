import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../audio/audio_out.dart';

/// A sine of [hz] for [ms] with a short attack and release as 16-bit mono WAV bytes.
@visibleForTesting
Uint8List raceToneWav(double hz, int ms, {int rate = audioRate, double gain = 0.35}) {
  final n = (rate * ms / 1000).round();
  final ramp = math.max(1, (rate * 0.008).round());
  final data = ByteData(44 + 2 * n);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + 2 * n, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, 2 * n, Endian.little);
  for (var i = 0; i < n; i++) {
    final env = math.min(1.0, math.min(i / ramp, (n - i) / ramp));
    final v = math.sin(2 * math.pi * hz * i / rate) * env * gain;
    data.setInt16(44 + 2 * i, (v * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

/// The lights' beeps and the start tone (specs/raceworld.md "Zvuk"): synthesised sines, no
/// recordings; the radio plays on. Silent where audio is not available (tests).
class RaceSound {
  final Map<String, AudioSource> _sources = {};
  bool _off = false;

  /// Starts the audio output early (the first beep comes 5 s before the start).
  void wake() {
    if (_off) return;
    unawaited(ensureAudioOutput().then((_) {}, onError: (Object _) => _off = true));
  }

  void tone(double hz, int ms) {
    if (_off) return;
    unawaited(_play(hz, ms));
  }

  Future<void> _play(double hz, int ms) async {
    try {
      await ensureAudioOutput();
      final so = SoLoud.instance;
      final key = 'race_${hz.round()}_$ms.wav';
      final src = _sources[key] ??= await so.loadMem(key, raceToneWav(hz, ms));
      so.play(src);
    } catch (_) {
      _off = true;
    }
  }
}

final raceSound = RaceSound();

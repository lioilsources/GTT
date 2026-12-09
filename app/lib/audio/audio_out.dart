// The shared audio output of client F: one audio session and one SoLoud engine for the radio
// (specs/radio.md "Klienti") and the engine and tyre sound (specs/audio.md "Ve hře").
import 'dart:io' show Platform;

import 'package:audio_session/audio_session.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

/// Sample rate of the output (radio and engine sound render at it).
const audioRate = 48000;

Future<AudioSession>? _ready;

/// Configures the session (iOS ambient + mixWithOthers: the silent switch mutes it, other apps'
/// music keeps playing; Android media without a focus request) and starts SoLoud, once per app.
/// Throws when audio is not available; a later call tries again.
Future<AudioSession> ensureAudioOutput() => _ready ??= _start().catchError((Object e) {
  _ready = null;
  throw e;
});

Future<AudioSession> _start() async {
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
  final so = SoLoud.instance;
  if (!so.isInitialized) {
    await so.init(sampleRate: audioRate, channels: Channels.stereo, lowLatency: false);
  }
  return s;
}

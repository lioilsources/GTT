// Pure glue of the radio (specs/radio.md "Ve hře"): stations from tuning, when it plays, the device
// setting and the HUD cycle. The counterpart of web/src/radio/stations.ts.
import 'dart:convert';

import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';
import 'synth.dart';

/// Stations in dial order (the key order of `radio.stations`).
List<RadioStation> radioStations(TuningRadio t) => [
  for (final e in t.stations.toJson().entries) _station(e.key, (e.value as Map).cast<String, Object?>()),
];

RadioStation _station(String id, Map<String, Object?> j) {
  List<int> l(String k) => List.unmodifiable((j[k] as List).cast<int>());
  int i(String k) => j[k] as int;
  double d(String k) => (j[k] as num).toDouble();
  return RadioStation(
    id: id,
    rules: RadioStationRules(
      scale: l('scale'),
      degrees: l('degrees'),
      keys: l('keys'),
      phrase: i('phrase'),
      form: l('form'),
      fill: l('fill'),
      kick: l('kick'),
      clap: l('clap'),
      hat: l('hat'),
      stab: l('stab'),
      bass: l('bass'),
      lead: l('lead'),
      bassMoves: l('bass_moves'),
      leadTones: l('lead_tones'),
      padTones: l('pad_tones'),
    ),
    sound: RadioSound(
      bpm: i('bpm'),
      swing: i('swing'),
      root: i('root'),
      padOctave: i('pad_octave'),
      leadOctave: i('lead_octave'),
      leadWave: i('lead_wave'),
      bassWave: i('bass_wave'),
      snare: j['snare'] == true,
      kickLevel: d('kick_level'),
      kickDecay: d('kick_decay'),
      clapLevel: d('clap_level'),
      hatLevel: d('hat_level'),
      hatOpen: d('hat_open'),
      bassLevel: d('bass_level'),
      bassCutoff: d('bass_cutoff'),
      bassEnv: d('bass_env'),
      bassLen: d('bass_len'),
      padLevel: d('pad_level'),
      padCutoff: d('pad_cutoff'),
      padAttack: d('pad_attack'),
      padLen: d('pad_len'),
      leadLevel: d('lead_level'),
      leadCutoff: d('lead_cutoff'),
      leadLen: d('lead_len'),
      delayMix: d('delay_mix'),
      reverbMix: d('reverb_mix'),
      pump: d('pump'),
      gainDb: d('gain_db'),
    ),
  );
}

RadioMix radioMix(TuningRadio t) => RadioMix(
  fadeS: t.fadeS,
  pauseFadeS: t.pauseFadeS,
  ceilingDb: t.ceilingDb,
  masterDb: t.masterDb,
  reverbSize: t.reverbSize,
  reverbDamp: t.reverbDamp,
);

/// i18n key names of a station (`radioStation_<id>`, `radioGenre_<id>`).
String stationNameKey(String id) => 'radioStation_$id';
String stationGenreKey(String id) => 'radioGenre_$id';

// ---------- when it plays

enum RadioOutput { play, duck, pause }

/// Overlays under which the radio keeps playing, quieter (spec "Kdy hraje").
const radioDuckingOverlays = {'photo', 'postcard', 'dialogue', 'arrival', 'booth', 'shop', 'travel'};

/// play | duck | pause for the open overlays (specs/pause.md kinds). The phone with the Radio app
/// open plays; any other pausing overlay pauses; pause wins over duck. [hidden] = app in the
/// background or an audio interruption; [systemDuck] = the system asks to lower the volume.
RadioOutput radioOutput(Iterable<String> open, String? phoneApp, {bool hidden = false, bool systemDuck = false}) {
  if (hidden) return RadioOutput.pause;
  var duck = systemDuck;
  for (final k in open) {
    if (k == 'toast') continue;
    if (k == 'phone') {
      if (phoneApp != 'radio') return RadioOutput.pause;
      continue;
    }
    if (radioDuckingOverlays.contains(k)) {
      duck = true;
    } else {
      return RadioOutput.pause;
    }
  }
  return duck ? RadioOutput.duck : RadioOutput.play;
}

// ---------- device setting

class RadioPrefs {
  const RadioPrefs({required this.on, required this.station, required this.volume});
  final bool on;
  final String station;
  final double volume;

  RadioPrefs copyWith({bool? on, String? station, double? volume}) =>
      RadioPrefs(on: on ?? this.on, station: station ?? this.station, volume: volume ?? this.volume);

  @override
  bool operator ==(Object other) =>
      other is RadioPrefs && other.on == on && other.station == station && other.volume == volume;
  @override
  int get hashCode => Object.hash(on, station, volume);
  @override
  String toString() => 'RadioPrefs($on, $station, $volume)';
}

RadioPrefs defaultRadioPrefs(TuningRadio t, List<String> ids) =>
    RadioPrefs(on: false, station: ids.isEmpty ? '' : ids.first, volume: t.volume);

/// Reads the setting text (`radio.json`); anything unreadable is the default, an unknown station
/// the first one.
RadioPrefs parseRadioPrefs(String? text, TuningRadio t, List<String> ids) {
  final d = defaultRadioPrefs(t, ids);
  if (text == null || text.isEmpty) return d;
  try {
    final j = jsonDecode(text);
    if (j is! Map) return d;
    final v = j['volume'];
    final s = j['station'];
    return RadioPrefs(
      on: j['on'] == true,
      station: s is String && ids.contains(s) ? s : d.station,
      volume: v is num && v.isFinite ? v.toDouble().clamp(0.0, 1.0) : d.volume,
    );
  } catch (_) {
    return d;
  }
}

String serializeRadioPrefs(RadioPrefs p) =>
    jsonEncode({'on': p.on, 'station': p.station, 'volume': (p.volume * 100).round() / 100});

/// The HUD tap (spec "UI"): off → on with the last station; playing → the next station; after the
/// last one → off.
RadioPrefs radioHudCycle(RadioPrefs p, List<String> ids) {
  if (!p.on) return p.copyWith(on: true);
  final i = ids.indexOf(p.station);
  if (i < 0 || i + 1 >= ids.length) return p.copyWith(on: false, station: ids.isEmpty ? p.station : ids.first);
  return p.copyWith(station: ids[i + 1]);
}

/// The controller d-pad (specs/radio.md "UI", specs/gamepad.md v2): no "off" position. Off → on with
/// the last station played; playing → the next ([dir] 1) or previous ([dir] −1) station, wrapping
/// round at both ends.
RadioPrefs radioPadStep(RadioPrefs p, List<String> ids, int dir) {
  if (!p.on || ids.isEmpty) return p.copyWith(on: true);
  final i = ids.indexOf(p.station);
  if (i < 0) return p.copyWith(station: dir > 0 ? ids.first : ids.last);
  return p.copyWith(station: ids[(i + dir) % ids.length]);
}

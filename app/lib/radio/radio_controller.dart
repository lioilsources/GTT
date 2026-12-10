import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:mg_api/mg_api.dart' show artAssetRoot;
import 'package:flutter/widgets.dart' show AppLifecycleListener, AppLifecycleState;
import 'package:path_provider/path_provider.dart';
import 'package:radio_core/radio_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'radio_audio.dart';

/// The car radio of client F (specs/radio.md): device setting (`radio.json` in the documents
/// dir), play / duck / pause from the open overlays and the phone app, the HUD cycle and its toast.
/// One per app: it keeps playing across city switches.
class RadioController extends ChangeNotifier {
  RadioController({RadioDevice Function()? device, Future<Directory> Function()? dir})
    : _makeDevice = device ?? SoloudRadioDevice.new,
      _dir = dir ?? getApplicationDocumentsDirectory;

  final RadioDevice Function() _makeDevice;
  final Future<Directory> Function() _dir;
  RadioDevice? _device;
  bool _ready = false;
  StreamSubscription<Object?>? _systemSub;
  StreamSubscription<int>? _songSub;
  // Host breaks (specs/radiotalk.md): the session of the current city, a break playing.
  TalkSession? _talk;
  bool _talking = false;
  String? _city;

  /// Reads assets/radio/talk.json (tests inject one).
  Future<String> Function() talkManifest = () => rootBundle.loadString('${artAssetRoot}radio/talk.json');
  AppLifecycleListener? _life;

  TuningRadio? _t;
  List<RadioStation> stations = const [];
  List<String> get ids => [for (final s in stations) s.id];
  String? _stored;
  RadioPrefs prefs = const RadioPrefs(on: false, station: '', volume: 0.7);

  Iterable<String> _overlays = const [];
  String? _phoneApp;
  bool _background = false, _interrupted = false, _systemDuck = false;
  int _tuned = -1;
  RadioOutput? _applied;
  double _appliedVolume = -1;

  /// Toast text key: null = hidden; the HUD shows it for `radio.toast_s`.
  int toastSerial = 0;

  bool get attached => _t != null;
  TuningRadio get tuning => _t!;

  /// play / duck / pause now, or null when off.
  RadioOutput? get output =>
      prefs.on ? radioOutput(_overlays, _phoneApp, hidden: _background || _interrupted, systemDuck: _systemDuck) : null;

  Future<File> _file() async => File('${(await _dir()).path}/radio.json');

  /// Reads the stored setting text (before the first game; parsed in [attach]).
  Future<void> load() async {
    try {
      final f = await _file();
      if (await f.exists()) _stored = await f.readAsString();
    } catch (_) {}
  }

  Future<void> _saveChain = Future.value();

  /// Completes when every setting change so far is on disk (writes run one after another, so a
  /// late write never overwrites a newer one).
  Future<void> get saved => _saveChain;

  void _save() {
    final text = serializeRadioPrefs(prefs);
    _saveChain = _saveChain.then((_) async {
      try {
        final f = await _file();
        final tmp = File('${f.path}.tmp');
        await tmp.writeAsString(text, flush: true);
        await tmp.rename(f.path);
      } catch (_) {}
    });
  }

  /// Stations and numbers from the game's tuning (first game only; later games keep the radio).
  void attach(TuningRadio t) {
    if (_t != null) return;
    _t = t;
    stations = radioStations(t);
    prefs = parseRadioPrefs(_stored, t, ids);
    // Debugging (spec "Ladění"): --dart-define=RADIO=<station id> plays it from the start, not saved.
    const debugStation = String.fromEnvironment('RADIO');
    if (ids.contains(debugStation)) prefs = prefs.copyWith(on: true, station: debugStation);
    _life ??= AppLifecycleListener(
      onStateChange: (s) {
        _background = s != AppLifecycleState.resumed && s != AppLifecycleState.inactive;
        _apply();
      },
    );
    if (prefs.on && t.enabled) unawaited(_ensure());
    notifyListeners();
  }

  /// The open pausing overlays (specs/pause.md names) and the open phone app id, or null.
  void setContext(Iterable<String> overlays, String? phoneApp) {
    _overlays = List.of(overlays);
    _phoneApp = phoneApp;
    _apply();
  }

  /// The city of the running game: breaks in its language; a new city starts a new session.
  Future<void> setCity(String cityId) async {
    if (_city == cityId) return;
    _city = cityId;
    _talk = null;
    _device?.stopSpeech();
    final t = _t;
    if (t == null || !t.talk.enabled) return;
    try {
      final c = talkCity(jsonDecode(await talkManifest()), cityId);
      if (c != null && _city == cityId) {
        _talk = TalkSession(c, everySongs: t.talk.everySongs, seed: math.Random().nextInt(1 << 32));
      }
    } catch (_) {
      // No manifest in this build: no breaks.
    }
  }

  void _onSong() {
    final d = _device, t = _t, talk = _talk;
    if (d == null || t == null || talk == null || _talking || output != RadioOutput.play) return;
    final next = talk.song();
    if (next == null) return;
    _talking = true;
    final fade = Duration(milliseconds: (t.talk.fadeS * 1000).round());
    _apply(fade);
    unawaited(
      d
          .speak(
            ['$artAssetRoot${next.$1}', '$artAssetRoot${next.$2}'],
            _speechGain(),
            Duration(milliseconds: (t.talk.gapS * 1000).round()),
            fade,
          )
          .then((_) {
            _talking = false;
            _apply(fade);
          }),
    );
  }

  double _speechGain() => prefs.volume * tuning.talk.gain * (output == RadioOutput.duck ? tuning.duck : 1);

  /// True while a host break plays (tests, debug).
  bool get talking => _talking;

  Future<void> _ensure() async {
    if (_device != null || _suspended) return;
    final d = _device = _makeDevice();
    _songSub = d.songs.listen((_) => _onSong());
    _systemSub = d.system.listen((e) {
      _interrupted = e.interrupted;
      _systemDuck = e.ducked;
      _apply();
    });
    final ok = await d.start(stations, radioMix(tuning), math.Random().nextInt(1 << 32), tuning.bufferS);
    if (!ok) {
      // No audio on this device: try again on the next tap.
      await _systemSub?.cancel();
      _device = null;
      return;
    }
    _ready = true;
    debugPrint('radio: on air (${stations.length} stations)');
    _apply();
  }

  void _apply([Duration fade = Duration.zero]) {
    final d = _device;
    final t = _t;
    if (d == null || t == null || !_ready) return;
    // A pause or the radio off drops a host break; a duck lowers it with the music.
    if (_talking && output != RadioOutput.play && output != RadioOutput.duck) {
      d.stopSpeech();
    } else if (_talking) {
      d.speechVolume(_speechGain());
    }
    final idx = math.max(0, ids.indexOf(prefs.station));
    if (prefs.on && idx != _tuned) {
      d.tune(idx);
      _tuned = idx;
    }
    final o = output;
    final fade = Duration(milliseconds: (t.pauseFadeS * 1000).round());
    if (o != _applied) {
      d.run(o == RadioOutput.play || o == RadioOutput.duck, fade);
      _applied = o;
    }
    final v = (o == RadioOutput.duck ? prefs.volume * t.duck : prefs.volume) * (_talking ? t.talk.duck : 1);
    if (v != _appliedVolume) {
      d.volume(v, fade);
      _appliedVolume = v;
    }
  }

  void _set(RadioPrefs p, {bool toast = false}) {
    prefs = p;
    if (p.on && (_t?.enabled ?? false)) unawaited(_ensure());
    _apply();
    _save();
    if (toast) toastSerial++;
    notifyListeners();
  }

  /// The `radio` switch of specs/diag.md v2: suspended = the device is disposed (the synth isolate
  /// ends), not just muted; the stored setting stays as it is.
  bool get suspended => _suspended;
  bool _suspended = false;
  set suspended(bool v) {
    if (v == _suspended) return;
    _suspended = v;
    if (v) {
      final d = _device;
      _device = null;
      _ready = false;
      _applied = null;
      _appliedVolume = -1;
      _tuned = -1;
      _talking = false;
      unawaited(_systemSub?.cancel());
      unawaited(_songSub?.cancel());
      unawaited(d?.dispose());
    } else if (prefs.on && (_t?.enabled ?? false)) {
      unawaited(_ensure());
    }
    notifyListeners();
  }

  /// HUD tap: off → on, next station, off after the last (spec "UI"); shows the toast.
  void cycle() => _set(radioHudCycle(prefs, ids), toast: true);

  /// Controller d-pad right / left (specs/radio.md "UI"): the next / previous station without the
  /// "off" position; shows the toast.
  void padStep(int dir) => _set(radioPadStep(prefs, ids, dir), toast: true);

  /// Controller X (specs/radio.md "UI"): on with the last station / off; shows the toast.
  void padToggle() => _set(prefs.copyWith(on: !prefs.on), toast: true);

  /// The Radio app: tune [id] and play.
  void select(String id) => _set(prefs.copyWith(on: true, station: id));

  void toggle() => _set(prefs.copyWith(on: !prefs.on));

  void setVolume(double v) => _set(prefs.copyWith(volume: v.clamp(0.0, 1.0)));

  @override
  void dispose() {
    _life?.dispose();
    unawaited(_systemSub?.cancel());
    unawaited(_songSub?.cancel());
    unawaited(_device?.dispose());
    super.dispose();
  }
}

/// The app's one radio (device setting, plays across city switches).
final radio = RadioController();

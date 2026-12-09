import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'orientation.dart';
import 'pad_reader.dart';
import 'pad_settings.dart';
import 'pad_source.dart';

/// Applies the wanted orientations (and the system UI mode that goes with them).
typedef OrientationApplier = Future<void> Function(List<DeviceOrientation> o);

/// Starts a one-shot timer (injectable for tests).
typedef PadTimerFactory = Timer Function(Duration d, void Function() f);

/// Landscape hides the status bar and lets the home indicator auto-hide; portrait goes back to
/// the default edge-to-edge mode (specs/gamepad.md "Orientace (F)", plans/M12_GAMEPAD.md J0). An app
/// that never went landscape keeps its system UI mode untouched.
Future<void> systemOrientation(List<DeviceOrientation> o) async {
  await SystemChrome.setPreferredOrientations(o);
  final land = wantsLandscape(o);
  if (land == _immersive) return;
  _immersive = land;
  await SystemChrome.setEnabledSystemUIMode(land ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
}

bool _immersive = false;

/// The app's controller (one per app, like the camera view): the reader of the first connected
/// controller, the device settings, the connection as the game sees it (short drop-outs within
/// [graceS] are ignored) and the orientation that follows from it.
class GamepadService extends ChangeNotifier {
  GamepadService({
    PadSource? source,
    GamepadPrefsStore? store,
    OrientationApplier? applyOrientation,
    PadTimerFactory? timer,
    bool? phone,
  }) : _isPhone = phone,
       reader = PadReader(source ?? GamepadsPadSource()),
       _store = store ?? FileGamepadPrefsStore(),
       _apply = applyOrientation ?? systemOrientation,
       _timer = timer ?? Timer.new {
    reader.onChange = _readerChanged;
  }

  final PadReader reader;
  final GamepadPrefsStore _store;
  final OrientationApplier _apply;
  final PadTimerFactory _timer;
  bool? _isPhone;

  GamepadPrefs get prefs => _prefs;
  GamepadPrefs _prefs = const GamepadPrefs();

  /// A phone (orientation follows the controller); decided once from the screen size at start.
  bool get phone => _isPhone ?? false;

  /// Connected as the game sees it: true at once on connect, false only after [graceS].
  bool get connected => _connected;
  bool _connected = false;

  /// `gamepad.disconnect_grace_s`, set by the game from the tuning (0 before a game runs).
  double graceS = 0;

  /// Off for automated runs (`?bench`, demo, autopilot ignore the controller).
  bool enabled = true;

  /// Called after a connect / a disconnect past the grace (the game screen: toast, pause, HUD).
  final List<VoidCallback> onConnected = [];
  final List<VoidCallback> onDisconnected = [];

  Timer? _grace;
  List<DeviceOrientation>? _applied;

  /// The orientations asked for now.
  List<DeviceOrientation> get wanted => orientations(phone: phone, connected: _connected, rotate: _prefs.rotate);

  bool get landscape => wantsLandscape(wanted);

  /// App start, before the first frame: settings, the controllers connected now (at most
  /// [timeout]) and the orientation that follows.
  Future<void> start({Duration timeout = const Duration(milliseconds: 400)}) async {
    _isPhone ??= _screenIsPhone();
    _prefs = await _store.read();
    reader.start();
    _starting = true;
    try {
      await reader.refresh().timeout(timeout);
    } catch (_) {}
    _starting = false;
    _connected = enabled && reader.connected;
    await _orient();
    notifyListeners();
  }

  static bool _screenIsPhone() {
    final views = ui.PlatformDispatcher.instance.views;
    if (views.isEmpty) return false;
    final v = views.first;
    return isPhone(defaultTargetPlatform, v.physicalSize / v.devicePixelRatio);
  }

  /// Back from the background: ask again which controllers are connected.
  Future<void> resumed() => reader.refresh();

  bool _starting = false;

  void _readerChanged(bool on) {
    // At start the connection is read once after the list (no toast, orientation before the first frame).
    if (!enabled || _starting) return;
    if (on) {
      _grace?.cancel();
      _grace = null;
      if (_connected) {
        notifyListeners();
        return;
      }
      _connected = true;
      unawaited(_orient());
      notifyListeners();
      for (final f in [...onConnected]) {
        f();
      }
      return;
    }
    if (!_connected) return;
    _grace?.cancel();
    final ms = (graceS * 1000).round();
    if (ms <= 0) {
      _lost();
    } else {
      _grace = _timer(Duration(milliseconds: ms), _lost);
    }
  }

  void _lost() {
    _grace = null;
    if (reader.connected || !_connected) return;
    _connected = false;
    unawaited(_orient());
    notifyListeners();
    for (final f in [...onDisconnected]) {
      f();
    }
  }

  Future<void> _orient() async {
    final w = wanted;
    if (_applied != null && listEquals(_applied, w)) return;
    _applied = w;
    try {
      await _apply(w);
    } catch (_) {}
  }

  Future<void> setRotate(bool v) async {
    _prefs = _prefs.copyWith(rotate: v);
    notifyListeners();
    await _orient();
    await _store.write(_prefs);
  }

  Future<void> setInvertY(bool v) async {
    _prefs = _prefs.copyWith(invertY: v);
    notifyListeners();
    await _store.write(_prefs);
  }

  @override
  void dispose() {
    _grace?.cancel();
    reader.dispose();
    super.dispose();
  }
}

/// The app's controller service; main() starts it before runApp.
GamepadService gamepad = GamepadService();

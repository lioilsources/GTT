/// Game controller, specs/gamepad.md v2 (P0, vector module `gamepad`): raw controller state in per
/// mille (axes, buttons in W3C standard order 0..15) to the drive input, the look vector and edge
/// actions. Integers only; one step per frame of the game loop. The same code as
/// web/src/gamepad/rules.ts.
library;

import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// `drive`, `overlay` or `minigame`.
const gamepadModes = ['drive', 'overlay', 'minigame'];

/// Button ids by W3C standard index (A bottom, B right, X left, Y top); 16 = Home is never read.
const gamepadButtonIds = [
  'a', 'b', 'x', 'y', 'l1', 'r1', 'l2', 'r2', 'options', 'menu', 'l3', 'r3', 'up', 'down', 'left', 'right', //
];

/// Held actions per mode (spec "Config").
const gamepadHeld = <String, List<String>>{
  'drive': ['boost', 'brake', 'throttle', 'handbrake', 'horn', 'look_back'],
  'overlay': [],
  'minigame': ['pointer'],
};

/// Edge actions per mode (spec "Config").
const gamepadEdge = <String, List<String>>{
  'drive': [
    'hop', 'ctx1', 'ctx2', 'view_next', 'view_prev', 'radio_next', 'radio_prev', 'radio_toggle', 'daynight', //
    'passport', 'phone', 'hud',
  ],
  'overlay': ['confirm', 'back', 'close', 'tab_prev', 'tab_next', 'nav'],
  'minigame': ['pause', 'nav'],
};

const _navDirs = ['up', 'down', 'left', 'right'];

/// v2: allowed left stick Y actions while driving.
const gamepadStickActions = ['boost', 'handbrake', 'none'];

class GamepadConfig {
  const GamepadConfig({
    required this.deadPm,
    required this.expoPm,
    required this.trigDeadPm,
    required this.onPm,
    required this.offPm,
    required this.navOnPm,
    required this.navFirstMs,
    required this.navRepeatMs,
    required this.yOnPm,
    required this.yOffPm,
    required this.stickUp,
    required this.stickDown,
    required this.map,
  });

  static const _ints = [
    'deadPm', 'expoPm', 'trigDeadPm', 'onPm', 'offPm', 'navOnPm', 'navFirstMs', 'navRepeatMs', 'yOnPm', 'yOffPm', //
  ];

  /// Throws [ArgumentError] when a field is missing or not an integer, or the spec's "init selže" list.
  factory GamepadConfig.fromJson(Map<String, Object?> j) {
    Never bad() => throw ArgumentError('gamepad: bad config');
    for (final k in _ints) {
      if (j[k] is! int) bad();
    }
    final m = j['map'];
    if (m is! Map) bad();
    final map = <String, List<String>>{};
    for (final mode in gamepadModes) {
      final row = m[mode];
      if (row is! List || row.any((a) => a is! String)) bad();
      map[mode] = List.unmodifiable(row.cast<String>());
    }
    final stick = j['stick'];
    if (stick is! Map || stick['up'] is! String || stick['down'] is! String) bad();
    int i(String k) => j[k]! as int;
    return GamepadConfig(
      deadPm: i('deadPm'),
      expoPm: i('expoPm'),
      trigDeadPm: i('trigDeadPm'),
      onPm: i('onPm'),
      offPm: i('offPm'),
      navOnPm: i('navOnPm'),
      navFirstMs: i('navFirstMs'),
      navRepeatMs: i('navRepeatMs'),
      yOnPm: i('yOnPm'),
      yOffPm: i('yOffPm'),
      stickUp: stick['up']! as String,
      stickDown: stick['down']! as String,
      map: Map.unmodifiable(map),
    )..check();
  }

  final int deadPm, expoPm, trigDeadPm, onPm, offPm, navOnPm, navFirstMs, navRepeatMs;

  /// v2: left stick Y hysteresis while driving.
  final int yOnPm, yOffPm;

  /// v2: left stick up / down action while driving (`boost`, `handbrake` or `none`).
  final String stickUp, stickDown;

  /// Mode → 16 action names in button index order.
  final Map<String, List<String>> map;

  void check() {
    Never bad() => throw ArgumentError('gamepad: bad config');
    if (deadPm < 0 || deadPm >= 1000 || expoPm < 0 || expoPm > 1000) bad();
    if (trigDeadPm < 0 || trigDeadPm >= 1000 || offPm < 0 || offPm > onPm || onPm >= 1000) bad();
    if (navOnPm <= 0 || navOnPm > 1000 || navFirstMs < 1 || navRepeatMs < 1) bad();
    if (yOffPm < 0 || yOffPm > yOnPm || yOnPm > 1000 || yOnPm <= 0) bad();
    if (!gamepadStickActions.contains(stickUp) || !gamepadStickActions.contains(stickDown)) bad();
    for (final mode in gamepadModes) {
      final row = map[mode];
      if (row == null || row.length != 16) bad();
      for (var i = 0; i < 16; i++) {
        final a = row[i];
        if (a == 'none') continue;
        if (!gamepadHeld[mode]!.contains(a) && !gamepadEdge[mode]!.contains(a)) bad();
        if (a == 'nav' && i < 12) bad();
      }
    }
  }

  Map<String, Object?> toJson() => {
    'deadPm': deadPm,
    'expoPm': expoPm,
    'trigDeadPm': trigDeadPm,
    'onPm': onPm,
    'offPm': offPm,
    'navOnPm': navOnPm,
    'navFirstMs': navFirstMs,
    'navRepeatMs': navRepeatMs,
    'yOnPm': yOnPm,
    'yOffPm': yOffPm,
    'stick': {'up': stickUp, 'down': stickDown},
    'map': {for (final m in gamepadModes) m: map[m]},
  };
}

/// The P0 config from `gamepad` in content/tuning.yaml.
GamepadConfig gamepadConfig(Tuning t) {
  final g = t.gamepad;
  final m = g.map.toJson();
  List<String> row(String mode) => [for (final id in gamepadButtonIds) (m[mode]! as Map)[id]! as String];
  return GamepadConfig(
    deadPm: g.stickDeadPm,
    expoPm: g.steerExpoPm,
    trigDeadPm: g.triggerDeadPm,
    onPm: g.boostOnPm,
    offPm: g.boostOffPm,
    navOnPm: g.navOnPm,
    navFirstMs: g.navRepeatFirstMs,
    navRepeatMs: g.navRepeatMs,
    yOnPm: g.stickYOnPm,
    yOffPm: g.stickYOffPm,
    stickUp: g.map.stick.up,
    stickDown: g.map.stick.down,
    map: {for (final mode in gamepadModes) mode: row(mode)},
  )..check();
}

class GamepadState {
  GamepadState({
    this.mode = '',
    this.down = 0,
    this.blocked = 0,
    this.navDir = '',
    this.navMs = 0,
    this.stickY = '',
    this.steer = 0,
    this.brake = 0,
    this.throttle = 0,
    this.boost = false,
    this.handbrake = false,
    this.horn = false,
    this.lookBack = false,
    this.pointer = false,
    this.lx = 0,
    this.ly = 0,
    this.rx = 0,
    this.ry = 0,
    List<String>? actions,
  }) : actions = actions ?? [];

  /// `''` after init, else the mode of the last step.
  String mode;
  int down, blocked;

  /// `''`, `up`, `down`, `left`, `right`.
  String navDir;
  int navMs;

  /// v2: left stick Y while driving with hysteresis: `''`, `up`, `down`, `held` (deflected at a mode change).
  String stickY;
  int steer, brake;

  /// v2: throttle 0..1000 (R2 analog, boost = full).
  int throttle;
  bool boost, handbrake, horn, lookBack, pointer;
  int lx, ly, rx, ry;
  List<String> actions;

  Map<String, Object?> toJson() => {
    'mode': mode,
    'down': down,
    'blocked': blocked,
    'navDir': navDir,
    'navMs': navMs,
    'stickY': stickY,
    'steer': steer,
    'brake': brake,
    'throttle': throttle,
    'boost': boost,
    'handbrake': handbrake,
    'horn': horn,
    'lookBack': lookBack,
    'pointer': pointer,
    'lx': lx,
    'ly': ly,
    'rx': rx,
    'ry': ry,
    'actions': actions,
  };
}

class GamepadAction {
  const GamepadAction({
    this.dtMs = 16,
    this.mode = 'drive',
    this.axes = const [0, 0, 0, 0],
    this.buttons = const [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  });

  final int dtMs;
  final String mode;
  final List<int> axes;
  final List<int> buttons;

  Map<String, Object?> toJson() => {
    'by': 'player',
    'op': 'step',
    'dtMs': dtMs,
    'mode': mode,
    'axes': axes,
    'buttons': buttons,
  };
}

/// Largest r with r² ≤ n (n ≥ 0).
int _isqrt(int n) {
  if (n <= 0) return 0;
  var r = math.sqrt(n).floor();
  while (r * r > n) {
    r--;
  }
  while ((r + 1) * (r + 1) <= n) {
    r++;
  }
  return r;
}

/// Radial dead zone of one stick (spec step 3).
(int, int) gamepadDeadZone(int x, int y, int deadPm) {
  final len = _isqrt(x * x + y * y);
  if (len <= deadPm) return (0, 0);
  final l = math.min(1000, ((len - deadPm) * 1000) ~/ (1000 - deadPm));
  return ((x * l) ~/ len, (y * l) ~/ len);
}

/// One step (spec "Pravidla step"); returns a new state.
GamepadState gamepadStep(GamepadConfig c, GamepadState prev, GamepadAction a) {
  final s = GamepadState();
  // 1. press with hysteresis
  var down = prev.down;
  for (var i = 0; i < 16; i++) {
    final v = a.buttons[i];
    if (v > c.onPm) {
      down |= 1 << i;
    } else if (v < c.offPm) {
      down &= ~(1 << i);
    }
  }
  // 2. safety latch after a mode change
  var blocked = prev.blocked;
  if (a.mode != prev.mode) blocked |= down;
  blocked &= down;
  final live = down & ~blocked;
  final edge = live & ~prev.down;
  // 3. dead zones
  final (lx, ly) = gamepadDeadZone(a.axes[0], a.axes[1], c.deadPm);
  final (rx, ry) = gamepadDeadZone(a.axes[2], a.axes[3], c.deadPm);
  s
    ..lx = lx
    ..ly = ly
    ..rx = rx
    ..ry = ry;
  final map = c.map[a.mode]!;
  bool held(String action) {
    for (var i = 0; i < 16; i++) {
      if (map[i] == action && (live & (1 << i)) != 0) return true;
    }
    return false;
  }

  // 4. drive
  if (a.mode == 'drive') {
    final ax = lx.abs();
    final st = (ax * (1000 - c.expoPm) * 1000 + c.expoPm * ax * ax) ~/ 1000000;
    s.steer = lx < 0 ? -st : st;
    // Max over the buttons with [action]: triggers gradually from their own dead zone, not from the
    // press threshold; other buttons 1000 while live.
    int pedal(String action) {
      var out = 0;
      for (var i = 0; i < 16; i++) {
        if (map[i] != action || (blocked & (1 << i)) != 0) continue;
        final v = a.buttons[i];
        final analog = i == 6 || i == 7;
        final b = analog
            ? (v <= c.trigDeadPm ? 0 : ((v - c.trigDeadPm) * 1000) ~/ (1000 - c.trigDeadPm))
            : (live & (1 << i)) != 0
            ? 1000
            : 0;
        out = math.max(out, b);
      }
      return out;
    }

    // v2: left stick Y with hysteresis.
    var y = prev.stickY;
    if (a.mode != prev.mode) {
      y = ly.abs() > c.yOffPm ? 'held' : '';
    } else if (y == 'held') {
      y = ly.abs() <= c.yOffPm ? '' : 'held';
    } else {
      if (y == 'up' && ly < c.yOffPm) {
        y = '';
      } else if (y == 'down' && ly > -c.yOffPm) {
        y = '';
      }
      if (y.isEmpty) y = ly >= c.yOnPm ? 'up' : (ly <= -c.yOnPm ? 'down' : '');
    }
    final p = y == 'up' ? c.stickUp : (y == 'down' ? c.stickDown : 'none');
    s
      ..stickY = y
      ..brake = pedal('brake')
      ..throttle = pedal('throttle')
      ..boost = held('boost') || p == 'boost'
      ..handbrake = held('handbrake') || p == 'handbrake'
      ..horn = held('horn')
      ..lookBack = held('look_back');
    if (s.boost) s.throttle = 1000;
  }
  // 5. pointer
  s.pointer = a.mode == 'minigame' && held('pointer');
  // 6. edge actions
  final edgeOk = gamepadEdge[a.mode]!;
  for (var i = 0; i < 16; i++) {
    final m = map[i];
    if ((edge & (1 << i)) != 0 && m != 'nav' && edgeOk.contains(m)) s.actions.add(m);
  }
  // 7. focus steps
  if (a.mode == 'drive') {
    s
      ..navDir = ''
      ..navMs = 0;
  } else {
    var d = '';
    for (var k = 0; k < 4; k++) {
      final i = 12 + k;
      if (map[i] == 'nav' && (live & (1 << i)) != 0) {
        d = _navDirs[k];
        break;
      }
    }
    if (d.isEmpty) {
      final m = math.max(lx.abs(), ly.abs());
      if (m >= c.navOnPm) {
        d = lx.abs() > ly.abs() ? (lx > 0 ? 'right' : 'left') : (ly > 0 ? 'up' : 'down');
      }
    }
    if (d.isEmpty) {
      s
        ..navDir = ''
        ..navMs = 0;
    } else if (d != prev.navDir) {
      s.actions.add('nav_$d');
      s
        ..navDir = d
        ..navMs = c.navFirstMs;
    } else {
      s
        ..navDir = d
        ..navMs = prev.navMs - a.dtMs;
      if (s.navMs <= 0) {
        s.actions.add('nav_$d');
        s.navMs += c.navRepeatMs;
        if (s.navMs <= 0) s.navMs = c.navRepeatMs;
      }
    }
  }
  // 8.
  s
    ..mode = a.mode
    ..down = down
    ..blocked = blocked;
  return s;
}

class GamepadRules extends MgRules<GamepadState, GamepadAction, Map<String, Object?>> {
  @override
  String get id => 'gamepad';
  @override
  int get specVersion => 2;

  GamepadConfig? _cfg;
  GamepadConfig get config => _cfg ?? (throw StateError('gamepad: init first'));

  @override
  GamepadState init(Map<String, Object?> config, int seed) => initWith(GamepadConfig.fromJson(config));

  GamepadState initWith(GamepadConfig c) {
    c.check();
    _cfg = c;
    return GamepadState();
  }

  @override
  List<GamepadAction> legalActions(GamepadState s) => const [GamepadAction()];

  @override
  GamepadState apply(GamepadState state, GamepadAction a) {
    final okAxes = a.axes.length == 4 && a.axes.every((v) => v >= -1000 && v <= 1000);
    final okButtons = a.buttons.length == 16 && a.buttons.every((v) => v >= 0 && v <= 1000);
    if (a.dtMs < 0 || !gamepadModes.contains(a.mode) || !okAxes || !okButtons) {
      throw IllegalAction(id, a.toJson());
    }
    return gamepadStep(config, state, a);
  }

  @override
  GamepadAction aiAction(GamepadState state, int level, Prng ai) => throw UnsupportedError('gamepad: no opponent');

  @override
  Map<String, Object?>? result(GamepadState state) => null;

  @override
  GamepadAction actionFromJson(Map<String, Object?> j) {
    final axes = j['axes'], buttons = j['buttons'];
    if (j['by'] != 'player' ||
        j['op'] != 'step' ||
        j['dtMs'] is! int ||
        j['mode'] is! String ||
        axes is! List ||
        axes.any((v) => v is! int) ||
        buttons is! List ||
        buttons.any((v) => v is! int)) {
      throw IllegalAction(id, j);
    }
    return GamepadAction(
      dtMs: j['dtMs']! as int,
      mode: j['mode']! as String,
      axes: List.unmodifiable(axes.cast<int>()),
      buttons: List.unmodifiable(buttons.cast<int>()),
    );
  }

  @override
  Map<String, Object?> stateToJson(GamepadState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(Map<String, Object?> r) => r;
}

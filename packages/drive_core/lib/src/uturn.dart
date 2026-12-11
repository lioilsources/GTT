import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

import 'drivetrain.dart';

/// Quick 180 (J-turn) and donut gate, specs/drive.md v6 "Brána otočky a donutu" (P0, vector module
/// `drive`): decides from integer inputs, one action per fixed drive step, when the spin or the donut
/// starts, ends or is called off. The motion is physics ([Car.drive] steps 3b and 3c, P1). Port of
/// web/src/drive/uturn.ts.
class UturnConfig {
  const UturnConfig({
    required this.minSpeedCms,
    required this.minSteerPm,
    required this.windowSteps,
    required this.maxSteps,
    required this.turnMrad,
    required this.cooldownSteps,
    required this.donutMaxCms,
    required this.donutSteerPm,
    required this.lapMrad,
    this.throttleHold = false,
  });

  /// Config from tuning: seconds become fixed drive steps (`round(s · step_hz)`); v6 [throttleHold]
  /// from the car's drivetrain [d] (null = no drivetrain, false).
  factory UturnConfig.fromTuning(TuningDrive t, [Drivetrain? d]) {
    final u = t.uturn;
    int steps(double s) => (s * t.stepHz).round();
    return UturnConfig(
      minSpeedCms: (u.minMps * 100).round(),
      minSteerPm: (u.minSteer * 1000).round(),
      windowSteps: steps(u.windowS),
      maxSteps: steps(u.maxS),
      turnMrad: u.turnMrad,
      cooldownSteps: steps(u.cooldownS),
      donutMaxCms: (t.donut.maxMps * 100).round(),
      donutSteerPm: (t.donut.minSteer * 1000).round(),
      lapMrad: t.donut.lapMrad,
      throttleHold: d?.donutThrottleHold ?? false,
    );
  }

  factory UturnConfig.fromJson(Map<String, Object?> j) => UturnConfig(
    minSpeedCms: j['minSpeedCms'] as int,
    minSteerPm: j['minSteerPm'] as int,
    windowSteps: j['windowSteps'] as int,
    maxSteps: j['maxSteps'] as int,
    turnMrad: j['turnMrad'] as int,
    cooldownSteps: j['cooldownSteps'] as int,
    donutMaxCms: j['donutMaxCms'] as int,
    donutSteerPm: j['donutSteerPm'] as int,
    lapMrad: j['lapMrad'] as int,
    throttleHold: j['throttleHold'] as bool,
  );

  final int minSpeedCms;
  final int minSteerPm;
  final int windowSteps;
  final int maxSteps;
  final int turnMrad;
  final int cooldownSteps;

  /// v5 donut.
  final int donutMaxCms;
  final int donutSteerPm;
  final int lapMrad;

  /// v6: throttle (boost) keeps the donut going without the handbrake (rear-wheel drive).
  final bool throttleHold;
}

/// Mutable gate state; [UturnRules.apply] works on a copy, the car steps its own in place.
class UturnState {
  UturnState({
    this.phase = 'drive',
    this.hb = false,
    this.held = 0,
    this.dir = 0,
    this.spin = 0,
    this.cool = 0,
    this.turns = 0,
    this.aborts = 0,
    this.donuts = 0,
    this.lap = 0,
    this.laps = 0,
    this.last = '',
  });

  /// `drive`, `spin` or `donut` (v5).
  String phase;
  bool hb;
  int held;
  int dir;
  int spin;
  int cool;
  int turns;
  int aborts;
  int donuts;
  int lap;
  int laps;

  /// This step's event: '', `start`, `turn`, `abort`, `donut`, `lap` or `donutEnd`.
  String last;

  UturnState copy() => UturnState(
    phase: phase,
    hb: hb,
    held: held,
    dir: dir,
    spin: spin,
    cool: cool,
    turns: turns,
    aborts: aborts,
    donuts: donuts,
    lap: lap,
    laps: laps,
    last: last,
  );

  Map<String, Object?> toJson() => {
    'phase': phase,
    'hb': hb,
    'held': held,
    'dir': dir,
    'spin': spin,
    'cool': cool,
    'turns': turns,
    'aborts': aborts,
    'donuts': donuts,
    'lap': lap,
    'laps': laps,
    'last': last,
  };
}

/// The only action: one fixed drive step.
class UturnAction {
  UturnAction({
    this.handbrake = false,
    this.throttle = false,
    this.steerPm = 0,
    this.speedCms = 0,
    this.rotMrad = 0,
    this.hit = false,
  });

  bool handbrake;

  /// v6: boost or the throttle key is held.
  bool throttle;
  int steerPm;
  int speedCms;
  int rotMrad;
  bool hit;

  Map<String, Object?> toJson() => {
    'by': 'player',
    'op': 'step',
    'handbrake': handbrake,
    'throttle': throttle,
    'steerPm': steerPm,
    'speedCms': speedCms,
    'rotMrad': rotMrad,
    'hit': hit,
  };

  @override
  String toString() => toJson().toString();
}

/// One step of the gate; mutates and returns [s].
UturnState uturnStep(UturnConfig c, UturnState s, UturnAction a) {
  s.last = '';
  s.cool = s.cool > 0 ? s.cool - 1 : 0;
  s.held = a.handbrake ? (s.hb ? (s.held + 1 < c.windowSteps + 1 ? s.held + 1 : c.windowSteps + 1) : 0) : 0;
  s.hb = a.handbrake;
  if (s.phase == 'drive') {
    if (a.handbrake &&
        s.held <= c.windowSteps &&
        s.cool == 0 &&
        a.speedCms >= c.minSpeedCms &&
        a.steerPm.abs() >= c.minSteerPm) {
      s
        ..phase = 'spin'
        ..dir = a.steerPm > 0 ? -1 : 1
        ..spin = 0
        ..last = 'start';
    } else if (a.handbrake &&
        s.cool == 0 &&
        a.speedCms.abs() <= c.donutMaxCms &&
        a.steerPm.abs() >= c.donutSteerPm) {
      // v5 donut: slow or standing, handbrake + full lock.
      s
        ..phase = 'donut'
        ..dir = a.steerPm > 0 ? -1 : 1
        ..lap = 0
        ..donuts += 1
        ..last = 'donut';
    }
    return s;
  }
  if (s.phase == 'donut') {
    if (a.hit) {
      s
        ..phase = 'drive'
        ..dir = 0
        ..last = 'abort'
        ..aborts += 1
        ..cool = c.cooldownSteps;
    } else if ((!a.handbrake && !(c.throttleHold && a.throttle)) || a.steerPm.abs() < c.donutSteerPm) {
      s
        ..phase = 'drive'
        ..dir = 0
        ..last = 'donutEnd';
    } else {
      s.dir = a.steerPm > 0 ? -1 : 1;
      if (a.rotMrad >= (s.lap + 1) * c.lapMrad) {
        s
          ..lap += 1
          ..laps += 1
          ..last = 'lap';
      }
    }
    return s;
  }
  s.spin += 1;
  var end = '';
  if (a.hit) {
    end = 'abort';
  } else if (a.rotMrad >= c.turnMrad) {
    end = 'turn';
  } else if (s.spin >= c.maxSteps) {
    end = 'abort';
  }
  if (end.isNotEmpty) {
    if (end == 'turn') {
      s.turns += 1;
    } else {
      s.aborts += 1;
    }
    s
      ..last = end
      ..phase = 'drive'
      ..dir = 0
      ..spin = 0
      ..cool = c.cooldownSteps;
  }
  return s;
}

class UturnRules extends MgRules<UturnState, UturnAction, Map<String, Object?>> {
  @override
  String get id => 'drive';
  @override
  int get specVersion => 8;

  UturnConfig? _cfg;
  UturnConfig get config => _cfg ?? (throw StateError('drive: init first'));

  @override
  UturnState init(Map<String, Object?> config, int seed) {
    _cfg = UturnConfig.fromJson(config);
    return UturnState();
  }

  @override
  List<UturnAction> legalActions(UturnState s) => [UturnAction()];

  @override
  UturnState apply(UturnState state, UturnAction a) {
    if (a.steerPm < -1000 || a.steerPm > 1000 || a.rotMrad < 0) throw IllegalAction(id, a);
    return uturnStep(config, state.copy(), a);
  }

  @override
  UturnAction aiAction(UturnState state, int level, Prng ai) => throw UnsupportedError('drive: no opponent');

  @override
  Map<String, Object?>? result(UturnState state) => null;

  @override
  UturnAction actionFromJson(Map<String, Object?> j) {
    if (j['by'] != 'player' ||
        j['op'] != 'step' ||
        j['handbrake'] is! bool ||
        j['throttle'] is! bool ||
        j['hit'] is! bool ||
        j['steerPm'] is! int ||
        j['speedCms'] is! int ||
        j['rotMrad'] is! int) {
      throw IllegalAction(id, j);
    }
    return UturnAction(
      handbrake: j['handbrake']! as bool,
      throttle: j['throttle']! as bool,
      steerPm: j['steerPm']! as int,
      speedCms: j['speedCms']! as int,
      rotMrad: j['rotMrad']! as int,
      hit: j['hit']! as bool,
    );
  }

  @override
  Map<String, Object?> stateToJson(UturnState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(Map<String, Object?> r) => r;
}

import 'package:forge2d/forge2d.dart';
import 'package:world_engine/core.dart';

import 'car.dart';
import 'cars_rules.dart';
import 'drive_world.dart';
import 'parked.dart';
import 'ram.dart';

/// Hook payloads for later features: police reads `stolen`, dialogues play the owner's quip.
typedef CarEvent = ({String car, double x, double y});

/// The garage's parking point (spot kind `garage`), metres.
typedef GaragePoint = ({String id, double x, double y, double heading});

/// Cars of one session (specs/cars.md): the P0 ownership state, parked cars as dynamic bodies,
/// boarding and the garage. No UI; the HUD asks [candidate] / [atGarage] and calls [board] / [select].
/// Port of web/src/cars/fleet.ts.
class CarFleet {
  CarFleet(this.drive, this.specs, this.tuning, this.garage) {
    state = rules.start(CarsConfig.fromTuning(tuning.cars, {for (final e in specs.entries) e.key: e.value.price}));
    // Traffic drives round parked cars (specs/traffic.md step 8).
    drive.traffic?.parked = parked;
    // A parked car the tank threw somewhere it cannot stay is forgotten (specs/ram.md "Mizení").
    drive.ram.onParkedVanish = _remove;
  }

  final DriveWorld drive;
  final Map<String, CarSpec> specs;
  final Tuning tuning;
  final GaragePoint? garage;
  final rules = CarsRules();
  late CarsState state;
  final List<ParkedCar> parked = [];
  final Map<ParkedCar, Body> _bodies = {};

  /// Bumped when the parked set changes.
  int version = 0;

  final List<void Function(CarEvent)> onStolen = [];
  final List<void Function(CarEvent)> onOwnerQuip = [];
  final List<void Function(String car)> onCarChanged = [];

  /// A car bought in the garage (M1-S11: the loop saves).
  final List<void Function(String car, int price)> onBought = [];

  /// The car driven now: the test-drive car while one runs, else the car of the state.
  CarSpec get spec => specs[testing?.car ?? state.driving]!;

  /// Garage test drive (specs/testdrive.md, P2): the car tried and the game seconds left. The cars
  /// state does not know about it (`driving` stays the own car the player drove out with).
  TestDrive? testing;

  // ---------- parked cars

  void addChunk(ChunkData c) {
    final key = City.chunkKey(c.x, c.y);
    if (parked.any((p) => p.chunk == key)) return;
    final car = drive.car;
    final kept = [
      for (final p in parked)
        if (p.chunk == null) (x: p.x, y: p.y),
    ];
    for (final p in generateParked(
      drive.city.graph,
      c.x,
      c.y,
      key,
      tuning,
      specs,
      kept,
      (x: car.x, y: car.y),
      cityId: drive.city.id,
      leftHand: drive.city.leftHand,
    )) {
      _add(p);
    }
  }

  void removeChunk(ChunkData c) {
    final key = City.chunkKey(c.x, c.y);
    for (final p in parked.where((q) => q.chunk == key).toList()) {
      _remove(p);
    }
  }

  /// Pushed cars: copies the pose of awake bodies back (specs/cars.md "after the physics step").
  /// Called after every physics update, so a pushed car is drawn where its body is.
  void syncPoses() {
    for (final MapEntry(key: p, value: b) in _bodies.entries) {
      if (!b.isAwake) continue;
      final q = b.position, a = b.angle;
      if ((q.x - p.x).abs() + (q.y - p.y).abs() + (a - p.heading).abs() < 1e-3) continue;
      p
        ..x = q.x
        ..y = q.y
        ..heading = a;
      version++;
    }
  }

  /// Syncs the poses and forgets cars the player left behind once they are far away
  /// (cars.parked.forget_m).
  void update() {
    syncPoses();
    final c = drive.car, f = tuning.cars.parked.forgetM;
    for (final p in parked.toList()) {
      if (p.chunk == null && (p.x - c.x) * (p.x - c.x) + (p.y - c.y) * (p.y - c.y) > f * f) _remove(p);
    }
  }

  void _add(ParkedCar p) {
    final s = specs[p.carId];
    if (s == null) return;
    final d = tuning.drive, t = tuning.cars.parked;
    final hl = s.lengthM * tuning.carScale / 2, hw = s.widthM * tuning.carScale / 2;
    p
      ..hl = hl
      ..hw = hw;
    final body = drive.world.createBody(
      BodyDef(
        type: BodyType.dynamic,
        position: Vector2(p.x, p.y),
        rotation: Rot.fromAngle(p.heading),
        linearDamping: t.linearDamping,
        angularDamping: t.angularDamping,
      ),
    );
    final shape = body.createShape(
      Polygon.box(hl, hw),
      ShapeDef(
        density: s.mass * t.massFactor / (4 * hl * hw),
        filter: Filter(categoryBits: catParked, maskBits: Ram.parkedMask),
        material: SurfaceMaterial(friction: d.carFriction, restitution: d.carRestitution),
      ),
    );
    _bodies[p] = body;
    drive.ram.parked.add(RamParked(p, body, shape));
    parked.add(p);
    version++;
  }

  void _remove(ParkedCar p) {
    if (!parked.remove(p)) return;
    drive.ram.parked.removeWhere((r) => identical(r.car, p));
    _bodies.remove(p)?.destroy();
    version++;
  }

  // ---------- boarding

  bool _stopped(double limit) => drive.car.layer == 0 && drive.car.speed <= limit;

  /// The parked car the player can switch to now, or null.
  ParkedCar? candidate() {
    final t = tuning.cars;
    if (!_stopped(t.boardSpeedMps)) return null;
    // Not while it flies or lands (specs/ram.md "Hraniční případy").
    return boardCandidate(parked.where((p) => !p.ram.airborne), drive.car.x, drive.car.y, t.boardDistanceM);
  }

  ParkedCar? _seen;
  double _boardAge = double.infinity;
  double _garageAge = double.infinity;

  /// The parked car the context button boards now (set by [action]).
  ParkedCar? get boardTarget => _seen;

  /// The context button with hysteresis (cars.action_hold_s, specs/cars.md): call once per HUD
  /// tick with the time since the last call. Returns 'board', 'garage' or null; board wins.
  String? action(double dt) {
    final t = tuning.cars, c = drive.car;
    final now = candidate();
    if (now != null) {
      _seen = now;
      _boardAge = 0;
    } else {
      _boardAge += dt;
    }
    _garageAge = atGarage() ? 0 : _garageAge + dt;
    final s = _seen;
    double d2(double x, double y) => (x - c.x) * (x - c.x) + (y - c.y) * (y - c.y);
    if (s != null &&
        _boardAge <= t.actionHoldS &&
        c.layer == 0 &&
        parked.contains(s) &&
        d2(s.x, s.y) <= t.boardDistanceM * t.boardDistanceM) {
      return 'board';
    }
    final g = garage;
    if (g != null && _garageAge <= t.actionHoldS && c.layer == 0 && d2(g.x, g.y) <= t.garageRadiusM * t.garageRadiusM) {
      return 'garage';
    }
    if (_boardAge > t.actionHoldS) _seen = null;
    return null;
  }

  String get _currentOwner => state.owned.contains(state.driving) && !state.stolen ? 'player' : 'npc';

  /// "Přesednout": the current car stays parked, the player drives the parked one.
  void board(ParkedCar p) {
    // A test drive ends first: the own car is left parked here, the test car vanishes.
    endTest(notify: false);
    final c = drive.car;
    final left = ParkedCar(carId: state.driving, owner: _currentOwner, x: c.x, y: c.y, heading: c.heading);
    state = rules.apply(state, CarsAction.board(p.carId, p.owner));
    _remove(p);
    drive.replaceCar(spec, p.x, p.y, p.heading);
    _add(left);
    if (p.owner == 'npc') {
      final e = (car: p.carId, x: p.x, y: p.y);
      for (final f in onStolen) {
        f(e);
      }
      for (final f in onOwnerQuip) {
        f(e);
      }
    }
    for (final f in onCarChanged) {
      f(p.carId);
    }
  }

  // ---------- garage

  bool atGarage() {
    final g = garage;
    if (g == null || !_stopped(tuning.cars.garageSpeedMps)) return false;
    final c = drive.car, r = tuning.cars.garageRadiusM;
    return (c.x - g.x) * (c.x - g.x) + (c.y - g.y) * (c.y - g.y) <= r * r;
  }

  /// Owned cars in the garage list, in the order they were acquired.
  List<String> get owned => state.owned;

  bool canSelect(String car) => rules.legalActions(state).contains(CarsAction.select(car));

  /// Cars for sale (M1-S11 shows them once there is cash).
  List<String> buyable() => rules.buyable(state);

  void buy(String car) {
    final before = state.cash;
    state = rules.apply(state, CarsAction.buy(car));
    for (final f in onBought) {
      f(car, before - state.cash);
    }
  }

  /// Cash lives in the cars state (specs/economy.md); the economy writes it back here.
  void setCash(int cash) => state = state.copyWith(cash: cash < 0 ? 0 : cash);

  /// Loads a saved ownership state (specs/save.md); swaps the driven body when the car differs.
  void restore({required int cash, required List<String> owned, required String driving}) {
    final own = owned.where(specs.containsKey).toList();
    if (own.isEmpty) return;
    final car = own.contains(driving) ? driving : own.first;
    state = rules.start(
      CarsConfig(
        prices: {for (final e in specs.entries) e.key: e.value.price},
        cash: cash < 0 ? 0 : cash,
        owned: List.unmodifiable(own),
        driving: car,
      ),
    );
    if (drive.spec.id != car) {
      final c = drive.car;
      drive.replaceCar(spec, c.x, c.y, c.heading);
      for (final f in onCarChanged) {
        f(car);
      }
    }
  }

  /// Where a car from the garage appears: its parking point, or with [here] (the garage opened from
  /// the phone away from the spot, specs/testdrive.md v2) the player's car's place and heading.
  ({double x, double y, double heading}) _spawnPoint(GaragePoint g, bool here) {
    final c = drive.car;
    return here ? (x: c.x, y: c.y, heading: c.heading) : (x: g.x, y: g.y, heading: g.heading);
  }

  /// Drive out of the garage with an owned car; the current one stays inside (or is towed away).
  /// [here]: the garage list was opened from the phone away from the spot.
  void select(String car, {bool here = false}) {
    final g = garage;
    if (g == null) return;
    testing = null;
    final at = _spawnPoint(g, here);
    state = rules.apply(state, CarsAction.select(car));
    for (final p in parked.where((q) => q.chunk == null && q.owner == 'player' && q.carId == car).toList()) {
      _remove(p);
    }
    drive.replaceCar(spec, at.x, at.y, at.heading);
    for (final f in onCarChanged) {
      f(car);
    }
  }

  // ---------- test drive (specs/testdrive.md)

  /// A car for sale can be tried: a garage, a known car the player does not own.
  bool canTest(String car) => garage != null && specs.containsKey(car) && !state.owned.contains(car);

  /// Starts a test drive of [car] on the garage's parking point: the catalog car (no upgrades,
  /// default look), not owned. A stolen car is towed first (`select` of the first own car).
  bool startTest(String car, {bool here = false}) {
    final g = garage;
    if (g == null || !canTest(car)) return false;
    final at = _spawnPoint(g, here);
    if (state.stolen && state.owned.isNotEmpty) state = rules.apply(state, CarsAction.select(state.owned.first));
    // The own car stays in the garage: copies of it left parked in town go.
    for (final p in parked.where((q) => q.chunk == null && q.owner == 'player' && q.carId == state.driving).toList()) {
      _remove(p);
    }
    testing = TestDrive(car, tuning.cars.testDriveS);
    drive.replaceCar(spec, at.x, at.y, at.heading);
    for (final f in onCarChanged) {
      f(car);
    }
    return true;
  }

  /// Counts the test drive down by [dt] game seconds and ends it when the time is up. True when it
  /// ended on this call (the HUD shows "Zkušební jízda skončila").
  bool tickTest(double dt) {
    final t = testing;
    if (t == null) return false;
    t.left = t.left - dt < 0 ? 0 : t.left - dt;
    return t.left <= 0 && endTest();
  }

  /// Ends a test drive: the own car of the state comes back in place of the test car (same place
  /// and heading, at rest). False when none ran.
  bool endTest({bool notify = true}) {
    if (testing == null) return false;
    testing = null;
    final c = drive.car;
    drive.replaceCar(spec, c.x, c.y, c.heading);
    if (notify) {
      for (final f in onCarChanged) {
        f(state.driving);
      }
    }
    return true;
  }

  /// Debug cash (specs/testdrive.md "Ladicí hotovost"): cash += economy.debug_grant.
  int grantDebugCash() {
    setCash(state.cash + tuning.economy.debugGrant);
    return state.cash;
  }
}

/// A running test drive (specs/testdrive.md): the car tried and the game seconds left.
class TestDrive {
  TestDrive(this.car, this.left);
  final String car;
  double left;
}

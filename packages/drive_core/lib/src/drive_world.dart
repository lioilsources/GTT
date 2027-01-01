import 'dart:math' as math;

import 'package:forge2d/forge2d.dart';
import 'package:world_engine/core.dart';

import 'car.dart';
import 'controls.dart';
import 'flow.dart';
import 'hop.dart';
import 'nature.dart';
import 'pedestrians.dart' show CarPose;
import 'props.dart';
import 'ram.dart';
import 'slope.dart';
import 'traffic/traffic.dart';
import 'trams/trams.dart';
import 'zones.dart';

/// Tracks which road edge the car is on, and with it the layer (−1 tunnel, 0, +1 bridge).
///
/// The car only changes to an edge that shares a node with its current edge, so driving
/// under a bridge never lifts it onto the deck. On layers ≠ 0 the edge corridor acts as
/// rails (there are no buildings up there to stop the car).
class LayerTracker {
  LayerTracker(this.graph, this.t);
  final RoadGraph graph;
  final TuningLayers t;
  RoadEdge? edge;
  EdgeHit? hit;

  /// The current edge was reached along the graph (a neighbour of the previous one, a spawn, a
  /// deck rewind or a carriageway at the car's height), not re-acquired from off the road. A flat
  /// pack has no heights, so only such an edge puts the car on a bridge: never a road above it.
  bool linked = true;

  int get layer => hit == null ? 0 : hit!.edge.layerAt(hit!.t);

  /// Spawn: the nearest ground edge. With [onIt] (a rewind on a bridge deck) an edge under (x, y)
  /// that passes it wins first, so the car stays on the deck instead of dropping to the road below.
  void reset(double x, double y, {bool Function(EdgeHit h)? onIt}) {
    EdgeHit? best;
    if (onIt != null) {
      for (final h in graph.near(x, y, t.searchM)) {
        if (h.dist > h.edge.width / 2 + t.switchMarginM || !onIt(h)) continue;
        if (best == null || h.dist < best.dist) best = h;
      }
    }
    hit = best ?? graph.nearest(x, y, maxDist: t.spawnSearchM, where: (e) => e.isGround);
    edge = hit?.edge;
    linked = true;
  }

  /// [reach] (optional, terrain packs) is a height test: an edge counts first (a neighbour) or
  /// only (any other edge) at the car's height, so a car on a deck never switches to a road under
  /// it (specs/terrain.md v3 "Sledování hrany s výškou").
  void update(double x, double y, [bool Function(EdgeHit h)? reach]) {
    final cur = edge;
    final cands = graph.near(x, y, t.searchM);
    bool onIt(EdgeHit h) => h.dist <= h.edge.width / 2 + t.switchMarginM;
    // A car on a fast road takes a ramp only when it is clearly nearer (specs/artery.md v3).
    final keep = (cur?.artery ?? false) ? t.arteryKeepM : 0.0;
    double far(EdgeHit h) => h.dist + (h.edge.artery ? 0.0 : keep);
    EdgeHit? best;
    var isLinked = true;
    if (cur != null) {
      final adj = graph.neighbours(cur.index).toSet();
      // A neighbour at the car's height first; else any neighbour: the graph links them, so a
      // step in the data at the end of a deck is a small drop, never a wall.
      for (final strict in reach != null ? const [true, false] : const [false]) {
        for (final h in cands) {
          if (!adj.contains(h.edge.index) || !onIt(h) || (strict && !reach!(h))) continue;
          if (best == null || far(h) < far(best)) best = h;
        }
        if (best != null) break;
      }
    }
    if (reach != null && best != null && best.dist > best.edge.width / 2 - t.switchMarginM) {
      for (final h in cands) {
        if (h.dist < best!.dist && h.dist <= h.edge.width / 2 && reach(h)) best = h;
      }
    }
    if (best == null) {
      // Off our edge's neighbourhood: re-acquire, staying on the current layer.
      isLinked = reach != null;
      final l = layer;
      for (final h in cands) {
        if (h.edge.layerAt(h.t) != l || !onIt(h) || (reach != null && !reach(h))) continue;
        if (best == null || h.dist < best.dist) best = h;
      }
    }
    if (best != null) {
      if (!identical(best.edge, cur)) linked = isLinked;
      edge = best.edge;
      hit = best;
    } else if (cur != null) {
      // Off-road (plaza, sidewalk): keep the edge, refresh the projection.
      EdgeHit? h;
      for (var s = 0; s + 1 < cur.pointCount; s++) {
        final p = graph.project(cur, s, x, y);
        if (h == null || p.dist < h.dist) h = p;
      }
      hit = h;
    }
  }
}

/// Physics for M0: one car, building colliders, layers, knockable street furniture.
/// Pure logic (no UI); the app draws from the public state.
class DriveWorld {
  DriveWorld({required this.city, required this.spec, required this.tuning}) : flow = FlowState(tuning.flow.rescue) {
    world = World(gravity: Vector2.zero());
    // Static contacts of the player's car (buildings, bollards) with their normal, every step
    // (specs/flow.md "Náraz do pevné překážky"); only the car shape has pre-solve events on.
    world.preSolveCallback = _preSolve;
    zones = Zones(world, tuning);
    ram = Ram(tuning)
      ..inBuilding = _inBuilding
      ..inWater = (x, y) {
        final w = city.nature.isEmpty ? null : city.nature.waterAt(x, y);
        return w != null && w.cls != WaterClass.WATER_SMALL;
      };
    layers = LayerTracker(city.graph, tuning.layers);
    terrain = city.terrain;
    spawn(city.startX, city.startY, city.startHeading);
    hop.fill(spec);
    traffic = tuning.traffic.enabled ? Traffic(world, city, tuning) : null;
    trams = tuning.trams.enabled && !city.trams.isEmpty ? Trams(world, city.trams, tuning) : null;
    final tr = traffic, tm = trams;
    if (tr != null && tm != null) {
      tr.tramCars = tm.items;
      tm.traffic = tr.cars;
    }
    // A tram hit sounds like a launch (specs/ram.md 6, specs/audio.md "Rána").
    tm?.onHit((_, impact) => ram.tramHit(impact));
  }

  final City city;

  /// The car being driven; [replaceCar] switches it (specs/cars.md).
  CarSpec spec;
  final Tuning tuning;
  late final World world;
  late Car car;
  late final LayerTracker layers;

  /// Pedestrian zones and their bollards (specs/zones.md).
  late final Zones zones;

  /// AI traffic and lights (specs/traffic.md); null when `traffic.enabled` is off.
  late final Traffic? traffic;

  /// Trams on the track graph (specs/trams.md); null when `trams.enabled` is off or the city has
  /// no tracks.
  late final Trams? trams;

  /// Tank (specs/ram.md): the player's car plows on, struck cars fly.
  late final Ram ram;
  final input = ControlInput();
  final Map<int, ChunkData> _chunks = {};

  /// Tram contact normals (tram → car) of this step, filled by [_preSolve] (specs/ram.md 6).
  final List<double> _tramN = [];

  /// Air-tank hop of the driven car (specs/hop.md); full on load and after switching cars.
  final hop = HopState();
  final Map<int, Body> _colliders = {};
  final Map<int, PropSet> props = {};
  double time = 0;
  double _acc = 0;
  int knockedCount = 0;
  bool _spawned = false;

  /// Skid marks: x0, y0, x1, y1 per segment, newest last.
  final List<double> skids = [];

  /// Ground height of every skid segment (specs/terrain.md: marks lie on the surface).
  final List<double> skidZ = [];

  /// Heights of the city (specs/terrain.md); flat without terrain_version.
  late final Terrain terrain;

  /// Vertical state of the player's car: z, vz, airborne (specs/terrain.md "Skok").
  final jump = JumpState();

  /// The edge whose own surface the car rides (ramp, bridge, tunnel), null = terrain.
  RoadEdge? rideEdge;

  /// Gradient of the ground under the car in the last step (m/m, world x/y).
  double gradX = 0, gradY = 0;

  /// Game time of the last take-off and hard landing (camera hints), −∞ before any.
  double takeoffAt = double.negativeInfinity;
  double hardLandingAt = double.negativeInfinity;

  /// Landing speed of the last touchdown after a jump (m/s), 0 before any.
  double lastLanding = 0;
  double _slopeAx = 0, _slopeAy = 0;
  int _terrainVersion = -1;
  (double, double, double, double)? _lastSkid;

  /// Grip multiplier of the player's car set by the client (rain, specs/weather.md); kept across
  /// respawns and car switches. The drive rules themselves stay those of specs/drive.md.
  double get gripScale => _gripScale;
  set gripScale(double v) {
    _gripScale = v;
    if (_spawned) car.gripScale = v;
  }

  double _gripScale = 1;

  /// The parameters the body of the player's car is built from (specs/garage.md "Účinek na jízdu"):
  /// the client maps the catalog [spec] to the tuned one of an owned car; null or the same spec =
  /// the catalog. Applied at every spawn, car switch and rebuild; [spec] stays the catalog car.
  CarSpec Function(CarSpec spec)? bodySpec;

  CarSpec get _bodySpec => bodySpec?.call(spec) ?? spec;

  /// Wall response, trail and rescue (specs/flow.md, F-069).
  final FlowState flow;

  /// An open context menu that does not pause (specs/flow.md: no automatic rescue then); none in F:
  /// every menu over the world pauses it, and a shown context button does not block.
  bool Function() flowBlocked = () => false;

  /// The GPS route still ahead (interleaved metres) or null; the road move faces along it.
  List<double>? Function() routeAhead = () => null;

  /// Called after every rescue move (automatic or manual) with its kind.
  void Function(StuckKind kind)? onRescue;

  /// Water, green and trees of the loaded chunks (specs/nature.md): the city's shared map, which
  /// the renderer draws from; empty (and off) for a pack without nature_version.
  NatureMap get nature => city.nature;

  /// Soft trees (specs/flow.md "Strom jako měkká překážka"): cooldowns, overlaps, fallen saplings
  /// ([TreeContacts.fallen], [TreeContacts.fallenVersion]) and hit events for drawing.
  final trees = TreeContacts();

  /// Water fall and tow (specs/nature.md "Voda").
  final water = WaterFall();

  /// Surface under the car in the last driven step (specs/nature.md "Jízda").
  SurfaceName surface = SurfaceName.asphalt;

  /// Called when the car drives into water (it sinks over nature.water_fall.sink_s).
  void Function()? onWater;

  /// Called after the sunk car was put on the nearest kept ground node (graph node index, −1 when
  /// the city has none): the client charges the tow (economy `{op: "tow"}`).
  void Function(int node)? onSunk;

  /// A fallen sapling: drawing hides it until it comes back (specs/flow.md, 60 s and out of view).
  bool treeFallen(Tree t) => trees.fallen.containsKey(t.key);

  /// 0 → 1 over the sink, 0 when not sinking (drawing: scale 1 → 0.6, alpha → 0).
  double get sinkProgress => water.progress(tuning.nature.waterFall.sinkS);

  /// Static contact in the previous step; a head-on bounce needs a new contact.
  bool wallContact = false;

  /// The head-on bounce (with the 1 m unstick) is armed; see [_wallStep].
  bool _bounceArmed = true;
  double _freeT = 0;

  // Velocity before the step (the "v before contact" of specs/flow.md).
  double _preVx = 0, _preVy = 0;

  /// Normals (from the wall to the car) of this step's static contacts, filled by [_preSolve].
  final List<double> _contactN = [];

  bool _preSolve(Shape a, Shape b, Vector2 normal) {
    final s = car.shape;
    final mine = a == s;
    if (!mine && b != s) return true;
    final other = mine ? b : a;
    if (other.filter.categoryBits == catTram) {
      _tramN.addAll(mine ? [-normal.x, -normal.y] : [normal.x, normal.y]);
      onTramTouch?.call(other, mine ? -normal.x : normal.x, mine ? -normal.y : normal.y);
      return true;
    }
    if (other.filter.categoryBits & (catBuildings | catZone) == 0) return true;
    // Box2D's normal points from A to B; n must point from the wall to the car.
    _contactN.addAll(mine ? [-normal.x, -normal.y] : [normal.x, normal.y]);
    return true;
  }

  /// Called before every fixed step (the benchmark autopilot sets the input here).
  void Function(double step)? beforeStep;

  /// A contact of the player's car with a body in the tram category (race drivers of
  /// specs/raceworld.md "Derby sám" use it too), from the pre-solve: the other shape and the normal
  /// from it to the car. Record only; bodies must not change inside the physics step.
  void Function(Shape other, double nx, double ny)? onTramTouch;

  /// The car's velocity before the current fixed step (the "v before contact" of specs/flow.md).
  (double, double) get preVelocity => (_preVx, _preVy);

  /// Called when the car starts touching a building wall, with its speed along the contact normal
  /// before the step (m/s); world minigames count crashes from it (specs/minigames/drift.md).
  void Function(double intoMps)? onWall;

  /// Called when a bridge or tunnel rail stops the car, with the speed into the rail (m/s).
  void Function(double outMps)? onRail;

  TuningDrive get _d => tuning.drive;

  /// New car at (x, y) on the nearest ground road, or with [edge] on that edge (a deck, a tunnel).
  void spawn(double x, double y, double heading, {int? edge}) {
    if (_spawned) car.destroy();
    hop
      ..air = 0
      ..t = 0;
    car = Car(world, _bodySpec, _d, x: x, y: y, heading: heading, scale: tuning.carScale)..gripScale = _gripScale;
    _spawned = true;
    layers.reset(x, y, onIt: edge == null ? null : (h) => h.edge.index == edge);
    car.setLayer(_structureLayer(free: true));
    _zoneMask();
    flow.reset();
    if (_spawned) ram.cancelKeep();
    wallContact = false;
    _bounceArmed = true;
    _freeT = 0;
    trees.reset();
    water.reset();
    _groundReset();
  }

  /// A deck stands at least this above what it crosses (terrain.pipeline.bridge_min_clear_m).
  double get _clearM => tuning.terrain.pipeline.bridgeMinClearM;

  /// Picks the surface under the car (specs/terrain.md: an edge on ramps, bridges and in tunnels).
  /// Onto an edge from another surface only at the car's height ([free]: a teleport puts it there),
  /// so a car under a deck or beside a ramp never pops up onto it.
  /// No terrain under the car in the last step.
  bool _bare = false;

  RoadEdge? _pickSurface({bool free = false}) {
    final h = layers.hit, e = layers.edge, t = terrain;
    final margin = tuning.layers.switchMarginM;
    if (e == null || h == null) return null;
    var rides = ridesEdge(e, car.layer, h.dist, margin);
    var ez = 0.0;
    double? tz;
    var got = false;
    if (!rides && t.enabled && e.z != null && h.dist <= e.width / 2 + margin) {
      // A ground road whose profile leaves the terrain (an elevated street without the bridge
      // flag, a step in the data): the car keeps to the road where the graph puts it.
      ez = t.edgeZ(e, car.x, car.y);
      tz = t.terrainAt(car.x, car.y);
      got = true;
      // Without the terrain under it (a chunk not loaded yet at speed) the road is all there is.
      rides = tz == null || leavesTerrain(ez - tz, identical(e, rideEdge), tuning.slopePhysics.roadFollowM, _clearM);
    }
    if (!rides) return null;
    if (free || identical(e, rideEdge) || car.layer != 0) return e;
    if (!got) {
      ez = t.edgeZ(e, car.x, car.y);
      tz = t.terrainAt(car.x, car.y);
    }
    return onSurface(ez, tz, jump.z, _clearM) ? e : null;
  }

  /// The car's collision layer: the tracker's, or ±1 on the layer-0 part of a bridge or ramp the
  /// car is on (specs/terrain.md v3), −1 between the walls of a tunnel (v8). [free] = a teleport: the car is on its edge.
  int _structureLayer({bool free = false}) {
    final h = layers.hit, l = layers.layer;
    if (h == null) return l;
    final e = h.edge, margin = tuning.layers.switchMarginM;
    final high = terrain.enabled && e.z != null;
    final ez = high ? terrain.edgeZ(e, car.x, car.y) : 0.0;
    final tz = high ? terrain.terrainAt(car.x, car.y) : 0.0;
    final z = free || !high ? ez : jump.z;
    if (l == 0 && (free || layers.linked)) {
      final was = !free && car.layer < 0, mouth = tuning.layers.tunnelMouthM;
      if (tunnelHolds(e, h.t * e.length, h.dist, margin, mouth, was, ez, tz, z, _clearM)) return -1;
    }
    if (!high) return flatStructureLayer(e, l, h.dist, margin, free || layers.linked);
    return structureLayer(e, l, h.dist, margin, ez, tz, z, _clearM);
  }

  /// Height test of the layer tracker (terrain packs): an edge at the car's height, so a car on a
  /// deck does not drop to the road below or the reverse.
  bool _reachZ(EdgeHit h) {
    final e = h.edge;
    if (e.z == null) return true;
    return (terrain.edgeZ(e, car.x, car.y) - (jump.z - jump.gap)).abs() <= _clearM;
  }

  bool Function(EdgeHit)? get _reach => terrain.enabled ? _reachZ : null;

  /// Ground height under the car on its surface (0 in a flat pack).
  double groundZ() => terrain.groundZ(car.x, car.y, rideEdge);

  /// Teleport, rescue or a new body: z = g, vz = 0, on the ground (specs/terrain.md).
  void _groundReset() {
    rideEdge = _pickSurface(free: true);
    jump.reset(groundZ());
    _terrainVersion = terrain.version;
  }

  /// Vertical step after the horizontal move (specs/terrain.md "Skok"): a surface change or newly
  /// loaded terrain re-bases g_prev; a hard landing costs speed and shakes the camera.
  void _jumpStep(double step) {
    final sp = tuning.slopePhysics, j = jump;
    final surf = _pickSurface();
    // Off the road over a missing chunk the height comes from the nearest node and may step: never a jump.
    final bare = surf == null && terrain.terrainAt(car.x, car.y) == null;
    final changed = !identical(surf, rideEdge) || terrain.version != _terrainVersion || bare || _bare;
    _bare = bare;
    rideEdge = surf;
    _terrainVersion = terrain.version;
    // On the inside of a bend the nearest point of the axis jumps ahead, in a hairpin to the other arm: no ground speed from that.
    if (changed || (surf != null && axisJumps(groundZ() - j.gPrev, car.speed * step, sp.edgeMaxGrade))) j.rebase(groundZ(), sp.stepBlendMaxM);
    j.ease(step, sp.stepBlendS);
    final was = j.airborne;
    final landing = j.step(groundZ(), step, sp.gravity, sp.suspensionTravel, hold: surf?.artery ?? false);
    if (!was && j.airborne) takeoffAt = time;
    if (landing != null) {
      lastLanding = landing;
      if (landing > sp.hardLanding) {
        car.body.linearVelocity = car.velocity * TerrainSpec.hardLandingKeep;
        hardLandingAt = time;
      }
    }
  }

  /// The car flies after a terrain edge (not the hop).
  bool get jumping => jump.airborne;

  /// Tyres with the slope (specs/terrain.md "Svah", after drive step 5): grip × k and the force
  /// m · a_svah at the centre of mass; below stop_speed without engine force the car holds. The
  /// surface under the car (specs/nature.md "Jízda", specs/flow.md "Les") scales the lateral grip
  /// and the brake, the forest also the cruise and top speed and the engine force.
  void _slopeDrive(double step) {
    surface = car.layer == 0 && !nature.isEmpty ? nature.surfaceAt(car.x, car.y) : SurfaceName.asphalt;
    final eff = surfaceEffect(surface, tuning);
    final sp = tuning.slopePhysics;
    var k = 1.0;
    if (terrain.enabled) {
      final (gx, gy) = terrain.grad(car.x, car.y, rideEdge);
      gradX = gx;
      gradY = gy;
      final a = slopeAccel(gradX, gradY, sp);
      _slopeAx = a.ax;
      _slopeAy = a.ay;
      k = a.k;
    } else {
      gradX = gradY = _slopeAx = _slopeAy = 0;
    }
    car
      ..gripScale = _gripScale * eff.grip * k
      ..brakeScale = eff.grip
      ..powerScale = eff.speed;
    // Slope pull along the heading for the cruise hold (specs/drive.md v2 step 2), same a_svah.
    final h = car.heading;
    final slopeF = _slopeAx * math.cos(h) + _slopeAy * math.sin(h);
    final art = _d.artery, city = tuning.speedMps.cruise;
    final dMix = step / art.blendS;
    car.arteryMix = (car.arteryMix + ((layers.edge?.artery ?? false) ? dMix : -dMix)).clamp(0.0, 1.0);
    car.drive(
      input,
      step,
      cruise: (city + (math.max(city, art.cruiseMps) - city) * car.arteryMix) * eff.speed,
      top: tuning.speedMps.topDefault * eff.speed,
      slopeF: slopeF,
    );
    if (!terrain.enabled) return;
    if (car.speed < _d.stopSpeedMps && car.accel == 0) return;
    final m = car.body.mass;
    car.body.applyForce(Vector2(_slopeAx * m, _slopeAy * m));
  }

  /// Switches to another car: a new body with that car's parameters, at rest (specs/cars.md).
  void replaceCar(CarSpec next, double x, double y, double heading) {
    spec = next;
    _lastSkid = null;
    spawn(x, y, heading);
    hop.fill(next);
  }

  /// The HUD "Hop" button (specs/hop.md): takes off when [canHop] allows; true when it did.
  bool startHop() {
    if (water.sinking || !hop.start(spec, car.layer, car.speed, tuning.hop)) return false;
    car.setAirborne(true);
    _lastSkid = null;
    return true;
  }

  /// Whether the hop button is live now.
  bool get hopReady => !water.sinking && canHop(spec, hop.charges, hop.air, car.layer, car.speed, tuning.hop);

  /// Free garage refill (specs/hop.md "Doplnění"); false when there is nothing to refill.
  bool refillHop() {
    if (!hop.canRefill(spec)) return false;
    hop.charges = hopCharges(spec)!;
    return true;
  }

  /// Rebuilds the car after `car_scale` changed in the debug panel.
  void rescaleCar() => _rebuild(keepVelocity: true);

  /// Builds the body again from [bodySpec] in the same place at speed 0 (leaving the garage with
  /// new upgrades, specs/garage.md).
  void rebuildCar() => _rebuild(keepVelocity: false);

  void _rebuild({required bool keepVelocity}) {
    final x = car.x, y = car.y, h = car.heading, v = car.velocity.clone();
    final l = car.layer;
    car.destroy();
    car = Car(world, _bodySpec, _d, x: x, y: y, heading: h, scale: tuning.carScale)..gripScale = _gripScale;
    if (keepVelocity) car.body.linearVelocity = v;
    car.setLayer(l);
    car.setAirborne(hop.airborne);
    _zoneMask();
  }

  void addChunk(ChunkData c) {
    final key = City.chunkKey(c.x, c.y);
    if (_colliders.containsKey(key)) return;
    terrain.addChunk(c);
    final body = world.createBody(BodyDef(type: BodyType.static));
    // Pushed parked cars and loose traffic cars stop at walls.
    final filter = Filter(categoryBits: catBuildings, maskBits: catCar | catParked | catTraffic | catFlying);
    // Static contacts use flow.wall friction and restitution (specs/flow.md), not drive.building_*.
    final w = tuning.flow.wall;
    final material = SurfaceMaterial(friction: w.friction, restitution: w.restitution);
    for (final b in c.buildings) {
      if (!b.collide) continue;
      var start = 0;
      for (final end in b.ringEnds) {
        final n = end - start;
        final pts = <Vector2>[for (var i = start; i < end; i++) Vector2(b.xy[2 * i], b.xy[2 * i + 1])];
        start = end;
        try {
          if (n >= 4) {
            body.createChain(ChainDef(points: pts, isLoop: true, filter: filter, materials: [material]));
          } else if (n == 3) {
            body.createShape(Polygon(pts), ShapeDef(filter: filter, material: material));
          }
        } on ArgumentError {
          // Degenerate ring (collinear points); skip it.
        }
      }
    }
    _colliders[key] = body;
    _chunks[key] = c;
    props[key] = generateProps(city.graph, c.x, c.y, tuning);
    zones.add(c);
    // Off without nature_version: NatureMap.add ignores it.
    if (c.nature case final n?) city.nature.add(n);
  }

  void removeChunk(ChunkData c) {
    final key = City.chunkKey(c.x, c.y);
    _colliders.remove(key)?.destroy();
    _chunks.remove(key);
    props.remove(key);
    zones.remove(c);
    terrain.removeChunk(c);
    city.nature.remove(c.x, c.y);
  }

  /// Fixed steps one frame may run at most (specs/drive.md v7: 6; specs/quality.md v2 lowers it on
  /// a weak device, so a slow frame cannot ask for ever more physics). The rest of the frame's dt
  /// is dropped: the world slows down instead.
  int maxSteps = 6;

  /// Box2D sub-steps per step; null = `drive.substeps` (specs/quality.md v2 lowers it).
  int? substeps;

  /// Runtime switches of specs/diag.md v2 "Přepínače výkonu": off = no cars (trams), none spawn.
  bool get trafficOn => _trafficOn;
  set trafficOn(bool v) {
    if (v == _trafficOn) return;
    _trafficOn = v;
    if (!v) traffic?.reset();
  }

  bool _trafficOn = true;

  bool get tramsOn => _tramsOn;
  set tramsOn(bool v) {
    if (v == _tramsOn) return;
    _tramsOn = v;
    if (!v) trams?.reset();
  }

  bool _tramsOn = true;

  /// CPU time of the last [update] by part (specs/diag.md v2 "Rozpis snímku").
  final stats = DriveStats();
  final _sw = Stopwatch()..start();

  /// Advances with a fixed step (`drive.step_hz`).
  void update(double dt) {
    final st = stats..reset();
    final t0 = _sw.elapsedMicroseconds;
    final step = 1 / _d.stepHz;
    _acc = math.min(_acc + dt, step * maxSteps);
    while (_acc >= step) {
      _acc -= step;
      _fixedStep(step);
      st.steps++;
    }
    st.totalUs = _sw.elapsedMicroseconds - t0;
  }

  void _fixedStep(double step) {
    time += step;
    beforeStep?.call(step);
    final flying = hop.airborne;
    final frozen = flow.animT > 0;
    final sinking = water.sinking;
    final sinkS = tuning.nature.waterFall.sinkS;
    if (sinking) {
      // Sinking (specs/nature.md "Voda"): no control, the entry velocity runs out over sink_s.
      final (vx, vy) = water.velocity(sinkS);
      car.body
        ..linearVelocity = Vector2(vx, vy)
        ..angularVelocity = 0;
    } else if (frozen) {
      // Rescue animation (specs/flow.md): the car stands where it was put.
      _hold();
    } else if (flying) {
      car.fly();
    } else if (jump.airborne) {
      // Over a terrain edge (specs/terrain.md "Skok"): only drag.
      car.coast();
    } else {
      _slopeDrive(step);
    }
    final st = stats;
    var t = _sw.elapsedMicroseconds;
    if (_trafficOn) traffic?.preStep(step, car);
    var t2 = _sw.elapsedMicroseconds;
    st.trafficUs += t2 - t;
    if (_tramsOn) trams?.preStep(step, car);
    t = _sw.elapsedMicroseconds;
    st.tramsUs += t - t2;
    ram.pre(step, _trafficOn ? traffic : null, car, solid: traffic?.solid ?? true, airborne: flying);
    _tramN.clear();
    final pv = car.velocity;
    _preVx = pv.x;
    _preVy = pv.y;
    _contactN.clear();
    final sub = substeps ?? _d.substeps;
    st.substeps = sub;
    world.step(step, subStepCount: sub);
    t2 = _sw.elapsedMicroseconds;
    st.box2dUs += t2 - t;
    if (onWall != null) _walls(Vector2(_preVx, _preVy));
    (double, double)? rail;
    if (flying) {
      // In the air the layer, the zone bit and the hit events stay out (specs/hop.md); the edge is
      // still tracked so the rails hold the car on a bridge deck or in a tunnel (v2).
      car.body.angularVelocity = 0;
      layers.update(car.x, car.y, _reach);
      if (terrain.enabled) _groundReset();
      _post(airborne: true);
      if (car.layer != 0) rail = _rails();
      _props(step);
      if (hop.step(step)) _land();
    } else {
      layers.update(car.x, car.y, _reach);
      car.setLayer(_structureLayer());
      if (!terrain.enabled) {
        // Flat pack: z = 0, never airborne (specs/terrain.md "Hraniční případy").
      } else if (frozen) {
        _groundReset();
      } else {
        _jumpStep(step);
      }
      _zoneMask();
      _post();
      if (car.layer != 0) rail = _rails();
      _props(step);
      _skidMarks();
    }
    if (sinking) {
      car.body.angularVelocity = 0;
      if (water.step(step, sinkS)) _sunk();
    } else if (frozen) {
      _hold();
    } else {
      // Order of specs/flow.md FL2 and specs/nature.md N1: walls, then trees, then water.
      _wallStep(step, rail);
      _tramStep(step, flying);
      _treeStep(step);
      _waterStep();
    }
    ram.keep(step, car, active: !flying && !sinking && !frozen && !water.sinking);
    _speedGuard();
    _rescueStep(step);
  }

  void _post({bool airborne = false}) {
    final st = stats;
    final t = _sw.elapsedMicroseconds;
    if (_trafficOn) traffic?.postStep(car, airborne: airborne);
    final t2 = _sw.elapsedMicroseconds;
    st.trafficUs += t2 - t;
    if (_tramsOn) trams?.postStep(car, airborne: airborne);
    final t3 = _sw.elapsedMicroseconds;
    st.tramsUs += t3 - t2;
    ram.post(1 / _d.stepHz, _trafficOn ? traffic : null, car, solid: traffic?.solid ?? true, airborne: airborne);
    st.trafficUs += _sw.elapsedMicroseconds - t3;
  }

  /// Slide along a tram (specs/ram.md 6): at any angle, keeping `ram.keep.heavy` of the speed.
  void _tramStep(double step, bool flying) {
    final tm = trams;
    if (flying || tm == null || _tramN.isEmpty || !(traffic?.solid ?? true)) return;
    if (!ram.tramSlide(step, car, _tramN, tm.items, _preVx, _preVy)) return;
    final body = car.body, v = body.linearVelocity, s = v.length;
    if (s > 1e-6) {
      body.setTransform(body.position.clone(), Rot.fromAngle(easeHeading(body.angle, v.x / s, v.y / s, step)));
    }
    body.angularVelocity = body.angularVelocity * slideSpinKeep;
  }

  /// Is (x, y) inside the outline of a colliding building of a loaded chunk (specs/ram.md "Mizení").
  bool _inBuilding(double x, double y) {
    for (final c in _chunks.values) {
      for (final b in c.buildings) {
        if (!b.collide) continue;
        final dx = x - b.cx, dy = y - b.cy;
        if (dx * dx + dy * dy > b.radius * b.radius) continue;
        var start = 0, inside = false;
        for (final end in b.ringEnds) {
          for (var i = start, j = end - 1; i < end; j = i++) {
            final xi = b.xy[2 * i], yi = b.xy[2 * i + 1], xj = b.xy[2 * j], yj = b.xy[2 * j + 1];
            if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) inside = !inside;
          }
          start = end;
        }
        if (inside) return true;
      }
    }
    return false;
  }

  /// Bodies this world keeps (specs/diag.md v2): the car, a static body per loaded chunk, zone
  /// bodies, traffic and tram cars; the client adds its parked cars.
  int get bodyCount =>
      1 + _colliders.length + zones.bodyCount + (traffic?.cars.length ?? 0) + (trams?.items.length ?? 0);

  /// Speed guard (specs/drive.md v7 step 7): a body faster than `drive.max_body_mps` is cut to it,
  /// direction kept. Normal driving never gets there; it catches solver nonsense.
  void _speedGuard() {
    final v = car.body.linearVelocity;
    final max = _d.maxBodyMps, l2 = v.length2;
    if (l2 <= max * max) return;
    final k = max / math.sqrt(l2);
    car.body.linearVelocity = Vector2(v.x * k, v.y * k);
  }

  /// Soft trees (specs/flow.md "Strom jako měkká překážka"): trunks are sensors on the ground
  /// layer; the start of an overlap slows the car (and fells a sapling), the overlap pushes it aside.
  void _treeStep(double step) {
    // Only a car on the terrain itself meets trees: not on a deck, ramp or tunnel surface.
    if (car.layer != 0 || car.airborne || rideEdge != null || jump.airborne || nature.isEmpty) {
      trees.clear(step);
      return;
    }
    final v = car.velocity;
    // A trunk counts only at the car's height (a tree under a deck or down a bank does not).
    final g = jump.z - jump.gap, clear = _clearM, t = terrain;
    final r = trees.step(
      step,
      time,
      nature,
      car.x,
      car.y,
      v.x,
      v.y,
      car.halfWidth,
      tuning,
      atCar: t.enabled ? (tr) => ((t.terrainAt(tr.x, tr.y) ?? g) - g).abs() <= clear : null,
    );
    if (r == null) return;
    car.body.linearVelocity = Vector2(r.vx, r.vy);
    if (r.yaw != 0) car.body.setTransform(car.body.position.clone(), Rot.fromAngle(car.body.angle + r.yaw));
  }

  /// Water (specs/nature.md "Voda", N1): the car's centre on the ground layer in water (not
  /// `small`) and off the carriageway of its edge starts the sink. No wall at the bank: quays and
  /// piers can be left.
  void _waterStep() {
    // Never from a deck, ramp or tunnel surface (the car rides it), nor in the air.
    if (car.layer != 0 || car.airborne || jump.airborne || rideEdge != null || nature.isEmpty) return;
    final w = nature.waterAt(car.x, car.y);
    if (w == null || w.cls == WaterClass.WATER_SMALL) return;
    final h = layers.hit;
    if (h != null && h.edge.isGround && h.dist <= h.edge.width / 2) return;
    final v = car.velocity;
    water.start(v.x, v.y);
    trees.clear(0);
    _lastSkid = null;
    onWater?.call();
  }

  /// The car has sunk: on the nearest kept ground node, facing along its first edge, at rest
  /// (the road move of specs/flow.md without the GPS route); then the tow ([onSunk]).
  void _sunk() {
    water.reset();
    final s = roadSpot(city.graph, car.x, car.y, null, tuning.layers.searchM);
    if (s != null) _place(s.x, s.y, s.heading);
    flow.reset();
    onSunk?.call(s?.node ?? -1);
  }

  void _hold() {
    car.body
      ..linearVelocity = Vector2.zero()
      ..angularVelocity = 0;
  }

  /// Static contact response (specs/flow.md "Náraz do pevné překážky") after the physics step. The
  /// contact normal is the one the pre-step velocity drives into most (smallest v·n). A slide
  /// applies in every step of contact; the head-on bounce only on a new contact while armed: it
  /// disarms itself until the car has been free of static contact for flow.rescue.stuck_time_s or
  /// was rescued, so a car pushing into a wall comes to rest there (and is rescued) instead of
  /// bouncing forever.
  void _wallStep(double step, (double, double)? rail) {
    final body = car.body;
    final vx = _preVx, vy = _preVy;
    var nx = 0.0, ny = 0.0, best = double.infinity;
    for (var i = 0; i + 1 < _contactN.length; i += 2) {
      final sx = _contactN[i], sy = _contactN[i + 1];
      final vn = vx * sx + vy * sy;
      if (vn < best) {
        best = vn;
        nx = sx;
        ny = sy;
      }
    }
    if (rail != null) {
      final vn = vx * rail.$1 + vy * rail.$2;
      if (vn < best) {
        best = vn;
        nx = rail.$1;
        ny = rail.$2;
      }
    }
    final contact = best != double.infinity;
    final isNew = contact && !wallContact;
    wallContact = contact;
    if (!contact) {
      _freeT += step;
      if (_freeT >= tuning.flow.rescue.stuckTimeS) _bounceArmed = true;
      return;
    }
    _freeT = 0;
    final r = wallResponse(vx, vy, nx, ny, tuning.flow.wall);
    if (r == null) return;
    if (r.slide) {
      body.linearVelocity = Vector2(r.vx, r.vy);
      body.setTransform(body.position.clone(), Rot.fromAngle(easeHeading(body.angle, r.tx, r.ty, step)));
      body.angularVelocity = body.angularVelocity * slideSpinKeep;
    } else if (isNew && _bounceArmed) {
      _bounceArmed = false;
      final p = body.position;
      body.setTransform(Vector2(p.x + nx * unstickM, p.y + ny * unstickM), body.rotation);
      body
        ..linearVelocity = Vector2(r.vx, r.vy)
        ..angularVelocity = 0;
    }
  }

  /// Trail and automatic rescue (specs/flow.md "Vyproštění"); the move itself is [_place].
  void _rescueStep(double step) {
    final plan = flow.step(
      step,
      time,
      FlowCar(
        x: car.x,
        y: car.y,
        heading: car.heading,
        speed: car.speed,
        braking: input.brake > 0 || input.handbrake,
        airborne: car.airborne || jump.airborne,
      ),
      flowBlocked() || water.sinking,
    );
    if (plan == null) return;
    final p = plan.point;
    if (p == null) {
      _toRoadSpot();
    } else {
      _place(p.x, p.y, p.heading, onDeck: true);
    }
    onRescue?.call(plan.kind);
  }

  /// "Na silnici" (button or pause menu, specs/flow.md): the road move, free, counted as stuck.
  /// Returns false when the city has no kept ground road.
  bool toRoad() {
    flow.manual(time, car.x, car.y);
    final ok = _toRoadSpot();
    onRescue?.call(StuckKind.button);
    return ok;
  }

  bool _toRoadSpot() {
    final s = roadSpot(city.graph, car.x, car.y, routeAhead(), tuning.layers.searchM);
    if (s == null) return false;
    _place(s.x, s.y, s.heading);
    return true;
  }

  /// The rescue move: the same body, at rest, on the ground at (x, y). A rewind along the trail
  /// ([onDeck]) keeps a car that was on a bridge deck on that deck (an edge at its height).
  void _place(double x, double y, double heading, {bool onDeck = false}) {
    final z = jump.z;
    car.body.setTransform(Vector2(x, y), Rot.fromAngle(heading));
    _hold();
    ram.cancelKeep();
    car.wheelAngle = 0;
    layers.reset(
      x,
      y,
      onIt: onDeck && terrain.enabled
          ? (h) => !h.edge.isGround && h.edge.z != null && (terrain.edgeZ(h.edge, x, y) - z).abs() <= _clearM
          : null,
    );
    car.setLayer(_structureLayer(free: true));
    _zoneMask();
    _lastSkid = null;
    wallContact = false;
    _bounceArmed = true;
    _freeT = 0;
    _groundReset();
  }

  /// Landing: the mask goes back by the layer of the tracked edge (deck rails and deck traffic on a
  /// bridge, specs/hop.md v2) and zones; a car that lands inside a zone or right on its
  /// bollards keeps the zone bit off until it is clear (the same hold-off as driving out).
  void _land() {
    car.setAirborne(false);
    layers.update(car.x, car.y, _reach);
    car.setLayer(_structureLayer());
    car.setInsideZone(
      (car.layer == 0 && zones.insideFor(car.x, car.y, car.boundingRadius, wasInside: true)) || _onRamp(),
    );
  }

  /// On the carriageway of a bridge or ramp edge: bollards never stand there (specs/zones.md, a
  /// road stays passable over its whole width), so a stray barrier line of the pack does not stop
  /// the car at a bridgehead.
  bool _onRamp() {
    final h = layers.hit;
    if (h == null) return false;
    final e = h.edge;
    return (e.bridge || e.layerFrom != 0 || e.layerTo != 0) && !e.tunnel && h.dist <= e.width / 2;
  }

  /// Drops the bollards from the player's mask while its centre is inside a zone (specs/zones.md).
  /// The zone bit only matters on layer 0 (Car.maskBits), so other layers skip the test.
  void _zoneMask() => car.setInsideZone(
    (car.layer == 0 && zones.insideFor(car.x, car.y, car.boundingRadius, wasInside: car.zoneBits == 0)) || _onRamp(),
  );

  /// Begin-contacts of the car with a building: the pre-step velocity along the contact normal.
  void _walls(Vector2 v0) {
    final body = car.body;
    for (final e in world.contactEvents.begin) {
      final a = e.shapeA.body == body, b = e.shapeB.body == body;
      if (a == b) continue;
      final other = a ? e.shapeB : e.shapeA;
      if (other.filter.categoryBits != catBuildings) continue;
      final n = e.normal;
      final into = n.length2 > 0 ? (v0.x * n.x + v0.y * n.y).abs() : v0.length;
      onWall?.call(into);
    }
  }

  /// Keeps the car on bridge decks and in tunnels; returns the rail's normal (towards the road) when
  /// the car moved into it, a static contact for [_wallStep] (specs/flow.md: bridge rails).
  (double, double)? _rails() {
    final h = layers.hit;
    if (h == null || h.dist == 0) return null;
    final limit = math.max(0.0, h.edge.width / 2 - car.halfWidth * tuning.layers.railMargin);
    if (h.dist <= limit) return null;
    final nx = (car.x - h.x) / h.dist, ny = (car.y - h.y) / h.dist;
    final v = car.velocity;
    final out = v.x * nx + v.y * ny;
    car.body.setTransform(Vector2(h.x + nx * limit, h.y + ny * limit), car.body.rotation);
    if (out > 0) {
      onRail?.call(out);
      final k = out * tuning.layers.railBounce;
      car.body.linearVelocity = Vector2(v.x - nx * k, v.y - ny * k);
      return (-nx, -ny);
    }
    return null;
  }

  void _props(double step) {
    final t = tuning.props;
    final rot = car.body.rotation;
    final cx = car.x, cy = car.y;
    final v = car.velocity;
    final speed = v.length;
    final damp = math.pow(t.flyDamping, step).toDouble();
    for (final set in props.values) {
      for (final p in set.props) {
        if (p.knocked) {
          final age = time - p.knockedAt;
          if (age < t.flyS) {
            p
              ..ox += p.vx * step
              ..oy += p.vy * step
              ..rot += p.spin * step
              ..vx *= damp
              ..vy *= damp
              ..spin *= damp;
          } else if (age > t.respawnS) {
            p
              ..knocked = false
              ..ox = 0
              ..oy = 0
              ..rot = 0;
          }
          continue;
        }
        if (car.layer != 0 || car.airborne || jump.airborne || speed < t.knockMinMps) continue;
        final dx = p.x - cx, dy = p.y - cy;
        final reachX = car.halfLength + p.radius, reachY = car.halfWidth + p.radius;
        if (dx.abs() > reachX + reachY || dy.abs() > reachX + reachY) continue;
        final lx = dx * rot.cos + dy * rot.sin, ly = -dx * rot.sin + dy * rot.cos;
        if (lx.abs() > reachX || ly.abs() > reachY) continue;
        final side = ly >= 0 ? 1.0 : -1.0;
        p
          ..knocked = true
          ..knockedAt = time
          ..vx = v.x * t.knockCarry - side * rot.sin * speed * t.knockSide
          ..vy = v.y * t.knockCarry + side * rot.cos * speed * t.knockSide
          ..spin = side * (t.knockSpin + speed * t.knockSpinPerMps);
        knockedCount++;
        car.body.linearVelocity = v * t.knockSlowdown;
      }
    }
  }

  void _skidMarks() {
    final s = tuning.skids;
    if (car.rearSlip < s.minSlipMps && !(car.braking && car.speed > s.brakeMinMps)) {
      _lastSkid = null;
      return;
    }
    final rot = car.body.rotation;
    final off = -car.axleOffset;
    final side = car.halfWidth;
    final rx = car.x + rot.cos * off, ry = car.y + rot.sin * off;
    final l = (rx - rot.sin * side, ry + rot.cos * side), r = (rx + rot.sin * side, ry - rot.cos * side);
    final last = _lastSkid;
    if (last != null) {
      skids.addAll([last.$1, last.$2, l.$1, l.$2, last.$3, last.$4, r.$1, r.$2]);
      final g = jump.z - jump.gap;
      skidZ.addAll([g, g]);
      final max = s.maxSegments * 4;
      if (skids.length > max) skids.removeRange(0, skids.length - max);
      if (skidZ.length > s.maxSegments) skidZ.removeRange(0, skidZ.length - s.maxSegments);
    }
    _lastSkid = (l.$1, l.$2, r.$1, r.$2);
  }

  /// Props within [radius] of (x, y).
  Iterable<Prop> propsNear(double x, double y, double radius) sync* {
    for (final set in props.values) {
      for (final p in set.props) {
        if ((p.x - x).abs() < radius && (p.y - y).abs() < radius) yield p;
      }
    }
  }

  /// Distance from the car to the nearest roadblock on its edge's neighbourhood, or null.
  double? borderDistance() {
    final g = city.graph;
    final e = layers.edge;
    if (e == null) return null;
    double? best;
    for (final ei in g.neighbours(e.index)) {
      final n = g.edges[ei];
      for (final node in [n.from, n.to]) {
        if (!g.border[node]) continue;
        final dx = g.nodeXY[2 * node] - car.x, dy = g.nodeXY[2 * node + 1] - car.y;
        final d = math.sqrt(dx * dx + dy * dy);
        if (best == null || d < best) best = d;
      }
    }
    return best;
  }

  void dispose() {
    traffic?.dispose();
    trams?.dispose();
    world.destroy();
  }
}

/// CPU time of one [DriveWorld.update] by part, in microseconds (specs/diag.md v2).
class DriveStats {
  int steps = 0, substeps = 0;
  int totalUs = 0, box2dUs = 0, trafficUs = 0, tramsUs = 0;

  /// The rest of the drive step: layers, slope, walls, trees, water, rescue, skids.
  int get driveUs => math.max(0, totalUs - box2dUs - trafficUs - tramsUs);

  void reset() {
    steps = 0;
    totalUs = box2dUs = trafficUs = tramsUs = 0;
  }
}

/// Flying cars of the tank as cars pedestrians dodge (specs/pedestrians.md v3, specs/ram.md): traffic
/// and parked cars in `fly`, with the pose and velocity of their bodies.
List<CarPose> ramPedCars(DriveWorld d) {
  final out = <CarPose>[];
  final tr = d.traffic;
  if (tr != null) {
    for (final c in tr.cars) {
      if (!c.ram.flying || c.layer != 0) continue;
      final v = c.body.linearVelocity;
      out.add(
        CarPose(x: c.x, y: c.y, heading: c.heading, halfLength: c.halfLength, halfWidth: c.halfWidth, vx: v.x, vy: v.y),
      );
    }
  }
  for (final p in d.ram.parked) {
    if (!p.ram.flying) continue;
    final q = p.car, v = p.body.linearVelocity;
    out.add(CarPose(x: q.x, y: q.y, heading: q.heading, halfLength: q.hl ?? 0, halfWidth: q.hw ?? 0, vx: v.x, vy: v.y));
  }
  return out;
}

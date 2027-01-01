import { Body, Chain, Polygon, World, type Vec2Value } from 'planck';

import type { CarSpec } from '../gen/schema';
import type { Tuning, TuningLayers } from '../gen/tuning';
import type { ChunkData } from '../world/chunk';
import { chunkKey, type City, type EdgeHit, type RoadEdge, type RoadGraph } from '../world/model';
import { CAT_BUILDINGS, CAT_CAR, CAT_PARKED, CAT_TRAFFIC, CAT_TRAM, CAT_ZONE, Car, zoneMask } from './car';
import { Ram } from './ram';
import { ControlInput } from './controls';
import { easeHeading, FlowState, roadSpot, SLIDE_SPIN_KEEP, UNSTICK_M, wallResponse, type StuckKind } from './flow';
import { canHop, HopState } from './hop';
import { generateProps, type Prop, type PropSet } from './props';
import { Traffic } from '../traffic/traffic';
import { Trams } from '../trams/trams';
import { ZoneWorld } from './zones';
import { JumpState, slopeAccel, TERRAIN_SPEC } from './slope';
import { axisJumps, flatStructureLayer, leavesTerrain, onSurface, ridesEdge, structureLayer, type Terrain, tunnelHolds } from '../world/terrain';
import { surfaceEffect, TreeContacts, WaterFall } from './nature';
import { NatureMap, type SurfaceName, type Tree } from '../world/nature';
import { WaterClass } from '../gen/pb/citypack_pb';

/**
 * Tracks which road edge the car is on, and with it the layer (−1 tunnel, 0, +1 bridge).
 * The car only changes to an edge that shares a node with its current edge (specs/drive.md 6).
 */
export class LayerTracker {
  edge: RoadEdge | null = null;
  hit: EdgeHit | null = null;
  /**
   * The current edge was reached along the graph (a neighbour of the previous one, a spawn, a
   * deck rewind or a carriageway at the car's height), not re-acquired from off the road. A flat
   * pack has no heights, so only such an edge puts the car on a bridge: never a road above it.
   */
  linked = true;

  constructor(
    readonly graph: RoadGraph,
    readonly t: TuningLayers,
  ) {}

  get layer(): number {
    return this.hit === null ? 0 : this.hit.edge.layerAt(this.hit.t);
  }

  /**
   * Spawn: the nearest ground edge. With `onIt` (a rewind on a bridge deck) an edge under (x, y)
   * that passes it wins first, so the car stays on the deck instead of dropping to the road below.
   */
  reset(x: number, y: number, onIt?: (h: EdgeHit) => boolean): void {
    let best: EdgeHit | null = null;
    if (onIt) {
      for (const h of this.graph.near(x, y, this.t.searchM)) {
        if (h.dist > h.edge.width / 2 + this.t.switchMarginM || !onIt(h)) continue;
        if (best === null || h.dist < best.dist) best = h;
      }
    }
    this.hit = best ?? this.graph.nearest(x, y, this.t.spawnSearchM, (e) => e.isGround);
    this.edge = this.hit?.edge ?? null;
    this.linked = true;
  }

  /**
   * `reach` (optional, terrain packs) is a height test: an edge counts first (a neighbour) or only
   * (any other edge) at the car's height, so a car on a deck never switches to a road under it.
   * With it, a car that left its edge's carriageway also takes another edge at its height that it
   * is on (parallel or overlapping carriageways, a fork on a deck), instead of being held by the
   * first edge's rails.
   */
  update(x: number, y: number, reach?: (h: EdgeHit) => boolean): void {
    const cur = this.edge;
    const cands = this.graph.near(x, y, this.t.searchM);
    const onIt = (h: EdgeHit): boolean => h.dist <= h.edge.width / 2 + this.t.switchMarginM;
    // A car on a fast road takes a ramp only when it is clearly nearer (specs/artery.md v3).
    const keep = cur?.artery ? this.t.arteryKeepM : 0;
    const far = (h: EdgeHit): number => h.dist + (h.edge.artery ? 0 : keep);
    let best: EdgeHit | null = null;
    let linked = true;
    if (cur !== null) {
      const adj = new Set(this.graph.neighbours(cur.index));
      // A neighbour at the car's height first; else any neighbour: the graph links them, so a
      // step in the data at the end of a deck is a small drop, never a wall.
      for (const strict of reach ? [true, false] : [false]) {
        for (const h of cands) {
          if (!adj.has(h.edge.index) || !onIt(h) || (strict && !reach!(h))) continue;
          if (best === null || far(h) < far(best)) best = h;
        }
        if (best !== null) break;
      }
    }
    if (reach && best !== null && best.dist > best.edge.width / 2 - this.t.switchMarginM) {
      for (const h of cands) {
        if (h.dist < best.dist && h.dist <= h.edge.width / 2 && reach(h)) best = h;
      }
    }
    if (best === null) {
      // Off our edge's neighbourhood: re-acquire, staying on the current layer.
      linked = reach !== undefined;
      const l = this.layer;
      for (const h of cands) {
        if (h.edge.layerAt(h.t) !== l || !onIt(h) || (reach && !reach(h))) continue;
        if (best === null || h.dist < best.dist) best = h;
      }
    }
    if (best !== null) {
      if (best.edge !== cur) this.linked = linked;
      this.edge = best.edge;
      this.hit = best;
    } else if (cur !== null) {
      // Off-road (plaza, sidewalk): keep the edge, refresh the projection.
      let h: EdgeHit | null = null;
      for (let s = 0; s + 1 < cur.pointCount; s++) {
        const p = this.graph.project(cur, s, x, y);
        if (h === null || p.dist < h.dist) h = p;
      }
      this.hit = h;
    }
  }
}

/** Physics for M0: one car, building colliders, layers, knockable street furniture. No UI. */
export class DriveWorld {
  readonly world: World;
  car: Car;
  readonly layers: LayerTracker;
  readonly input = new ControlInput();
  readonly props = new Map<number, PropSet>();
  private readonly colliders = new Map<number, Body>();
  time = 0;
  /**
   * Client-side grip multiplier of the player's car (specs/weather.md "Přilnavost": rain_grip in
   * rain); an input to the drive, not its rule, so drive vectors and scenarios keep 1.
   */
  gripScale = 1;
  private acc = 0;
  knockedCount = 0;
  /** Bumped when the prop set changes (chunk added or removed). */
  propsVersion = 0;

  /** Skid marks: x0, y0, x1, y1 per segment, newest last. */
  readonly skids: number[] = [];
  /** Ground height of every skid segment (specs/terrain.md: marks lie on the surface). */
  readonly skidZ: number[] = [];
  private lastSkid: [number, number, number, number] | null = null;
  skidsVersion = 0;
  /** Called when a bridge or tunnel rail stops the car, with the speed into the rail (m/s). */
  onRail: ((outMps: number) => void) | null = null;
  /** Called before every fixed step (the benchmark autopilot sets the input here). */
  beforeStep: ((step: number) => void) | null = null;
  /** AI traffic and lights (specs/traffic.md); null when traffic.enabled is off. */
  readonly traffic: Traffic | null;
  /** Trams (specs/trams.md); null when trams.enabled is off or the city has no tracks. */
  readonly trams: Trams | null;
  /** Pedestrian zones and bollards (specs/zones.md). */
  readonly zones: ZoneWorld;
  /** The tank (specs/ram.md): wake, launch, chain, flight, return; the player's speed hold. */
  readonly ram: Ram;
  /** Air-tank hop (specs/hop.md): charges and flight, per session. */
  readonly hop = new HopState();
  /** Wall response, trail and rescue (specs/flow.md, F-069). */
  readonly flow: FlowState;
  /** An open context menu that does not pause (specs/flow.md: no automatic rescue then); none in W. */
  flowBlocked: () => boolean = () => false;
  /** The GPS route still ahead (interleaved metres) or null; the road move faces along it. */
  routeAhead: () => ArrayLike<number> | null = () => null;
  /** Called after every rescue move (automatic or manual) with its kind. */
  onRescue: ((kind: StuckKind) => void) | null = null;
  /** Water, green and trees of the loaded chunks (specs/nature.md); empty for a pack without nature. */
  readonly nature: NatureMap;
  /** Soft trees (specs/flow.md "Strom jako měkká překážka"). */
  readonly trees = new TreeContacts();
  /** Water fall and tow (specs/nature.md "Voda"). */
  readonly water = new WaterFall();
  /** Surface under the car in the last step (specs/nature.md "Jízda"). */
  surface: SurfaceName = 'asphalt';
  /** Called when the car drives into water (it sinks over nature.water_fall.sink_s). */
  onWater: (() => void) | null = null;
  /** Called after the sunk car was put on the nearest road node (graph node index): charge the tow. */
  onSunk: ((node: number) => void) | null = null;
  /** Static contact in the previous step; a head-on bounce needs a new contact. */
  private wallContact = false;
  /** The head-on bounce (with the 1 m unstick) is armed; see wallStep. */
  private bounceArmed = true;
  private freeT = 0;
  // Velocity before the step (the "v before contact" of specs/flow.md).
  private preVx = 0;
  private preVy = 0;
  /** Heights of the city (specs/terrain.md); flat without terrain_version. */
  readonly terrain: Terrain;
  /** Vertical state of the player's car: z, vz, airborne (specs/terrain.md "Skok"). */
  readonly jump = new JumpState();
  /** The edge whose own surface the car rides (ramp, bridge, tunnel), null = terrain (specs/terrain.md). */
  rideEdge: RoadEdge | null = null;
  /** Gradient of the ground under the car in the last step (m/m, world x/y). */
  readonly grad = { x: 0, y: 0 };
  /** Game time of the last take-off and hard landing (camera hints), −∞ before any. */
  takeoffAt = -Infinity;
  hardLandingAt = -Infinity;
  /** Landing speed of the last touchdown after a jump (m/s), 0 before any. */
  lastLanding = 0;
  private readonly slopeA = { x: 0, y: 0 };
  private terrainVersion = -1;

  constructor(
    readonly city: City,
    public spec: CarSpec,
    readonly tuning: Tuning,
  ) {
    this.world = new World({ gravity: { x: 0, y: 0 } });
    this.zones = new ZoneWorld(this.world, tuning.drive, tuning.flow.wall);
    this.flow = new FlowState(tuning.flow.rescue);
    this.layers = new LayerTracker(city.graph, tuning.layers);
    this.terrain = city.terrain;
    this.nature = new NatureMap(city.chunkM);
    this.car = this.makeCar(city.startX, city.startY, city.startHeading);
    this.layers.reset(this.car.x, this.car.y);
    this.car.setLayer(this.structureLayer(true));
    this.groundReset();
    this.traffic = tuning.traffic.enabled ? new Traffic(this.world, city, tuning) : null;
    this.trams = tuning.trams.enabled && !city.trams.isEmpty ? new Trams(this.world, city.trams, tuning, this.traffic) : null;
    if (this.traffic && this.trams) this.traffic.trams = this.trams.items;
    this.ram = new Ram(this.world, tuning);
    this.ram.inWater = (x, y) => {
      const w = this.nature.empty ? null : this.nature.waterAt(x, y);
      return w !== null && w.cls !== WaterClass.WATER_SMALL;
    };
    // A tram hit fast enough sways the tram, thumps and maybe shakes (specs/ram.md 6).
    this.trams?.onHit((tr, mps) => {
      tr.swayT = 0;
      if (mps >= tuning.ram.launchMinMps) this.ram.tramHit(mps);
    });
    this.hop.fill(spec);
  }

  private makeCar(x: number, y: number, h: number): Car {
    return new Car(this.world, this.spec, this.tuning.drive, x, y, h, this.tuning.carScale);
  }

  /** New car at (x, y) on the nearest ground road, or with `edge` on that edge (a deck, a tunnel). */
  spawn(x: number, y: number, heading: number, edge?: number): void {
    this.car.destroy();
    this.car = this.makeCar(x, y, heading);
    this.layers.reset(x, y, edge === undefined ? undefined : (h) => h.edge.index === edge);
    this.car.setLayer(this.structureLayer(true));
    this.lastSkid = null;
    this.flow.reset();
    this.wallContact = false;
    this.bounceArmed = true;
    this.trees.reset();
    this.water.reset();
    // A new body starts on the ground; the tank stays (replaceCar fills it for a hop car).
    this.hop.air = 0;
    this.hop.t = 0;
    this.setPlayerAirborne(false);
    this.groundReset();
    this.ram.cancelKeep();
  }

  /**
   * Picks the surface under the car (specs/terrain.md: an edge on ramps, bridges and in tunnels).
   * Onto an edge from another surface only at the car's height (`free`: a teleport puts it there),
   * so a car under a deck or beside a ramp never pops up onto it.
   */
  private pickSurface(free = false): RoadEdge | null {
    const h = this.layers.hit, e = this.layers.edge, car = this.car, t = this.terrain;
    const margin = this.tuning.layers.switchMarginM;
    if (e === null || h === null) return null;
    let rides = ridesEdge(e, car.layer, h.dist, margin);
    let ez = 0, tz: number | null = null;
    if (!rides && t.enabled && e.z !== null && h.dist <= e.width / 2 + margin) {
      // A ground road whose profile leaves the terrain (an elevated street without the bridge
      // flag, a step in the data): the car keeps to the road where the graph puts it.
      ez = t.edgeZ(e, car.x, car.y);
      tz = t.terrainAt(car.x, car.y);
      // Without the terrain under it (a chunk not loaded yet at speed) the road is all there is.
      rides = tz === null || leavesTerrain(ez - tz, e === this.rideEdge, this.tuning.slopePhysics.roadFollowM, this.clearM);
    }
    if (!rides) return null;
    if (free || e === this.rideEdge || car.layer !== 0) return e;
    if (tz === null) {
      ez = t.edgeZ(e, car.x, car.y);
      tz = t.terrainAt(car.x, car.y);
    }
    return onSurface(ez, tz, this.jump.z, this.clearM) ? e : null;
  }

  /** A deck stands at least this above what it crosses (terrain.pipeline.bridge_min_clear_m). */
  private get clearM(): number {
    return this.tuning.terrain.pipeline.bridgeMinClearM;
  }

  /**
   * The car's collision layer (structureLayer / flatStructureLayer in world/terrain.ts): the
   * tracker's, or ±1 on the layer-0 part of a bridge or ramp the car is on, −1 between the walls of
   * a tunnel (specs/terrain.md v8). `free` = a teleport:
   * the car is on its edge.
   */
  private structureLayer(free = false): number {
    const h = this.layers.hit, l = this.layers.layer;
    if (h === null) return l;
    const car = this.car, e = h.edge, margin = this.tuning.layers.switchMarginM;
    const high = this.terrain.enabled && e.z !== null;
    const ez = high ? this.terrain.edgeZ(e, car.x, car.y) : 0;
    const tz = high ? this.terrain.terrainAt(car.x, car.y) : 0;
    const z = free || !high ? ez : this.jump.z;
    if (l === 0 && (free || this.layers.linked)) {
      const was = !free && car.layer < 0, mouth = this.tuning.layers.tunnelMouthM;
      if (tunnelHolds(e, h.t * e.length, h.dist, margin, mouth, was, ez, tz, z, this.clearM)) return -1;
    }
    if (!high) return flatStructureLayer(e, l, h.dist, margin, free || this.layers.linked);
    return structureLayer(e, l, h.dist, margin, ez, tz, z, this.clearM);
  }

  /**
   * Height test of the layer tracker (terrain packs, LayerTracker.update): an edge at the car's
   * height, so a car on a deck does not drop to the road below or the reverse.
   */
  private readonly reachZ = (h: EdgeHit): boolean => {
    // The edge's own profile (a ground road's follows the terrain), against the ground under the car.
    const e = h.edge;
    if (e.z === null) return true;
    return Math.abs(this.terrain.edgeZ(e, this.car.x, this.car.y) - (this.jump.z - this.jump.gap)) <= this.clearM;
  };

  private get reach(): ((h: EdgeHit) => boolean) | undefined {
    return this.terrain.enabled ? this.reachZ : undefined;
  }

  /** No terrain under the car in the last step. */
  private bare = false;

  /** Ground height under the car on its surface (0 in a flat pack). */
  groundZ(): number {
    return this.terrain.groundZ(this.car.x, this.car.y, this.rideEdge);
  }

  /** Teleport, rescue or a new body: z = g, vz = 0, on the ground (specs/terrain.md). */
  private groundReset(): void {
    this.rideEdge = this.pickSurface(true);
    this.jump.reset(this.groundZ());
    this.terrainVersion = this.terrain.version;
  }

  /**
   * Vertical step after the horizontal move (specs/terrain.md "Skok"): a surface change or newly
   * loaded terrain re-bases g_prev; a hard landing costs speed and shakes the camera.
   */
  private jumpStep(step: number): void {
    const sp = this.tuning.slopePhysics, j = this.jump;
    const surf = this.pickSurface();
    // Off the road over a missing chunk the height comes from the nearest node and may step: never a jump.
    const bare = surf === null && this.terrain.terrainAt(this.car.x, this.car.y) === null;
    const changed = surf !== this.rideEdge || this.terrain.version !== this.terrainVersion || bare || this.bare;
    this.bare = bare;
    this.rideEdge = surf;
    this.terrainVersion = this.terrain.version;
    // On the inside of a bend the nearest point of the axis jumps ahead, in a hairpin to the other arm: no ground speed from that.
    if (changed || (surf !== null && axisJumps(this.groundZ() - j.gPrev, this.car.speed * step, sp.edgeMaxGrade))) j.rebase(this.groundZ(), sp.stepBlendMaxM);
    j.ease(step, sp.stepBlendS);
    const was = j.airborne;
    const landing = j.step(this.groundZ(), step, sp.gravity, sp.suspensionTravel, surf?.artery ?? false);
    if (!was && j.airborne) this.takeoffAt = this.time;
    if (landing !== null) {
      this.lastLanding = landing;
      if (landing > sp.hardLanding) {
        const v = this.car.body.getLinearVelocity();
        const k = TERRAIN_SPEC.hardLandingKeep;
        this.car.body.setLinearVelocity({ x: v.x * k, y: v.y * k });
        this.hardLandingAt = this.time;
      }
    }
  }

  /** The car flies after a terrain edge (not the hop). */
  get jumping(): boolean {
    return this.jump.airborne;
  }

  /** Switches to another car (specs/cars.md): a new body with that car's parameters, at rest. */
  replaceCar(spec: CarSpec, x: number, y: number, heading: number): void {
    this.spec = spec;
    this.spawn(x, y, heading);
    this.hop.fill(spec);
  }

  /**
   * Same car, new parameters (tuning, specs/garage.md "Účinek na jízdu"): the body is rebuilt in
   * place at rest from [spec]; the air tank stays.
   */
  rebuildCar(spec: CarSpec): void {
    const c = this.car;
    this.spec = spec;
    this.spawn(c.x, c.y, c.heading);
  }

  /** The driven car can hop now (specs/hop.md canHop). */
  get canHop(): boolean {
    const c = this.car;
    return !this.water.sinking && canHop(this.spec, this.hop.charges, this.hop.air, c.layer, c.speed, this.tuning.hop);
  }

  /** "Skok": takes off when canHop allows it; false otherwise (the HUD shows why). */
  tryHop(): boolean {
    const c = this.car;
    if (this.water.sinking || !this.hop.start(this.spec, c.layer, c.speed, this.tuning.hop)) return false;
    c.setAirborne(true);
    this.setPlayerAirborne(true);
    return true;
  }

  private setPlayerAirborne(on: boolean): void {
    if (this.traffic) this.traffic.playerAirborne = on;
    if (this.trams) this.trams.playerAirborne = on;
  }

  addChunk(c: ChunkData): void {
    const key = chunkKey(c.x, c.y);
    if (this.colliders.has(key)) return;
    this.terrain.addChunk(c);
    const w = this.tuning.flow.wall;
    const body = this.world.createBody({ type: 'static' });
    // Static contacts use flow.wall friction and restitution (specs/flow.md), not drive.building_*.
    const opt = {
      friction: w.friction,
      restitution: w.restitution,
      filterCategoryBits: CAT_BUILDINGS,
      filterMaskBits: CAT_CAR | CAT_PARKED | CAT_TRAFFIC, // pushed parked and loose traffic cars stop at walls
    };
    for (const b of c.buildings) {
      if (!b.collide) continue;
      let start = 0;
      for (const end of b.ringEnds) {
        const pts: Vec2Value[] = [];
        for (let i = start; i < end; i++) {
          const p = { x: b.xy[2 * i]!, y: b.xy[2 * i + 1]! };
          const q = pts[pts.length - 1];
          // planck rejects nearly coincident chain vertices.
          if (q === undefined || Math.hypot(p.x - q.x, p.y - q.y) > 0.01) pts.push(p);
        }
        const first = pts[0], last = pts[pts.length - 1];
        if (first && last && pts.length > 1 && Math.hypot(first.x - last.x, first.y - last.y) <= 0.01) pts.pop();
        start = end;
        try {
          if (pts.length >= 4) body.createFixture({ shape: new Chain(pts, true), ...opt });
          else if (pts.length === 3) body.createFixture({ shape: new Polygon(pts), ...opt });
        } catch {
          // Degenerate ring (collinear points); skip it like client F.
        }
      }
    }
    this.colliders.set(key, body);
    this.zones.addChunk(c);
    if (c.nature) this.nature.add(c.nature);
    this.props.set(key, generateProps(this.city.graph, c.x, c.y, this.tuning));
    this.propsVersion++;
  }

  removeChunk(c: ChunkData): void {
    const key = chunkKey(c.x, c.y);
    const body = this.colliders.get(key);
    if (body) this.world.destroyBody(body);
    this.colliders.delete(key);
    this.zones.removeChunk(c);
    this.terrain.removeChunk(c);
    this.nature.remove(c.x, c.y);
    if (this.props.delete(key)) this.propsVersion++;
  }

  /**
   * Fixed steps one frame may run at most (specs/drive.md v7: 6; specs/quality.md v2 lowers it on a
   * weak device). The rest of the frame's dt is dropped: the world slows down instead.
   */
  maxSteps = 6;
  /** planck.js velocity iterations; null = drive.velocity_iterations (specs/quality.md "Klient W"). */
  velocityIterations: number | null = null;

  /** Runtime switches of specs/diag.md v2 "Přepínače výkonu": off = no cars (trams), none spawn. */
  get trafficOn(): boolean {
    return this.trafficOn_;
  }

  set trafficOn(v: boolean) {
    if (v === this.trafficOn_) return;
    this.trafficOn_ = v;
    if (!v) this.traffic?.reset();
  }

  private trafficOn_ = true;

  get tramsOn(): boolean {
    return this.tramsOn_;
  }

  set tramsOn(v: boolean) {
    if (v === this.tramsOn_) return;
    this.tramsOn_ = v;
    if (!v) this.trams?.reset();
  }

  private tramsOn_ = true;

  /** Time of the last update by part, ms (specs/diag.md v2 "Rozpis snímku"). */
  readonly stats = { steps: 0, totalMs: 0, box2dMs: 0, trafficMs: 0, tramsMs: 0 };

  /** Advances with a fixed step (drive.step_hz). */
  update(dt: number): void {
    const st = this.stats;
    const t0 = performance.now();
    st.steps = 0;
    st.box2dMs = 0;
    st.trafficMs = 0;
    st.tramsMs = 0;
    const step = 1 / this.tuning.drive.stepHz;
    this.acc = Math.min(this.acc + dt, step * this.maxSteps);
    while (this.acc >= step) {
      this.acc -= step;
      this.fixedStep(step);
      st.steps++;
    }
    st.totalMs = performance.now() - t0;
  }

  private fixedStep(step: number): void {
    const d = this.tuning.drive;
    this.time += step;
    this.beforeStep?.(step);
    const air = this.hop.airborne;
    const frozen = this.flow.animT > 0;
    const sinking = this.water.sinking;
    if (sinking) {
      // Sinking (specs/nature.md "Voda"): no control, the entry velocity runs out over sink_s.
      const v = this.water.velocity(this.tuning.nature.waterFall.sinkS);
      this.car.body.setLinearVelocity(v);
      this.car.body.setAngularVelocity(0);
    } else if (frozen) {
      // Rescue animation (specs/flow.md): the car stands where it was put.
      this.car.body.setLinearVelocity({ x: 0, y: 0 });
      this.car.body.setAngularVelocity(0);
    } else if (air) {
      // In the air (specs/hop.md): no input, no tyres, buildings only, the layer stays.
      this.car.fly();
    } else if (this.jump.airborne) {
      // Over a terrain edge (specs/terrain.md "Skok"): only drag.
      this.updateZoneMask();
      this.car.coast();
    } else {
      this.updateZoneMask();
      // Surface under the car (specs/nature.md "Jízda", specs/flow.md "Les"); asphalt off the ground layer.
      const car = this.car;
      this.surface = car.layer === 0 && !this.nature.empty ? this.nature.surfaceAt(car.x, car.y) : 'asphalt';
      this.slopeStep(surfaceEffect(this.surface, this.tuning));
    }
    const st = this.stats;
    let t = performance.now();
    if (this.trafficOn_) this.traffic?.preStep(step, this.car);
    let t2 = performance.now();
    st.trafficMs += t2 - t;
    const solid = this.traffic?.solid ?? true;
    this.ram.time = this.time;
    this.ram.preStep(step, this.car, this.trafficOn_ ? this.traffic : null, solid, air);
    if (this.tramsOn_) this.trams?.preStep(step, this.car);
    t = performance.now();
    st.tramsMs += t - t2;
    const pv = this.car.body.getLinearVelocity();
    this.preVx = pv.x;
    this.preVy = pv.y;
    this.world.step(step, this.velocityIterations ?? d.velocityIterations, d.positionIterations);
    st.box2dMs += performance.now() - t;
    if (air) {
      this.car.body.setAngularVelocity(0);
      // The edge is still tracked (rails, ride surface) but the car keeps its layer (specs/hop.md v2).
      this.layers.update(this.car.x, this.car.y, this.reach);
      if (this.hop.step(step)) this.land();
    } else {
      this.layers.update(this.car.x, this.car.y, this.reach);
      this.car.setLayer(this.structureLayer());
    }
    if (!this.terrain.enabled) {
      // Flat pack: z = 0, never airborne (specs/terrain.md "Hraniční případy").
    } else if (air || frozen) {
      this.groundReset();
    } else {
      this.jumpStep(step);
    }
    t = performance.now();
    this.ram.postStep(step, this.car, this.trafficOn_ ? this.traffic : null, solid, air);
    if (this.trafficOn_) this.traffic?.postStep(this.car);
    t2 = performance.now();
    st.trafficMs += t2 - t;
    if (this.tramsOn_) this.trams?.postStep(this.car);
    st.tramsMs += performance.now() - t2;
    const rail = this.car.layer !== 0 ? this.rails() : null;
    if (sinking) {
      this.car.body.setAngularVelocity(0);
      if (this.water.step(step, this.tuning.nature.waterFall.sinkS)) this.sunk();
    } else if (frozen) {
      this.car.body.setLinearVelocity({ x: 0, y: 0 });
      this.car.body.setAngularVelocity(0);
    } else {
      this.wallStep(step, rail);
      this.tramSlide(step);
      this.treeStep(step);
      this.waterStep();
    }
    if (sinking || frozen || air) this.ram.cancelKeep();
    else this.ram.keepStep(step, this.car);
    this.stepProps(step);
    this.skidMarks();
    this.speedGuard();
    this.rescueStep(step);
  }

  /** Speed guard (specs/drive.md v7 step 7): a body faster than drive.max_body_mps is cut to it. */
  private speedGuard(): void {
    const v = this.car.body.getLinearVelocity();
    const max = this.tuning.drive.maxBodyMps;
    const l2 = v.x * v.x + v.y * v.y;
    if (l2 <= max * max) return;
    const k = max / Math.sqrt(l2);
    this.car.body.setLinearVelocity({ x: v.x * k, y: v.y * k });
  }

  /**
   * Tyres with the slope (specs/terrain.md "Svah", after drive step 5): grip × k and the force
   * m · a_svah at the centre of mass; below stop_speed without throttle the car holds.
   */
  private slopeStep(eff: { grip: number; speed: number }): void {
    const car = this.car, sp = this.tuning.slopePhysics;
    let k = 1;
    if (this.terrain.enabled) {
      this.terrain.grad(car.x, car.y, this.rideEdge, this.grad);
      k = slopeAccel(this.grad.x, this.grad.y, sp, this.slopeA);
    }
    car.gripScale = this.gripScale * eff.grip * k;
    car.brakeScale = eff.grip;
    car.powerScale = eff.speed;
    // Slope pull along the heading for the cruise hold (specs/drive.md v2 step 2), same a_svah.
    const h = car.heading;
    const slopeF = this.terrain.enabled ? this.slopeA.x * Math.cos(h) + this.slopeA.y * Math.sin(h) : 0;
    const step = 1 / this.tuning.drive.stepHz, art = this.tuning.drive.artery, city = this.tuning.speedMps.cruise;
    const d = step / art.blendS;
    car.arteryMix = Math.min(1, Math.max(0, car.arteryMix + (this.layers.edge?.artery ? d : -d)));
    car.drive(this.input, step, (city + (Math.max(city, art.cruiseMps) - city) * car.arteryMix) * eff.speed, this.tuning.speedMps.topDefault * eff.speed, slopeF);
    if (!this.terrain.enabled) return;
    if (car.speed < this.tuning.drive.stopSpeedMps && car.accel === 0) return;
    const m = car.body.getMass();
    car.body.applyForceToCenter({ x: this.slopeA.x * m, y: this.slopeA.y * m }, true);
  }

  /**
   * Static contact response (specs/flow.md "Náraz do pevné překážky") after the physics step. The
   * contact normal is the one the pre-step velocity drives into most. A slide applies in every step
   * of contact; the head-on bounce only on a new contact while armed: it disarms itself until the
   * car has been free of static contact for flow.rescue.stuck_time_s or was rescued, so a car
   * pushing into a wall comes to rest there (and is rescued) instead of bouncing forever.
   */
  private wallStep(step: number, rail: { nx: number; ny: number } | null): void {
    const car = this.car, body = car.body;
    const vx = this.preVx, vy = this.preVy;
    let nx = 0, ny = 0, best = Infinity;
    for (let ce = body.getContactList(); ce; ce = ce.next) {
      const c = ce.contact;
      if (!c.isTouching()) continue;
      const fa = c.getFixtureA(), fb = c.getFixtureB();
      const mine = fa.getBody() === body;
      const other = mine ? fb : fa;
      if ((other.getFilterCategoryBits() & (CAT_BUILDINGS | CAT_ZONE)) === 0) continue;
      const wm = c.getWorldManifold(null);
      if (!wm) continue;
      // planck's normal points from A to B; n must point from the wall to the car.
      const sx = mine ? -wm.normal.x : wm.normal.x, sy = mine ? -wm.normal.y : wm.normal.y;
      const vn = vx * sx + vy * sy;
      if (vn < best) {
        best = vn;
        nx = sx;
        ny = sy;
      }
    }
    if (rail) {
      const vn = vx * rail.nx + vy * rail.ny;
      if (vn < best) {
        best = vn;
        nx = rail.nx;
        ny = rail.ny;
      }
    }
    const contact = best !== Infinity;
    const isNew = contact && !this.wallContact;
    this.wallContact = contact;
    if (!contact) {
      this.freeT += step;
      if (this.freeT >= this.tuning.flow.rescue.stuckTimeS) this.bounceArmed = true;
      return;
    }
    this.freeT = 0;
    const r = wallResponse(vx, vy, nx, ny, this.tuning.flow.wall);
    if (r === null) return;
    if (r.slide) {
      body.setLinearVelocity({ x: r.vx, y: r.vy });
      body.setTransform(body.getPosition(), easeHeading(body.getAngle(), r.tx, r.ty, step));
      body.setAngularVelocity(body.getAngularVelocity() * SLIDE_SPIN_KEEP);
    } else if (isNew && this.bounceArmed) {
      this.bounceArmed = false;
      const p = body.getPosition();
      body.setTransform({ x: p.x + nx * UNSTICK_M, y: p.y + ny * UNSTICK_M }, body.getAngle());
      body.setLinearVelocity({ x: r.vx, y: r.vy });
      body.setAngularVelocity(0);
    }
  }

  /**
   * Tank slide along a tram (specs/ram.md 6): touching a tram car while driving into it, the
   * player keeps max(tangential, ram.keep.heavy × |v₀|) along the car's axis at any angle.
   */
  private tramSlide(step: number): void {
    if (!this.trams) return;
    const car = this.car, body = car.body;
    const vx = this.preVx, vy = this.preVy;
    let nx = 0, ny = 0, best = Infinity, ax = 0, ay = 0;
    for (let ce = body.getContactList(); ce; ce = ce.next) {
      const c = ce.contact;
      if (!c.isTouching()) continue;
      const fa = c.getFixtureA(), fb = c.getFixtureB();
      const mine = fa.getBody() === body;
      const other = mine ? fb : fa;
      if ((other.getFilterCategoryBits() & CAT_TRAM) === 0) continue;
      const wm = c.getWorldManifold(null);
      if (!wm) continue;
      const sx = mine ? -wm.normal.x : wm.normal.x, sy = mine ? -wm.normal.y : wm.normal.y;
      const vn = vx * sx + vy * sy;
      if (vn < best) {
        best = vn;
        nx = sx;
        ny = sy;
        const a = other.getBody().getAngle();
        ax = Math.cos(a);
        ay = Math.sin(a);
      }
    }
    if (best >= 0) return;
    const v = Math.hypot(vx, vy);
    const tvx = vx - best * nx, tvy = vy - best * ny;
    const sgn = vx * ax + vy * ay >= 0 ? 1 : -1;
    const tx = ax * sgn, ty = ay * sgn;
    const sp = Math.max(Math.hypot(tvx, tvy), this.tuning.ram.keep.heavy * v);
    body.setLinearVelocity({ x: tx * sp, y: ty * sp });
    body.setTransform(body.getPosition(), easeHeading(body.getAngle(), tx, ty, step));
    body.setAngularVelocity(body.getAngularVelocity() * SLIDE_SPIN_KEEP);
  }

  /**
   * Soft trees (specs/flow.md "Strom jako měkká překážka"): trunks are sensors on the ground layer;
   * the start of an overlap slows the car (and fells a sapling), the overlap pushes it aside.
   */
  private treeStep(step: number): void {
    const car = this.car;
    // Only a car on the terrain itself meets trees: not on a deck, ramp or tunnel surface.
    if (car.layer !== 0 || car.airborne || this.rideEdge !== null || this.jump.airborne || this.nature.empty) {
      this.trees.clear(step);
      return;
    }
    const v = car.body.getLinearVelocity();
    // A trunk counts only at the car's height (a tree under a deck or down a bank does not).
    const g = this.jump.z - this.jump.gap, clear = this.clearM, terrain = this.terrain;
    const atCar = terrain.enabled ? (t: Tree): boolean => Math.abs((terrain.terrainAt(t.x, t.y) ?? g) - g) <= clear : undefined;
    const r = this.trees.step(step, this.time, this.nature, { x: car.x, y: car.y, vx: v.x, vy: v.y, halfWidth: car.halfWidth }, this.tuning, atCar);
    if (r === null) return;
    car.body.setLinearVelocity({ x: r.vx, y: r.vy });
    if (r.yaw !== 0) car.body.setTransform(car.body.getPosition(), car.body.getAngle() + r.yaw);
  }

  /**
   * Water (specs/nature.md "Voda"): the car's centre on the ground layer in water (not `small`) and
   * off the carriageway of its edge starts the sink. No wall at the bank: quays and piers can be left.
   */
  private waterStep(): void {
    const car = this.car;
    // Never from a deck, ramp or tunnel surface (the car rides it, specs/terrain.md).
    if (car.layer !== 0 || car.airborne || this.rideEdge !== null || this.nature.empty) return;
    const w = this.nature.waterAt(car.x, car.y);
    if (w === null || w.cls === WaterClass.WATER_SMALL) return;
    const h = this.layers.hit;
    if (h !== null && h.edge.isGround && h.dist <= h.edge.width / 2) return;
    const v = car.body.getLinearVelocity();
    this.water.start(v.x, v.y);
    this.trees.clear(0);
    this.onWater?.();
  }

  /** The car has sunk: on the nearest kept ground node, facing along its edge, at rest; then the tow. */
  private sunk(): void {
    const car = this.car;
    this.water.reset();
    const s = roadSpot(this.city.graph, car.x, car.y, null, this.tuning.layers.searchM);
    if (s !== null) this.place(s.x, s.y, s.heading);
    this.flow.reset();
    this.onSunk?.(s?.node ?? -1);
  }

  /** Trail and automatic rescue (specs/flow.md "Vyproštění"); the move itself is place(). */
  private rescueStep(step: number): void {
    const car = this.car, inp = this.input;
    const plan = this.flow.step(step, this.time, {
      x: car.x, y: car.y, heading: car.heading, speed: car.speed,
      braking: inp.brake > 0 || inp.handbrake, airborne: car.airborne || this.jump.airborne,
    }, this.flowBlocked() || this.water.sinking);
    if (plan === null) return;
    if (plan.kind === 'road') this.toRoadSpot();
    else this.place(plan.point.x, plan.point.y, plan.point.heading, true);
    this.onRescue?.(plan.kind);
  }

  /**
   * "Na silnici" (button or pause menu, specs/flow.md): the road move, free, counted as stuck.
   * Returns false when the city has no kept ground road.
   */
  toRoad(): boolean {
    const car = this.car;
    this.flow.manual(this.time, car.x, car.y);
    const ok = this.toRoadSpot();
    this.onRescue?.('button');
    return ok;
  }

  private toRoadSpot(): boolean {
    const car = this.car;
    const s = roadSpot(this.city.graph, car.x, car.y, this.routeAhead(), this.tuning.layers.searchM);
    if (s === null) return false;
    this.place(s.x, s.y, s.heading);
    return true;
  }

  /**
   * The rescue move: same body, at rest, on the ground at (x, y). A rewind along the trail
   * (`onDeck`) keeps a car that was on a bridge deck on that deck (an edge at its height).
   */
  private place(x: number, y: number, heading: number, onDeck = false): void {
    const car = this.car, body = car.body;
    const z = this.jump.z;
    body.setTransform({ x, y }, heading);
    body.setLinearVelocity({ x: 0, y: 0 });
    body.setAngularVelocity(0);
    car.wheelAngle = 0;
    this.ram.cancelKeep();
    const deck = onDeck && this.terrain.enabled
      ? (h: EdgeHit): boolean => !h.edge.isGround && h.edge.z !== null && Math.abs(this.terrain.edgeZ(h.edge, x, y) - z) <= this.clearM
      : undefined;
    this.layers.reset(x, y, deck);
    car.setLayer(this.structureLayer(true));
    this.lastSkid = null;
    this.wallContact = false;
    this.bounceArmed = true;
    this.freeT = 0;
    this.groundReset();
  }

  /**
   * Landing: the layer of the tracked edge and its mask come back (deck rails and deck traffic on a
   * bridge, specs/hop.md v2); the zone test runs with the hold-off (a car landing on bollards gets
   * out first, specs/zones.md); overlapping traffic is pushed (traffic step 7).
   */
  private land(): void {
    const car = this.car;
    car.setLayer(this.structureLayer());
    const r = Math.hypot(car.halfLength, car.halfWidth) + this.tuning.drive.bodyRoundM;
    this.inZone = car.layer === 0 && this.zones.insideFor(car.x, car.y, r, true);
    car.setZone(zoneMask(car.spec.class, this.inZone || this.onRamp()));
    car.setAirborne(false);
    this.setPlayerAirborne(false);
  }

  /** CAT_ZONE in the player's mask (specs/zones.md); the inside test only counts on layer 0. */
  private updateZoneMask(): void {
    const car = this.car;
    const r = Math.hypot(car.halfLength, car.halfWidth) + this.tuning.drive.bodyRoundM;
    this.inZone = car.layer === 0 && this.zones.insideFor(car.x, car.y, r, this.inZone);
    car.setZone(zoneMask(car.spec.class, this.inZone || this.onRamp()));
  }

  /**
   * On the carriageway of a bridge or ramp edge: bollards never stand there (specs/zones.md, a
   * road stays passable over its whole width), so a stray barrier line of the pack does not stop
   * the car at a bridgehead.
   */
  private onRamp(): boolean {
    const h = this.layers.hit;
    if (h === null) return false;
    const e = h.edge;
    return (e.bridge || e.layerFrom !== 0 || e.layerTo !== 0) && !e.tunnel && h.dist <= e.width / 2;
  }
  /** Last zone test result (the hold-off in specs/zones.md). */
  private inZone = false;

  /**
   * Keeps the car on bridge decks and in tunnels; returns the rail's normal (towards the road) when
   * the car moved into it, a static contact for wallStep (specs/flow.md: bridge rails).
   */
  private rails(): { nx: number; ny: number } | null {
    const h = this.layers.hit;
    if (h === null || h.dist === 0) return null;
    const car = this.car;
    const limit = Math.max(0, h.edge.width / 2 - car.halfWidth * this.tuning.layers.railMargin);
    if (h.dist <= limit) return null;
    const nx = (car.x - h.x) / h.dist, ny = (car.y - h.y) / h.dist;
    const v = car.body.getLinearVelocity();
    const out = v.x * nx + v.y * ny;
    car.body.setTransform({ x: h.x + nx * limit, y: h.y + ny * limit }, car.body.getAngle());
    if (out > 0) {
      this.onRail?.(out);
      const k = out * this.tuning.layers.railBounce;
      car.body.setLinearVelocity({ x: v.x - nx * k, y: v.y - ny * k });
      return { nx: -nx, ny: -ny };
    }
    return null;
  }

  /** True while some knocked prop is still flying (its render transform changes). */
  propsMoving = false;

  private stepProps(step: number): void {
    const t = this.tuning.props;
    const car = this.car;
    const ang = car.heading, cos = Math.cos(ang), sin = Math.sin(ang);
    const cx = car.x, cy = car.y;
    const v = car.body.getLinearVelocity();
    const speed = Math.sqrt(v.x * v.x + v.y * v.y);
    const damp = t.flyDamping ** step;
    let moving = false;
    for (const set of this.props.values()) {
      for (const p of set.props) {
        if (p.knocked) {
          const age = this.time - p.knockedAt;
          if (age < t.flyS) {
            p.ox += p.vx * step;
            p.oy += p.vy * step;
            p.rot += p.spin * step;
            p.vx *= damp;
            p.vy *= damp;
            p.spin *= damp;
            moving = true;
          } else if (age > t.respawnS) {
            p.knocked = false;
            p.ox = p.oy = p.rot = 0;
            moving = true;
          }
          continue;
        }
        if (car.layer !== 0 || car.airborne || this.jump.airborne || speed < t.knockMinMps) continue;
        const dx = p.x - cx, dy = p.y - cy;
        const reachX = car.halfLength + p.radius, reachY = car.halfWidth + p.radius;
        if (Math.abs(dx) > reachX + reachY || Math.abs(dy) > reachX + reachY) continue;
        const lx = dx * cos + dy * sin, ly = -dx * sin + dy * cos;
        if (Math.abs(lx) > reachX || Math.abs(ly) > reachY) continue;
        const side = ly >= 0 ? 1 : -1;
        p.knocked = true;
        p.knockedAt = this.time;
        p.vx = v.x * t.knockCarry - side * sin * speed * t.knockSide;
        p.vy = v.y * t.knockCarry + side * cos * speed * t.knockSide;
        p.spin = side * (t.knockSpin + speed * t.knockSpinPerMps);
        this.knockedCount++;
        moving = true;
        car.body.setLinearVelocity({ x: v.x * t.knockSlowdown, y: v.y * t.knockSlowdown });
      }
    }
    this.propsMoving = moving;
  }

  private skidMarks(): void {
    const s = this.tuning.skids;
    const car = this.car;
    if (car.rearSlip < s.minSlipMps && !(car.braking && car.speed > s.brakeMinMps)) {
      this.lastSkid = null;
      return;
    }
    const ang = car.heading, cos = Math.cos(ang), sin = Math.sin(ang);
    const off = -car.axleOffset, side = car.halfWidth;
    const rx = car.x + cos * off, ry = car.y + sin * off;
    const lx = rx - sin * side, ly = ry + cos * side, qx = rx + sin * side, qy = ry - cos * side;
    const last = this.lastSkid;
    if (last !== null) {
      this.skids.push(last[0], last[1], lx, ly, last[2], last[3], qx, qy);
      const g = this.jump.z - this.jump.gap;
      this.skidZ.push(g, g);
      const max = s.maxSegments * 4;
      if (this.skids.length > max) this.skids.splice(0, this.skids.length - max);
      if (this.skidZ.length > s.maxSegments) this.skidZ.splice(0, this.skidZ.length - s.maxSegments);
      this.skidsVersion++;
    }
    this.lastSkid = [lx, ly, qx, qy];
  }

  /** Props within radius of (x, y). */
  *propsNear(x: number, y: number, radius: number): Generator<Prop> {
    for (const set of this.props.values()) {
      for (const p of set.props) if (Math.abs(p.x - x) < radius && Math.abs(p.y - y) < radius) yield p;
    }
  }

  /** Distance from the car to the nearest roadblock on its edge's neighbourhood, or null. */
  borderDistance(): number | null {
    const g = this.city.graph;
    const e = this.layers.edge;
    if (e === null) return null;
    let best: number | null = null;
    for (const ei of g.neighbours(e.index)) {
      const n = g.edges[ei]!;
      for (const node of [n.from, n.to]) {
        if (!g.border[node]) continue;
        const d = Math.hypot(g.nodeXY[2 * node]! - this.car.x, g.nodeXY[2 * node + 1]! - this.car.y);
        if (best === null || d < best) best = d;
      }
    }
    return best;
  }
}

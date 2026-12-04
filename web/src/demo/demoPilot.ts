import type { ControlInput } from '../drive/controls';
import type { DriveWorld } from '../drive/driveWorld';
import type { RoutePath } from '../drive/route';
import type { Tuning, TuningDemo } from '../gen/tuning';
import type { TrafficCar } from '../traffic/traffic';
import type { Tram } from '../trams/trams';
import type { RoadGraph, TrackGraph } from '../world/model';

/**
 * Demo shot ?demo=roadster (specs/bench.md v3 "Demo záběr", Prompts/05 L-S9). Pure logic without
 * Babylon: the pilot drives the demo route uphill in the right lane, a tram with a queue of cars
 * stands ahead, the car pulls out, hops over the queue with its flip, lands in the overtaking lane,
 * passes the tram, returns to its lane and brakes to a stop. The world steps with a fixed frame
 * time, so two runs put the car at the same place at the same demo time.
 */
export type DemoPhase = 'approach' | 'pull' | 'air' | 'pass' | 'back' | 'stop' | 'done';

export class DemoPilot {
  /** Route progress of the car (m). */
  s = 0;
  /** Demo time (s), advanced by step. */
  t = 0;
  phase: DemoPhase = 'approach';
  /** Demo time of the take-off and of the landing (s); −1 before. */
  hopAt = -1;
  landAt = -1;
  /** Demo time when the car stood still at the end (s); −1 before. */
  doneAt = -1;
  /** Route distance where the queue starts (its rear) and the tram head, updated every step. */
  queueRear = Infinity;
  tramHead = -Infinity;
  /** Car position at every whole demo second (index 0 = second 1), for the replay check. */
  readonly track: { x: number; y: number }[] = [];
  /** The staged tram and its queue (other traffic is scenery). */
  tram: Tram | null = null;
  readonly queue: TrafficCar[] = [];
  private offset: number;
  private stopFrom = 0;

  constructor(
    readonly route: RoutePath,
    readonly tuning: Tuning,
    readonly demo: TuningDemo = tuning.demo,
  ) {
    this.offset = demo.laneM;
  }

  /** Car at the route start in the right lane; tram and queue ahead (specs/bench.md v3). */
  start(drive: DriveWorld, graph: RoadGraph, tracks: TrackGraph): void {
    const d = this.demo;
    const p = this.lanePoint(0, d.laneM);
    drive.spawn(p.x, p.y, p.dir);
    // The car flies through nothing it should not: traffic and trams are not solid for the pilot.
    if (drive.traffic) drive.traffic.solid = false;
    if (drive.trams) drive.trams.solid = false;
    const tram = placeTram(tracks, this.route, d.tramAtM);
    this.tram = tram && drive.trams ? drive.trams.addTram(tram.edge, tram.dir, tram.s) : null;
    // The tram stands at its stop until the car is over the queue, then leaves.
    if (this.tram) this.tram.dwellTimer = d.tramHoldS;
    this.queue.length = 0;
    if (drive.traffic && this.tram) {
      let rear = Infinity;
      for (const c of this.tram.cars) rear = Math.min(rear, this.route.project(c.x, c.y, 0, this.route.length) - c.halfLength);
      const carL = this.tuning.traffic.carLengthM * this.tuning.carScale;
      for (let i = 0; i < d.queueCars; i++) {
        const at = edgeAt(graph, this.route, rear - d.queueGapM - carL / 2 - i * (carL + d.queueGapM));
        const c = at ? drive.traffic.addCar(at.edge, at.dir, at.s, 0) : null;
        if (c) this.queue.push(c);
      }
    }
    this.s = 0;
    this.t = 0;
    this.track.length = 0;
    this.phase = 'approach';
    this.offset = d.laneM;
  }

  /** One fixed drive step: route progress, queue, phase and the input (beforeStep). */
  step(drive: DriveWorld, input: ControlInput, dt: number): void {
    const d = this.demo, b = this.tuning.bench, car = drive.car, r = this.route;
    this.t += dt;
    while (this.track.length < Math.floor(this.t + 1e-9)) this.track.push({ x: car.x, y: car.y });
    this.s = r.project(car.x, car.y, this.s - b.searchBackM, this.s + b.searchAheadM);
    this.scan();
    const nose = this.s + car.halfLength;
    input.reset();
    switch (this.phase) {
      case 'approach':
        if (this.queueRear - nose <= d.pullM) this.phase = 'pull';
        break;
      case 'pull':
        if (this.queueRear - nose <= d.hopGapM && drive.tryHop()) {
          this.phase = 'air';
          this.hopAt = this.t;
        }
        break;
      case 'air':
        if (!drive.hop.airborne) {
          this.phase = 'pass';
          this.landAt = this.t;
        }
        return; // no input in the air (specs/hop.md)
      case 'pass':
        if (this.s - car.halfLength > this.tramHead + d.passM) this.phase = 'back';
        break;
      case 'back':
        if (Math.abs(this.offset - d.laneM) < 0.05) {
          this.phase = 'stop';
          this.stopFrom = this.s;
        }
        break;
      case 'stop':
        if (car.speed < 0.3) {
          this.phase = 'done';
          this.doneAt = this.t;
        }
        break;
      case 'done':
        input.handbrake = true; // brake would reverse a standing car
        return;
    }
    // Lane: right lane until the pull-out, the overtaking lane until past the tram, then back.
    const want = this.phase === 'pull' || this.phase === 'pass' ? -d.laneM : d.laneM;
    const step = d.laneShiftMps * dt;
    this.offset += Math.max(-step, Math.min(step, want - this.offset));
    const v = car.speed;
    const target = this.lanePoint(this.s + b.lookaheadM + b.lookaheadPerMps * v, this.offset);
    let e = Math.atan2(target.y - car.y, target.x - car.x) - car.heading;
    while (e > Math.PI) e -= 2 * Math.PI;
    while (e < -Math.PI) e += 2 * Math.PI;
    input.steer = Math.min(1, Math.max(-1, -b.steerGain * e));
    if (this.phase === 'stop') {
      const left = Math.max(0, d.stopM - (this.s - this.stopFrom));
      // At least a light brake: auto-throttle never holds the car at a crawl on the hill.
      input.brake = Math.min(1, Math.max(d.stopMinBrake, (v - Math.sqrt(2 * d.stopMps2 * left)) * b.brakePerMps));
      return;
    }
    const speed = this.phase === 'back' ? d.cruiseMps : d.speedMps;
    input.boost = v < speed;
    input.brake = Math.min(1, Math.max(0, (v - speed) * b.brakePerMps));
  }

  /** Route distances of the queue rear (its last car still ahead) and of the tram head. */
  private scan(): void {
    const r = this.route, ahead = this.s + this.demo.scanM;
    let rear = Infinity, head = -Infinity;
    for (const c of this.queue) {
      const q = r.project(c.x, c.y, this.s - 5, ahead);
      if (q > this.s) rear = Math.min(rear, q - c.halfLength);
    }
    for (const c of this.tram?.cars ?? []) head = Math.max(head, r.project(c.x, c.y, 0, r.length) + c.halfLength);
    this.queueRear = rear;
    if (head > -Infinity) this.tramHead = head;
  }

  /** Route point at s shifted right by off metres (left when negative); y points north. */
  lanePoint(s: number, off: number): { x: number; y: number; dir: number } {
    const p = this.route.at(s);
    return { x: p.x + Math.sin(p.dir) * off, y: p.y - Math.cos(p.dir) * off, dir: p.dir };
  }
}

/** Tram track edge, direction and travel distance closest to route distance s, going the route's way. */
export function placeTram(tracks: TrackGraph, route: RoutePath, s: number): { edge: number; dir: number; s: number } | null {
  const p = route.at(s);
  let best: { edge: number; dir: number; s: number } | null = null, bestD = Infinity;
  for (const e of tracks.edges) {
    for (let i = 0; i + 1 < e.pointCount; i++) {
      const ax = e.pts[2 * i]!, ay = e.pts[2 * i + 1]!, bx = e.pts[2 * i + 2]!, by = e.pts[2 * i + 3]!;
      const dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy;
      if (l2 === 0) continue;
      const u = Math.min(1, Math.max(0, ((p.x - ax) * dx + (p.y - ay) * dy) / l2));
      const dist = Math.hypot(ax + dx * u - p.x, ay + dy * u - p.y);
      // The track going the route's way: forward along from → to on the right-hand track.
      const dir = dx * Math.cos(p.dir) + dy * Math.sin(p.dir) >= 0 ? 1 : -1;
      const right = (p.x - (ax + dx * u)) * -Math.sin(p.dir) + (p.y - (ay + dy * u)) * Math.cos(p.dir);
      if (right < 0 && dist > 0.5) continue; // the track on the left is the other direction
      if (dist < bestD) {
        bestD = dist;
        const along = e.cum[i]! + Math.sqrt(l2) * u;
        best = { edge: e.index, dir, s: dir > 0 ? along : e.length - along };
      }
    }
  }
  return best;
}

/** Road edge, travel direction and travel distance at route distance s (null off the route). */
export function edgeAt(g: RoadGraph, route: RoutePath, s: number): { edge: number; dir: number; s: number } | null {
  if (route.edges.length === 0) return null;
  const first = g.edges[route.edges[0]!]!;
  const x0 = route.pts[0]!, y0 = route.pts[1]!;
  let node = Math.hypot(g.nodeXY[2 * first.from]! - x0, g.nodeXY[2 * first.from + 1]! - y0) < 0.5 ? first.from : first.to;
  let acc = 0;
  for (const ei of route.edges) {
    const e = g.edges[ei]!;
    const forward = e.from === node;
    if (s < acc + e.length) return { edge: ei, dir: forward ? 1 : -1, s: Math.max(0, s - acc) };
    acc += e.length;
    node = forward ? e.to : e.from;
  }
  return null;
}

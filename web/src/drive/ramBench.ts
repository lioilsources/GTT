import type { Tuning } from '../gen/tuning';
import type { ControlInput } from './controls';
import type { DriveWorld } from './driveWorld';
import type { RoutePath } from './route';

/** Bench scene speed (specs/bench.md v4 "Scéna Tank"). */
export const RAM_BENCH_MPS = 25;
/** Measured this long from the first launch. */
export const RAM_BENCH_S = 6;
/** First rank of the block ahead of the start (m along the route), rank and file spacing. */
const FIRST_M = 70;
const RANK_M = 14;
const FILE_M = 5;

/**
 * Tank scene of the benchmark (specs/bench.md v4): the car starts on the NYC route, speeds up to
 * 25 m/s along it and plows into ram.max_flying + 3 standing cars in three files; frames are
 * measured for 6 s from the first launch. Same members as Autopilot for the bench HUD.
 */
export class RamBench {
  s = 0;
  respawns = 0;
  finished = false;
  firstHitAt = -1;
  /** Frames count from the first launch to RAM_BENCH_S after it. */
  measuring = false;
  placed = 0;

  constructor(
    readonly route: RoutePath,
    readonly tuning: Tuning,
  ) {}

  start(drive: DriveWorld): void {
    const p = this.route.at(0);
    drive.spawn(p.x, p.y, p.dir);
    const tr = drive.traffic;
    if (!tr) return;
    tr.reset();
    const n = this.tuning.ram.maxFlying + 3;
    const g = drive.city.graph;
    for (let i = 0; i < n; i++) {
      const rank = Math.floor(i / 3), file = (i % 3) - 1;
      const q = this.route.at(FIRST_M + rank * RANK_M);
      const x = q.x - Math.sin(q.dir) * file * FILE_M, y = q.y + Math.cos(q.dir) * file * FILE_M;
      const hit = g.nearest(x, y, 40, (e) => e.kept && e.length > 1);
      if (!hit) continue;
      const e = hit.edge;
      const c = tr.addCar(e.index, 1, hit.t * e.length, 0) ?? tr.addCar(e.index, -1, (1 - hit.t) * e.length, 0);
      if (!c) continue;
      tr.setPose(c, x, y, q.dir);
      c.blocking = true;
      this.placed++;
    }
  }

  step(drive: DriveWorld, input: ControlInput, _dt: number): void {
    const b = this.tuning.bench, car = drive.car, r = this.route;
    this.s = r.project(car.x, car.y, this.s - b.searchBackM, this.s + b.searchAheadM);
    if (this.firstHitAt < 0 && drive.ram.launches > 0) this.firstHitAt = drive.time;
    this.measuring = this.firstHitAt >= 0 && drive.time - this.firstHitAt < RAM_BENCH_S;
    if (this.firstHitAt >= 0 && !this.measuring) this.finished = true;
    const target = r.at(this.s + b.lookaheadM + b.lookaheadPerMps * car.speed);
    let e = Math.atan2(target.y - car.y, target.x - car.x) - car.heading;
    while (e > Math.PI) e -= 2 * Math.PI;
    while (e < -Math.PI) e += 2 * Math.PI;
    input.reset();
    input.steer = Math.min(1, Math.max(-1, -b.steerGain * e));
    input.boost = car.speed < RAM_BENCH_MPS;
    if (this.finished) input.brake = 1;
  }
}

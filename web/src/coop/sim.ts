import { Prng } from '../rules/prng';
import { headingRad, headingUnits } from './rules';
import { PeerTrack, type InterpTuning, type PoseIn } from './interp';

/**
 * Simulations of Spolu without a server: the interpolation scenario of specs/coop.md v2
 * (scenarios/coop/interp_jitter.json) and the made-up cars of `?coopsim` (bench, kap. 9).
 * Pure: time is passed in, randomness from the shared Prng.
 */

/** One program step of the scenario: from t (s, within the loop) the target speed and turn rate. */
export interface Segment {
  t: number;
  speed_mps: number;
  turn_dps: number;
}

export interface ScenarioInput extends Segment {
  duration_s: number;
  loop_s: number;
  send_hz: number;
  fps: number;
  base_ms: number;
  jitter_ms: number;
  loss: number;
  seed: number;
  accel_mps2: number;
}

/** A car driving a looping program of segments (speed eased by accel, constant turn rate). */
export class ProgramDriver {
  x = 0;
  y = 0;
  h = 0;
  v = 0;
  constructor(private readonly segs: readonly Segment[], private readonly loopS: number, private readonly accel: number) {}

  step(tS: number, dt: number): void {
    const lt = tS % this.loopS;
    let seg = this.segs[0]!;
    for (const s of this.segs) if (s.t <= lt) seg = s;
    const dv = seg.speed_mps - this.v;
    this.v += Math.sign(dv) * Math.min(Math.abs(dv), this.accel * dt);
    if (this.v > 0.1) this.h += ((seg.turn_dps * Math.PI) / 180) * dt;
    this.x += Math.cos(this.h) * this.v * dt;
    this.y += Math.sin(this.h) * this.v * dt;
  }
}

/** Quantises a pose like the wire does (dm, 1024 heading units, cm/s, 16-bit ms). */
export function wirePose(x: number, y: number, h: number, v: number, layer: number, tMs: number): PoseIn {
  return {
    x: Math.round(x * 10) / 10,
    y: Math.round(y * 10) / 10,
    heading: headingRad(headingUnits(h)),
    speed: Math.round(v * 100) / 100,
    layer,
    t: ((Math.round(tMs) % 65536) + 65536) % 65536,
  };
}

export interface ScenarioResult {
  jumps: number;
  jumps_per_min: number;
  mean_error_m: number;
  max_error_m: number;
  frames: number;
  sent: number;
  lost: number;
}

/**
 * Runs the interpolation scenario: the peer sends send_hz poses through a link with base + jitter
 * delay and loss; the receiver samples at fps. A jump is a frame whose drawn step exceeds
 * speed · dt by more than jumpM; the error compares the drawn pose with the true pose at
 * now − base_ms − interp_ms (the delay the renderer aims for).
 */
export function runScenario(inputs: readonly ScenarioInput[], tun: InterpTuning, jumpM: number): ScenarioResult {
  const cfg = inputs[0]!;
  const rng = new Prng(cfg.seed);
  const drv = new ProgramDriver(inputs, cfg.loop_s, cfg.accel_mps2);
  const track = new PeerTrack(tun);
  // Truth at 1 ms steps (sender clock), kept for the error.
  const total = cfg.duration_s * 1000;
  const tx = new Float32Array(total + 1), ty = new Float32Array(total + 1);
  const inflight: Array<{ at: number; p: PoseIn }> = [];
  const sendEvery = 1000 / cfg.send_hz;
  const senderClock = 40_000; // the sender's ms clock starts elsewhere than ours
  let nextSend = 0, sent = 0, lost = 0;
  for (let ms = 0; ms <= total; ms++) {
    tx[ms] = drv.x;
    ty[ms] = drv.y;
    if (ms >= nextSend) {
      nextSend += sendEvery;
      sent++;
      const drop = rng.nextU32() / 2 ** 32 < cfg.loss;
      const delay = cfg.base_ms + (rng.nextU32() / 2 ** 32) * cfg.jitter_ms;
      if (drop) lost++;
      else inflight.push({ at: ms + delay, p: wirePose(drv.x, drv.y, drv.h, drv.v, 0, senderClock + ms) });
    }
    drv.step(ms / 1000, 0.001);
  }
  inflight.sort((a, b) => a.at - b.at);
  const frame = 1000 / cfg.fps;
  let k = 0, jumps = 0, errSum = 0, errMax = 0, frames = 0, px = 0, py = 0, had = false;
  // Errors are measured after the first second (the queue fills).
  for (let now = 0; now <= total; now += frame) {
    while (k < inflight.length && inflight[k]!.at <= now) track.push(inflight[k++]!.p, now);
    track.sample(now, frame / 1000);
    if (!track.visible) {
      had = false;
      continue;
    }
    if (had && Math.hypot(track.x - px, track.y - py) - track.speed * (frame / 1000) > jumpM) jumps++;
    px = track.x;
    py = track.y;
    had = true;
    const tt = Math.round(now - cfg.base_ms - tun.interpMs);
    if (now < 1000 || tt < 0) continue;
    const e = Math.hypot(track.x - tx[tt]!, track.y - ty[tt]!);
    errSum += e;
    errMax = Math.max(errMax, e);
    frames++;
  }
  return {
    jumps,
    jumps_per_min: jumps / (cfg.duration_s / 60),
    mean_error_m: frames ? errSum / frames : 0,
    max_error_m: errMax,
    frames,
    sent,
    lost,
  };
}

/** `?coopsim=N`: N made-up peers circling a centre, each fed through a jittery link. */
export class SimPeers {
  readonly tracks: PeerTrack[] = [];
  private readonly drivers: ProgramDriver[] = [];
  private readonly queue: Array<{ at: number; i: number; p: PoseIn }> = [];
  private readonly rng = new Prng(11);
  private next = 0;
  private last = -1;

  constructor(n: number, cx: number, cy: number, radius: number, tun: InterpTuning, private readonly sendHz: number) {
    for (let i = 0; i < n; i++) {
      // A circle of the given radius at 12–18 m/s: turn rate = v / r.
      const v = 12 + (6 * i) / Math.max(1, n - 1);
      const d = new ProgramDriver([{ t: 0, speed_mps: v, turn_dps: ((v / radius) * 180) / Math.PI }], 1e9, 100);
      const a = (2 * Math.PI * i) / n;
      d.x = cx + Math.cos(a) * radius;
      d.y = cy + Math.sin(a) * radius;
      d.h = a + Math.PI / 2;
      d.v = v;
      this.drivers.push(d);
      this.tracks.push(new PeerTrack(tun));
    }
  }

  /** Advances the made-up cars to local time nowMs and samples their tracks. */
  update(nowMs: number, dt: number): void {
    if (this.last < 0) this.last = nowMs;
    const step = Math.min(nowMs - this.last, 200) / 1000;
    this.last = nowMs;
    for (const d of this.drivers) d.step(0, step);
    if (nowMs >= this.next) {
      this.next = nowMs + 1000 / this.sendHz;
      this.drivers.forEach((d, i) => {
        if (this.rng.nextU32() / 2 ** 32 < 0.05) return;
        this.queue.push({ at: nowMs + 60 + (this.rng.nextU32() / 2 ** 32) * 150, i, p: wirePose(d.x, d.y, d.h, d.v, 0, nowMs) });
      });
    }
    for (let j = this.queue.length - 1; j >= 0; j--) {
      const e = this.queue[j]!;
      if (e.at > nowMs) continue;
      this.tracks[e.i]!.push(e.p, nowMs);
      this.queue.splice(j, 1);
    }
    for (const t of this.tracks) t.sample(nowMs, dt);
  }
}

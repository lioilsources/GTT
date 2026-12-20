import { Matrix } from '@babylonjs/core/Maths/math.vector';
import type { Scene } from '@babylonjs/core/scene';

import type { ParkedCar } from '../cars/parked';
import { paintHex } from '../cars/shape';
import type { RamArc } from '../drive/ramState';
import { lookPaint } from '../garage/looks';
import type { Look } from '../garage/rules';
import { carIdValues } from '../gen/ids';
import type { CarSpec } from '../gen/schema';
import { tokens } from '../gen/tokens';
import type { Tuning } from '../gen/tuning';
import { lightPhase } from '../police/view';
import type { TrafficCar } from '../traffic/traffic';
import { CarShapeView, shapeWorld, type CarMesh, type CarMeshPack, type ShapeCar } from './carShapes';
import type { GhostCar } from './coopView';
import { rgba, type Rgba } from './palette';

/** Where the cars of the 3D views come from; read every frame. */
export interface ShapeSources {
  traffic: readonly TrafficCar[];
  parked: readonly ParkedCar[];
  specs: ReadonlyMap<string, CarSpec>;
  /** Tank arc and fade of a parked car, null when it stands (specs/ram.md). */
  parkedRam(p: ParkedCar): { arc: RamArc; airborne: boolean; fade: number } | null;
  /** `heading` of a vehicle that knows only its pose (specs/traffic.md v10). */
  heightOf(x: number, y: number, layer: number, z: number | null, heading?: number): number;
  peers(): readonly GhostCar[];
}

/** What changes per frame. */
export interface ShapeFrame {
  /** Centre (the player's car) and reach of the near world, metres. */
  x: number;
  y: number;
  reach: number;
  inTunnel: boolean;
  night: boolean;
  sunX: number;
  sunY: number;
  timeS: number;
  parkedLook: ((p: ParkedCar) => Look | null) | null;
  /** The driven car under its world matrix; null in the cockpit. */
  player: { spec: CarSpec; look: Look | null; world: Matrix; hl: number; hw: number; braking: boolean; alpha: number } | null;
}

/** Every car of the 3D views as its shape (specs/cars3d.md "Kreslení"). */
export class CarShapeScene {
  readonly view: CarShapeView;
  private readonly bodies: Rgba[] = tokens.colorTrafficBodies.map((c) => rgba(c));
  private readonly police: Rgba = rgba(tokens.colorPoliceBody);
  private readonly paints = new Map<string, Rgba>();
  private readonly m = Matrix.Identity();
  private readonly tmp = Matrix.Identity();
  private readonly car: ShapeCar;
  /** Cars drawn this frame. */
  count = 0;

  constructor(scene: Scene, readonly pack: CarMeshPack, readonly src: ShapeSources, readonly tuning: Tuning) {
    this.view = new CarShapeView(scene, pack);
    this.car = { mesh: pack.police, hl: 1, hw: 1, paint: this.police, detail: true, braking: false, night: false, lamp: -1, alpha: 1 };
  }

  /** Height of car [id] in metres, for the pivot of the hop's roll. */
  heightOf(id: string): number {
    return (this.pack.cars[id]?.h ?? 2000) / 1000;
  }

  private hexPaint(hex: string): Rgba {
    let c = this.paints.get(hex);
    if (!c) this.paints.set(hex, (c = rgba(hex)));
    return c;
  }

  private put(mesh: CarMesh, x: number, y: number, h: number, heading: number, hl: number, hw: number, paint: Rgba, arc: RamArc | null,
    f: ShapeFrame, braking: boolean, lamp: number, alpha: number, night = f.night): void {
    const dx = x - f.x, dy = y - f.y, d = this.tuning.cars.shape.detailM, c = this.car;
    shapeWorld(this.m, this.tmp, x, h, y, heading, arc, hl, hw, mesh.h / 1000);
    c.mesh = mesh;
    c.hl = hl;
    c.hw = hw;
    c.paint = paint;
    c.detail = dx * dx + dy * dy < d * d;
    c.braking = braking;
    c.night = night;
    c.lamp = lamp;
    c.alpha = alpha;
    this.view.add(c, this.m);
    this.count++;
  }

  update(f: ShapeFrame): void {
    const { src, pack, tuning: t } = this, scale = t.carScale / 2;
    this.view.begin(f.sunX, f.sunY);
    this.count = 0;
    const near = (x: number, y: number, r: number): boolean => Math.hypot(x - f.x, y - f.y) <= f.reach + r;
    for (const c of src.traffic) {
      if (c.layer < 0 !== f.inTunnel || !near(c.x, c.y, c.halfLength + c.halfWidth)) continue;
      const mesh = c.police ? pack.police : pack.traffic[c.colour % pack.traffic.length]!;
      const paint = c.police ? this.police : this.bodies[c.colour % this.bodies.length]!;
      this.put(mesh, c.x, c.y, src.heightOf(c.x, c.y, c.layer, c.z), c.heading, c.halfLength, c.halfWidth, paint, c.ram.airborne ? c.ram.arc : null,
        f, c.braking || c.hitTimer > 0, c.police ? lightPhase(c.pursuing || c.blocking, f.timeS, t.police.lightBlinkS) : -1, c.ram.fade);
    }
    if (!f.inTunnel) {
      for (const p of src.parked) {
        const mesh = pack.cars[p.carId], s = src.specs.get(p.carId);
        if (!mesh || !s || p.hl === undefined || p.hw === undefined || !near(p.x, p.y, p.hl + p.hw)) continue;
        const ram = src.parkedRam(p), look = f.parkedLook?.(p) ?? null;
        this.put(mesh, p.x, p.y, src.heightOf(p.x, p.y, 0, null), p.heading, p.hl, p.hw, this.hexPaint(look ? lookPaint(s, look) : paintHex(s.paint)),
          ram?.airborne ? ram.arc : null, f, false, -1, ram?.fade ?? 1, false);
      }
    }
    for (const g of src.peers()) {
      if (g.layer < 0 !== f.inTunnel || !near(g.x, g.y, 10)) continue;
      const id = carIdValues[g.car] ?? '', s = src.specs.get(id), mesh = pack.cars[id];
      const paint = s ? lookPaint(s, { paint: g.paint, wheels: g.wheels, decal: g.decal }) : '#9A9AA0';
      const hl = (s?.length_m ?? t.traffic.carLengthM) * scale, hw = (s?.width_m ?? t.traffic.carWidthM) * scale;
      this.put(mesh ?? pack.traffic[0]!, g.x, g.y, src.heightOf(g.x, g.y, g.layer, null, g.heading), g.heading, hl, hw, this.hexPaint(paint), null, f, g.braking, -1, g.alpha);
    }
    const p = f.player, mesh = p ? pack.cars[p.spec.id] : undefined;
    if (p && mesh) {
      this.count++;
      this.view.add({ mesh, hl: p.hl, hw: p.hw, paint: this.hexPaint(lookPaint(p.spec, p.look)), detail: true, braking: p.braking, night: f.night, lamp: -1, alpha: p.alpha }, p.world);
    }
    this.view.flush();
  }

  /** Nothing is drawn (the views from above). */
  clear(): void {
    this.view.begin(0, 0);
    this.view.flush();
    this.count = 0;
  }
}

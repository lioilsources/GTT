import { Matrix } from '@babylonjs/core/Maths/math.vector';

import type { TuningRam } from '../gen/tuning';
import type { RamArc } from '../drive/ramState';

/**
 * World matrix of a flung car (specs/ram.md "Podívaná", P2): heading, then pitch about the
 * cross axis and roll about the long axis, lifted by the arc height (plus what the tilt needs not
 * to sink into the ground) and grown by 1 + z · scale_per_m. Babylon: x east, y up, z north.
 */
export function ramWorld(out: Matrix, tmp: Matrix, x: number, h: number, y: number, heading: number, arc: RamArc | null, hl: number, hw: number, r: TuningRam): void {
  if (arc === null || (arc.z === 0 && arc.roll === 0 && arc.pitch === 0)) {
    Matrix.RotationYToRef(-heading, out);
    out.setTranslationFromFloats(x, h, y);
    return;
  }
  const s = 1 + arc.z * r.scalePerM;
  Matrix.ScalingToRef(s, s, s, out);
  Matrix.RotationXToRef(arc.roll, tmp);
  out.multiplyToRef(tmp, out);
  Matrix.RotationZToRef(arc.pitch, tmp);
  out.multiplyToRef(tmp, out);
  Matrix.RotationYToRef(-heading, tmp);
  out.multiplyToRef(tmp, out);
  const lift = s * (hw * Math.abs(Math.sin(arc.roll)) + hl * Math.abs(Math.sin(arc.pitch)));
  out.setTranslationFromFloats(x, h + arc.z + lift, y);
}

/** Ground shadow of a flung car: shifted by z · shadow_per_m towards (+1, −1)/√2 and shrunk. */
export function ramShadow(out: Matrix, tmp: Matrix, x: number, h: number, y: number, heading: number, arc: RamArc | null, r: TuningRam): void {
  if (arc === null || arc.z === 0) {
    Matrix.RotationYToRef(-heading, out);
    out.setTranslationFromFloats(x, h, y);
    return;
  }
  const k = 1 / (1 + arc.z * r.scalePerM);
  Matrix.ScalingToRef(k, 1, k, out);
  Matrix.RotationYToRef(-heading, tmp);
  out.multiplyToRef(tmp, out);
  const o = (arc.z * r.shadowPerM) / Math.SQRT2;
  out.setTranslationFromFloats(x + o, h, y - o);
}

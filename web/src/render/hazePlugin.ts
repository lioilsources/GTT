import type { AbstractEngine } from '@babylonjs/core/Engines/abstractEngine';
import { MaterialPluginBase } from '@babylonjs/core/Materials/materialPluginBase';
import { RegisterMaterialPlugin } from '@babylonjs/core/Materials/materialPluginManager';
import type { Material } from '@babylonjs/core/Materials/material';
import { StandardMaterial } from '@babylonjs/core/Materials/standardMaterial';
import type { UniformBuffer } from '@babylonjs/core/Materials/uniformBuffer';
import type { SubMesh } from '@babylonjs/core/Meshes/subMesh';
import type { Scene } from '@babylonjs/core/scene';

/**
 * City haze over the near world (specs/citylook.md "Obloha a opar"): every standard material of the
 * world scene mixes the haze colour in by the squared ramp of the distance from the eye, as the far
 * ring and the water do in their own shaders. Always compiled in; start.w = 0 (from above, at night,
 * a city without air) only skips it. Materials with fogEnabled = false (far scenery) never get it.
 */
export interface HazeState {
  on: boolean;
  eye: [number, number, number];
  start: number;
  end: number;
  color: [number, number, number];
}

const GLSL_DEFS = `
uniform vec4 hazeEye;
uniform vec4 hazeColor;
`;
const GLSL_MAIN = `
if (hazeEye.w > 0.0) {
  float hazeF = clamp((distance(vPositionW, hazeEye.xyz) - hazeEye.w) / max(hazeColor.w - hazeEye.w, 1.0), 0.0, 1.0);
  color.rgb = mix(color.rgb, hazeColor.rgb, hazeF * hazeF);
}
`;
const WGSL_DEFS = `
uniform hazeEye: vec4f;
uniform hazeColor: vec4f;
`;
const WGSL_MAIN = `
if (uniforms.hazeEye.w > 0.0) {
  let hazeF = clamp((distance(fragmentInputs.vPositionW, uniforms.hazeEye.xyz) - uniforms.hazeEye.w) / max(uniforms.hazeColor.w - uniforms.hazeEye.w, 1.0), 0.0, 1.0);
  color = vec4f(mix(color.rgb, uniforms.hazeColor.rgb, hazeF * hazeF), color.a);
}
`;

export class HazePlugin extends MaterialPluginBase {
  constructor(material: Material, readonly state: HazeState) {
    // After the surface textures (210): the haze lies over the finished colour.
    super(material, 'CityHaze', 220, undefined, true, false);
    this.registerForExtraEvents = true;
    this._enable(true);
  }

  override getClassName(): string {
    return 'HazePlugin';
  }

  override isCompatible(): boolean {
    return true;
  }

  override getUniforms(): { externalUniforms: string[] } {
    return { externalUniforms: ['hazeEye', 'hazeColor'] };
  }

  override hardBindForSubMesh(_u: UniformBuffer, _s: Scene, _e: AbstractEngine, subMesh: SubMesh): void {
    const fx = subMesh.effect;
    if (!fx) return;
    const s = this.state, on = s.on && this._material.fogEnabled;
    fx.setFloat4('hazeEye', s.eye[0], s.eye[1], s.eye[2], on ? Math.max(s.start, 0.01) : 0);
    fx.setFloat4('hazeColor', s.color[0], s.color[1], s.color[2], s.end);
  }

  override getCustomCode(shaderType: string, shaderLanguage?: number): { [pointName: string]: string } | null {
    if (shaderType !== 'fragment') return null;
    return shaderLanguage === 1
      ? { CUSTOM_FRAGMENT_DEFINITIONS: WGSL_DEFS, CUSTOM_FRAGMENT_BEFORE_FOG: WGSL_MAIN }
      : { CUSTOM_FRAGMENT_DEFINITIONS: GLSL_DEFS, CUSTOM_FRAGMENT_BEFORE_FOG: GLSL_MAIN };
  }
}

const states = new WeakMap<Scene, HazeState>();

/** The haze of [scene]: every StandardMaterial created in it from now on follows the returned state. */
export function sceneHaze(scene: Scene): HazeState {
  let s = states.get(scene);
  if (!s) {
    s = { on: false, eye: [0, 0, 0], start: 0, end: 1, color: [1, 1, 1] };
    states.set(scene, s);
    RegisterMaterialPlugin('CityHaze', (m) => {
      const st = states.get(m.getScene());
      return st && m instanceof StandardMaterial ? new HazePlugin(m, st) : null;
    });
  }
  return s;
}

import type { AbstractEngine } from '@babylonjs/core/Engines/abstractEngine';
import { Constants } from '@babylonjs/core/Engines/constants';
import { MaterialPluginBase } from '@babylonjs/core/Materials/materialPluginBase';
import type { Material } from '@babylonjs/core/Materials/material';
import type { MaterialDefines } from '@babylonjs/core/Materials/materialDefines';
import { RawTexture } from '@babylonjs/core/Materials/Textures/rawTexture';
import { Texture } from '@babylonjs/core/Materials/Textures/texture';
import type { UniformBuffer } from '@babylonjs/core/Materials/uniformBuffer';
import type { AbstractMesh } from '@babylonjs/core/Meshes/abstractMesh';
import type { SubMesh } from '@babylonjs/core/Meshes/subMesh';
import type { Scene } from '@babylonjs/core/scene';

import { packSurfaceMaps, SURFACE_ATTRIBUTE, type SurfaceUniforms } from './surface';

/**
 * Surface textures (specs/style.md v3 "Textury povrchů") on the existing road, bridge and
 * building draws: one sample of the packed detail map (R road, G sidewalk, B roof) at the
 * fragment's world x / y (Babylon x / z) over the kind's tile, with analytic gradients (the
 * world position's derivatives, so the kind edge between sidewalk and road picks no wrong mip),
 * then colour × (1 − k × (1 − d)) before fog. Only meshes carrying the surfKind attribute get the
 * code (define SURFACE_TEX); every other mesh of these materials compiles exactly as before.
 */

export interface SurfaceState {
  u: SurfaceUniforms;
  /** The packed map; a white 1 × 1 until it is loaded (k is 0 then). */
  map: Texture;
}

const GLSL_V_DEFS = `
#ifdef SURFACE_TEX
attribute float surfKind;
varying float vSurfKind;
#endif
`;
const GLSL_V_MAIN = `
#ifdef SURFACE_TEX
vSurfKind = surfKind;
#endif
`;
const GLSL_F_DEFS = `
uniform vec4 surfK;
uniform vec4 surfTile;
uniform vec4 surfEye;
uniform vec4 surfFade;
uniform sampler2D surfaceMapSampler;
#ifdef SURFACE_TEX
varying float vSurfKind;
#endif
`;
const GLSL_F_MAIN = `
#ifdef SURFACE_TEX
{
  vec2 surfP = vPositionW.xz;
  vec2 surfDx = dFdx(surfP), surfDy = dFdy(surfP);
  float surfKd = vSurfKind;
  float surfKk = surfKd < 0.5 ? 0.0 : surfKd < 1.5 ? surfK.x : surfKd < 2.5 ? surfK.y : surfK.z;
  if (surfKk > 0.0) {
    float surfInv = surfKd < 1.5 ? surfTile.x : surfKd < 2.5 ? surfTile.y : surfTile.z;
    vec3 surfS = textureGrad(surfaceMapSampler, surfP * surfInv, surfDx * surfInv, surfDy * surfInv).rgb;
    float surfD = surfKd < 1.5 ? surfS.r : surfKd < 2.5 ? surfS.g : surfS.b;
    if (surfEye.w > 0.5) surfKk *= 1.0 - smoothstep(surfFade.x, surfFade.y, distance(vPositionW, surfEye.xyz));
    color.rgb *= 1.0 - surfKk * (1.0 - surfD);
  }
}
#endif
`;

const WGSL_V_DEFS = `
#ifdef SURFACE_TEX
attribute surfKind: f32;
varying vSurfKind: f32;
#endif
`;
const WGSL_V_MAIN = `
#ifdef SURFACE_TEX
vertexOutputs.vSurfKind = vertexInputs.surfKind;
#endif
`;
const WGSL_F_DEFS = `
uniform surfK: vec4f;
uniform surfTile: vec4f;
uniform surfEye: vec4f;
uniform surfFade: vec4f;
var surfaceMapSamplerSampler: sampler;
var surfaceMapSampler: texture_2d<f32>;
#ifdef SURFACE_TEX
varying vSurfKind: f32;
#endif
`;
const WGSL_F_MAIN = `
#ifdef SURFACE_TEX
{
  let surfP = fragmentInputs.vPositionW.xz;
  let surfDx = dpdx(surfP);
  let surfDy = dpdy(surfP);
  let surfKd = fragmentInputs.vSurfKind;
  var surfKk = select(select(select(uniforms.surfK.z, uniforms.surfK.y, surfKd < 2.5), uniforms.surfK.x, surfKd < 1.5), 0.0, surfKd < 0.5);
  if (surfKk > 0.0) {
    let surfInv = select(select(uniforms.surfTile.z, uniforms.surfTile.y, surfKd < 2.5), uniforms.surfTile.x, surfKd < 1.5);
    let surfS = textureSampleGrad(surfaceMapSampler, surfaceMapSamplerSampler, surfP * surfInv, surfDx * surfInv, surfDy * surfInv).rgb;
    let surfD = select(select(surfS.b, surfS.g, surfKd < 2.5), surfS.r, surfKd < 1.5);
    if (uniforms.surfEye.w > 0.5) { surfKk *= 1.0 - smoothstep(uniforms.surfFade.x, uniforms.surfFade.y, distance(fragmentInputs.vPositionW, uniforms.surfEye.xyz)); }
    color = vec4f(color.rgb * (1.0 - surfKk * (1.0 - surfD)), color.a);
  }
}
#endif
`;

export class SurfacePlugin extends MaterialPluginBase {
  constructor(material: Material, readonly state: SurfaceState) {
    super(material, 'SurfaceTextures', 210, { SURFACE_TEX: false }, true, false);
    this.registerForExtraEvents = true;
    this._enable(true);
  }

  override getClassName(): string {
    return 'SurfacePlugin';
  }

  override isCompatible(): boolean {
    return true;
  }

  override prepareDefines(defines: MaterialDefines, _scene: Scene, mesh: AbstractMesh): void {
    defines['SURFACE_TEX'] = mesh.isVerticesDataPresent(SURFACE_ATTRIBUTE);
  }

  override getAttributes(attributes: string[], _scene: Scene, mesh: AbstractMesh): void {
    if (mesh.isVerticesDataPresent(SURFACE_ATTRIBUTE)) attributes.push(SURFACE_ATTRIBUTE);
  }

  override getSamplers(samplers: string[]): void {
    samplers.push('surfaceMapSampler');
  }

  override getUniforms(): { externalUniforms: string[] } {
    return { externalUniforms: ['surfK', 'surfTile', 'surfEye', 'surfFade'] };
  }

  override hardBindForSubMesh(_u: UniformBuffer, _s: Scene, _e: AbstractEngine, subMesh: SubMesh): void {
    const fx = subMesh.effect;
    if (!fx) return;
    const u = this.state.u;
    fx.setFloat4('surfK', u.k[0], u.k[1], u.k[2], 0);
    fx.setFloat4('surfTile', u.invTile[0], u.invTile[1], u.invTile[2], 0);
    fx.setFloat4('surfEye', u.eye[0], u.eye[1], u.eye[2], u.eye[3]);
    fx.setFloat4('surfFade', u.fade[0], u.fade[1], 0, 0);
    fx.setTexture('surfaceMapSampler', this.state.map);
  }

  override getCustomCode(shaderType: string, shaderLanguage?: number): { [pointName: string]: string } | null {
    const wgsl = shaderLanguage === 1;
    if (shaderType === 'vertex') {
      return wgsl
        ? { CUSTOM_VERTEX_DEFINITIONS: WGSL_V_DEFS, CUSTOM_VERTEX_MAIN_END: WGSL_V_MAIN }
        : { CUSTOM_VERTEX_DEFINITIONS: GLSL_V_DEFS, CUSTOM_VERTEX_MAIN_END: GLSL_V_MAIN };
    }
    return wgsl
      ? { CUSTOM_FRAGMENT_DEFINITIONS: WGSL_F_DEFS, CUSTOM_FRAGMENT_BEFORE_FOG: WGSL_F_MAIN }
      : { CUSTOM_FRAGMENT_DEFINITIONS: GLSL_F_DEFS, CUSTOM_FRAGMENT_BEFORE_FOG: GLSL_F_MAIN };
  }
}

/** A white 1 × 1 map (d = 1): bound until the real one is loaded. */
export function whiteSurfaceMap(scene: Scene): Texture {
  return RawTexture.CreateRGBATexture(new Uint8Array([255, 255, 255, 255]), 1, 1, scene, false, false, Constants.TEXTURE_NEAREST_SAMPLINGMODE);
}

/** Decodes one PNG to `size`² RGBA pixels; null when it does not load. */
async function mapPixels(url: string, size: number): Promise<Uint8ClampedArray | null> {
  try {
    const res = await fetch(url);
    if (!res.ok) return null;
    const bmp = await createImageBitmap(await res.blob(), {
      resizeWidth: size, resizeHeight: size, resizeQuality: 'high', premultiplyAlpha: 'none', colorSpaceConversion: 'none',
    });
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = size;
    const ctx = canvas.getContext('2d', { willReadFrequently: true });
    if (!ctx) return null;
    ctx.drawImage(bmp, 0, 0, size, size);
    bmp.close();
    return ctx.getImageData(0, 0, size, size).data;
  } catch {
    return null;
  }
}

/**
 * Loads the maps (urls per kind, null = missing) into one packed RGBA texture of `size`² with
 * mipmaps, trilinear filtering and repeat. Returns the texture and which maps loaded, or null
 * when none did.
 */
export async function loadSurfaceMap(scene: Scene, urls: readonly (string | null)[], size: number): Promise<{ map: Texture; loaded: boolean[] } | null> {
  const px = await Promise.all(urls.map((u) => (u ? mapPixels(u, size) : Promise.resolve(null))));
  const loaded = px.map((p) => p !== null);
  if (!loaded.some(Boolean)) return null;
  const tex = new RawTexture(packSurfaceMaps(px, size), size, size, Constants.TEXTUREFORMAT_RGBA, scene, true, false, Constants.TEXTURE_TRILINEAR_SAMPLINGMODE);
  tex.wrapU = Texture.WRAP_ADDRESSMODE;
  tex.wrapV = Texture.WRAP_ADDRESSMODE;
  tex.anisotropicFilteringLevel = 4;
  tex.name = 'surface-detail';
  return { map: tex, loaded };
}

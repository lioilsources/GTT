import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { parse } from 'yaml';
import { describe, expect, it } from 'vitest';

import { messages } from '../src/gen/i18n';
import { Tuning } from '../src/gen/tuning';
import {
  CAMERA_KEY, CAMERA_MODES, cameraGlyph, cameraLabelKey, chaseFov, cockpitFov, cockpitShift, cockpitPose, isPerspective, nextCameraMode, readCameraMode, writeCameraMode, type CameraMode,
} from '../src/render/chase';
import { CameraRig } from '../src/render/worldView';

const tuning = Tuning.fromJson(parse(readFileSync(join(__dirname, '..', '..', 'content', 'tuning.yaml'), 'utf8')));

describe('camera views (specs/camera.md)', () => {
  it('cycles topdown → high → chase → cockpit → topdown', () => {
    expect([...CAMERA_MODES]).toEqual(['topdown', 'high', 'chase', 'cockpit']);
    let m: CameraMode = CAMERA_MODES[0];
    const seen: string[] = [];
    for (let i = 0; i < 4; i++) seen.push((m = nextCameraMode(m)));
    expect(seen).toEqual(['high', 'chase', 'cockpit', 'topdown']);
    expect(CAMERA_MODES.filter(isPerspective)).toEqual(['chase', 'cockpit']);
  });

  it('every view has a name in i18n and its own glyph', () => {
    for (const m of CAMERA_MODES) {
      const k = cameraLabelKey(m);
      expect(messages.cs[k]).toBeTruthy();
      expect(messages.en[k]).toBeTruthy();
    }
    expect(new Set(CAMERA_MODES.map(cameraGlyph)).size).toBe(4);
  });

  it('remembers every view; unknown values and ?camera= as before', () => {
    const data = new Map<string, string>();
    const s = { getItem: (k: string) => data.get(k) ?? null, setItem: (k: string, v: string) => void data.set(k, v) };
    for (const m of CAMERA_MODES) {
      writeCameraMode(m, s);
      expect(data.get(CAMERA_KEY)).toBe(m);
      expect(readCameraMode(null, s)).toBe(m);
    }
    expect(readCameraMode('cockpit', null)).toBe('cockpit');
    expect(readCameraMode('high', null)).toBe('high');
    data.set(CAMERA_KEY, 'drone');
    expect(readCameraMode(null, s)).toBe('topdown');
  });

  it('high: the top-down view width × view_scale, gliding there at zoom_follow_rate', () => {
    const k = tuning.camera.high.viewScale;
    expect(k).toBeGreaterThan(1.5);
    const rig = new CameraRig();
    rig.snap(0, 0, 0, tuning);
    expect(rig.viewWidth).toBeCloseTo(tuning.viewWidthM.slow);
    rig.high = true;
    rig.follow(0, 0, 0, 0, 1 / 60, tuning, false);
    // One frame: only a step of the glide, no jump.
    expect(rig.viewWidth).toBeGreaterThan(tuning.viewWidthM.slow);
    expect(rig.viewWidth).toBeLessThan(tuning.viewWidthM.slow * 1.1);
    for (let i = 0; i < 600; i++) rig.follow(0, 0, 0, 0, 1 / 60, tuning, false);
    expect(rig.viewWidth).toBeCloseTo(tuning.viewWidthM.slow * k, 1);
    rig.snap(0, 0, 0, tuning);
    expect(rig.viewWidth).toBeCloseTo(tuning.viewWidthM.slow * k);
    // The widest view stays inside the streaming window (3 chunks ahead, 1 to the sides).
    const vw = tuning.viewWidthM.fast * k, vh = (vw * 915) / 412;
    expect(vw / 2).toBeLessThan(tuning.chunkM * tuning.streaming.side);
    expect(vh * tuning.carAnchor.y).toBeLessThan(tuning.chunkM * tuning.streaming.ahead);
    expect(vh * (1 - tuning.carAnchor.y)).toBeLessThan(tuning.chunkM * tuning.streaming.behind);
  });

  it('cockpit: eye forward_m ahead at eye_height_m over the car, looking level (v3)', () => {
    const c = tuning.camera.cockpit;
    const p = cockpitPose(100, 50, 7, Math.PI / 2, c);
    expect(p.eye.x).toBeCloseTo(100);
    expect(p.eye.y).toBeCloseTo(50 + c.forwardM);
    expect(p.eye.z).toBeCloseTo(7 + c.eyeHeightM);
    expect(p.target.x).toBeCloseTo(100);
    expect(p.target.y).toBeGreaterThan(p.eye.y + 50);
    expect(p.target.z).toBeCloseTo(p.eye.z);
    // Near plane well inside the car's half width: the eye never shows a building's inside.
    expect(c.nearM).toBeLessThan(0.8);
    expect(c.nearM).toBeGreaterThan(0.05);
    // Horizontal fov: fov_deg in portrait, fov_landscape_deg in landscape.
    expect(cockpitFov(c, 400, 800)).toBeCloseTo((c.fovDeg * Math.PI) / 180);
    expect(cockpitFov(c, 800, 400)).toBeCloseTo((c.fovLandscapeDeg * Math.PI) / 180);
  });

  it('cockpit: the level horizon sits at horizon_frac from the top, street and sky above it (v3)', () => {
    const c = tuning.camera.cockpit;
    // Clip y of a point on the view axis is the shift; screen y from the top = (1 − ndc) / 2.
    const fromTop = (1 - cockpitShift(c)) / 2;
    expect(fromTop).toBeCloseTo(c.horizonFrac);
    expect(c.horizonFrac).toBeGreaterThan(0.5);
    // Landscape 16:9: the bottom edge sees the road at least 2.5 m ahead of the eye (v2: ~1 m).
    const tanX = Math.tan(cockpitFov(c, 1920, 1080) / 2), tanY = (tanX * 1080) / 1920;
    const below = (1 + cockpitShift(c)) * tanY;
    expect(c.eyeHeightM / below).toBeGreaterThan(2.5);
  });

  it('3D views: the visible radius is the near world reach', () => {
    const rig = new CameraRig();
    rig.snap(0, 0, 0, tuning);
    rig.project = () => ({ x: 0, y: 0 });
    rig.nearM = tuning.camera.cockpit.nearWorldM;
    expect(rig.visibleRadius(400, 800, tuning)).toBe(tuning.camera.cockpit.nearWorldM);
  });
});

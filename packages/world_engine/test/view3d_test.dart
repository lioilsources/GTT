import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/world_engine.dart';

// specs/camera.md v3 "Klient F (3D)", specs/terrain.md "Upřesnění T2": the pure part of the 3D
// views of client F (poses, projection, fog, occluder test, mesh building). The GPU part needs a
// device with Flutter GPU and is checked by running the app.

Tuning loadTuning() => Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

void main() {
  final t = loadTuning();

  test('chase pose: behind the car, above z_ref, aiming ahead; a hill behind lifts the eye', () {
    final c = chaseView(t.camera.chase, 400, 800);
    final p = chasePose(100, 200, 10, math.pi / 2, c);
    expect(p.eye.x, closeTo(100, 1e-9));
    expect(p.eye.y, closeTo(200 - c.distanceM, 1e-9));
    expect(p.eye.z, closeTo(10 + c.heightM, 1e-9));
    expect(p.target.y, closeTo(200 + c.lookAheadM, 1e-9));
    expect(p.target.z, 10);
    final hill = chasePose(100, 200, 10, math.pi / 2, c, groundAt: (_, _) => 60);
    expect(hill.eye.z, 60 + eyeClearanceM);
    final zoomed = chasePose(100, 200, 10, math.pi / 2, c, zoom: 1.15);
    expect(zoomed.eye.z, closeTo(10 + c.heightM * 1.15, 1e-9));
  });

  test('chase in landscape (v5): the horizon in the upper third, the car below the centre', () {
    final c = t.camera.chase;
    expect(chaseView(c, 393, 852).distanceM, c.distanceM);
    final l = chaseView(c, 852, 393);
    expect(l.distanceM, c.distanceLandscapeM);
    final p = chasePose(0, 0, 0, math.pi / 2, l);
    final v = View3(p, 852, 393, l.fovDeg);
    // A far point at eye height is on the horizon.
    expect(v.toScreen(0, 1e6, p.eye.z)!.$2 / 393, inInclusiveRange(0.25, 0.35));
    expect(v.toScreen(0, 0, 0)!.$2 / 393, inInclusiveRange(0.7, 0.85));
  });

  test('cockpit pose: eye ahead of the centre at eye height, looking level (v3)', () {
    final c = t.camera.cockpit;
    final p = cockpitPose(0, 0, 5, 0, c);
    expect(p.eye.x, closeTo(c.forwardM, 1e-9));
    expect(p.eye.z, closeTo(5 + c.eyeHeightM, 1e-9));
    expect(p.target.z, closeTo(p.eye.z, 1e-9));
    expect(p.target.x, greaterThan(p.eye.x + 50));
  });

  test('cockpit projection: the horizon at horizon_frac from the top, horizontal fov (v3)', () {
    final c = t.camera.cockpit;
    for (final (w, h) in [(400.0, 800.0), (1920.0, 1080.0)]) {
      final p = cockpitPose(0, 0, 0, math.pi / 2, c);
      final v = View3(p, w, h, cockpitFovDeg(c, w, h), near: c.nearM, horizontalFov: true, shift: cockpitShift(c));
      // A far point at eye height is on the horizon.
      final far = v.toScreen(0, 5000, p.eye.z)!;
      expect(far.$1, closeTo(w / 2, 1e-6));
      expect(far.$2 / h, closeTo(c.horizonFrac, 1e-6));
      // The fov is horizontal in both orientations.
      final fov = cockpitFovDeg(c, w, h);
      final edge = v.toScreen(math.tan(fov * math.pi / 360) * 100, p.eye.y + 100, p.eye.z)!;
      expect(edge.$1, closeTo(w, 1e-6));
    }
    expect(cockpitFovDeg(c, 400, 800), c.fovDeg);
    expect(cockpitFovDeg(c, 800, 400), c.fovLandscapeDeg);
  });

  test('projection: the target is the screen centre, ahead is up, behind the eye is null', () {
    final c = chaseView(t.camera.chase, 400, 800);
    final p = chasePose(0, 0, 0, math.pi / 2, c);
    final v = View3(p, 400, 800, c.fovDeg);
    final centre = v.toScreen(p.target.x, p.target.y, p.target.z)!;
    expect(centre.$1, closeTo(200, 1e-6));
    expect(centre.$2, closeTo(400, 1e-6));
    // The car (look_ahead_m behind the target) is below the centre.
    expect(v.toScreen(0, 0, 0)!.$2, greaterThan(400));
    // East of the car is right on screen (heading north).
    expect(v.toScreen(10, 0, 0)!.$1, greaterThan(200));
    // Farther ahead is higher on screen.
    expect(v.toScreen(0, 200, 0)!.$2, lessThan(centre.$2));
    expect(v.toScreen(0, -200, 0), isNull);
    // fov_deg holds for the shorter side (portrait: horizontal): a point at the edge of the fov.
    final d = math.sqrt(math.pow(p.target.y - p.eye.y, 2) + math.pow(p.target.z - p.eye.z, 2));
    final half = math.tan(c.fovDeg * math.pi / 360) * d;
    expect(v.toScreen(half, p.target.y, p.target.z)!.$1, closeTo(400, 1e-6));
  });

  test('clip depth runs 0 at the near plane to 1 at the far plane', () {
    final c = chaseView(t.camera.chase, 400, 800);
    final p = chasePose(0, 0, 0, 0, c);
    final v = View3(p, 400, 800, c.fovDeg, near: 2, far: 1000);
    double zOf(double dist) {
      final x = p.eye.x + v.forwardX * dist, y = p.eye.y + v.forwardY * dist, z = p.eye.z + v.forwardZ * dist;
      final m = v.m;
      final cz = m[2] * x + m[6] * y + m[10] * z + m[14];
      final w = m[3] * x + m[7] * y + m[11] * z + m[15];
      return cz / w;
    }

    expect(zOf(2), closeTo(0, 1e-9));
    expect(zOf(1000), closeTo(1, 1e-9));
  });

  test('fog: none to 500 m, squared ramp to full at 1.5 km', () {
    expect(fogFactor(400), 0);
    expect(fogFactor(1000), closeTo(0.25, 1e-12));
    expect(fogFactor(2000), 1);
  });

  test('occluder: between the eye and the car, within 6 m of the segment and above half the car', () {
    const eye = P3(0, -55, 40), car = P3(0, 0, 1);
    expect(occludes(eye, car, const P3(0, -20, 17)), isTrue);
    expect(occludes(eye, car, const P3(10, -20, 17)), isFalse);
    expect(occludes(eye, car, const P3(0, 10, 0)), isFalse);
    expect(occludes(eye, car, const P3(0, -1, 0)), isFalse);
  });

  test('box mesh: 5 faces of 4 vertices, the top at z + h', () {
    final m = Mesh3()..box(0, 0, 2, 0, 2, 1, 1.5, const ui.Color(0xFF808080));
    expect(m.vertexCount, 20);
    expect(m.indexCount, 30);
    final v = m.vertices;
    var top = -1e9;
    for (var i = 0; i < m.vertexCount; i++) {
      top = math.max(top, v[i * Mesh3.stride + 2]);
    }
    expect(top, 3.5);
  });

  test('buildings: walls from the foot to base_z + the displayed height, roofs on top', () {
    final b = BuildingData(
      xy: Float32List.fromList([0, 0, 10, 0, 10, 10, 0, 10]),
      ringEnds: Int32List.fromList([4]),
      roof: Uint16List.fromList([0, 1, 2, 0, 2, 3]),
      height: 20,
      minHeight: 0,
      landmark: 0,
      collide: true,
      seed: 7,
      cx: 5,
      cy: 5,
      radius: 7.1,
      wallU: Float32List(4),
      baseZ: 3,
    );
    final m = Mesh3();
    addBuildings(m, [b], Palette.day, t, t.camera.topdown.heightM);
    expect(m.indexCount, 4 * 6 + 6);
    final v = m.vertices;
    var top = -1e9, bottom = 1e9;
    for (var i = 0; i < m.vertexCount; i++) {
      top = math.max(top, v[i * Mesh3.stride + 2]);
      bottom = math.min(bottom, v[i * Mesh3.stride + 2]);
    }
    expect(top, closeTo(3 + displayHeight(20, t, t.camera.topdown.heightM), 1e-4));
    expect(bottom, lessThan(3));
  });

  test('camera rig: projects through the 3D view; far or behind points go off screen ahead/behind', () {
    final rig = CameraRig()..snap(0, 0, math.pi / 2, t);
    const size = ui.Size(400, 800);
    final p = chasePose(0, 0, 0, math.pi / 2, chaseView(t.camera.chase, 400, 800));
    rig.view3 = View3(p, size.width, size.height, t.camera.chase.fovDeg);
    final near = rig.toScreen(0, 50, size, t);
    expect(near.dx, closeTo(200, 1e-6));
    expect(near.dy, inInclusiveRange(0, 800));
    final far = rig.toScreen(0, 900, size, t);
    expect(far.dy, lessThan(-1000));
    final behind = rig.toScreen(0, -200, size, t);
    expect(behind.dy, greaterThan(1000));
    expect(rig.visibleRadius(size, t), chaseNearM);
    rig.view3 = null;
    expect(rig.visibleRadius(size, t), isNot(chaseNearM));
  });

  test('far ring tile: shaded terrain grid, a block mass from base_z to its displayed height', () {
    final l = pb.Lod(
      x: 0,
      y: 0,
      masses: [
        pb.LodMass(
          kind: pb.LodKind.LOD_BLOCK,
          rings: [0, 0, 1000, 0, 1000, 1000, 0, 1000],
          roof: [0, 1, 2, 0, 2, 3],
          heightM: 30,
          baseZDm: 50,
        ),
      ],
    );
    final m = buildLodTile(l, Palette.day, t, t.camera.topdown.heightM, gridM: 32, tileM: 1024, relief: true);
    expect(m.vertexCount, 33 * 33 + 4 * 4 + 4);
    var top = -1e9;
    for (var i = 0; i < m.vertexCount; i++) {
      top = math.max(top, m.vertices[i * Mesh3.stride + 2]);
    }
    expect(top, closeTo(5 + displayHeight(30, t, t.camera.topdown.heightM), 1e-4));
    // A flat grid is lit as flat (128).
    expect(gridShade(Float32List(9), 3, 32).every((s) => s == 128), isTrue);
  });
}

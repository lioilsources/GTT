import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drive_core/drive_core.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show Vector2;
import 'package:metropole/game/paint/traffic_painter.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:world_engine/core.dart';

/// Tank drawing top-down (specs/ram.md "Podívaná"): outline, shadow, underside. `RAM_SHOTS=dir`
/// writes PNG snapshots of a flip and of a pile-up on the synthetic track for the owner.

final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());

Future<List<int>> _argb(ui.Image img) async {
  final b = (await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
  return [
    for (var i = 0; i < img.width * img.height; i++)
      b.getUint8(4 * i + 3) << 24 | b.getUint8(4 * i) << 16 | b.getUint8(4 * i + 1) << 8 | b.getUint8(4 * i + 2),
  ];
}

Future<void> _save(ui.Image img, String name) async {
  final dir = Platform.environment['RAM_SHOTS'];
  if (dir == null) return;
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File('$dir/$name').writeAsBytesSync(png!.buffer.asUint8List());
}

/// Renders [paint] into a [w] × [h] image, [scale] px per metre, world origin at the centre.
Future<ui.Image> _render(int w, int h, double scale, void Function(Canvas c) paint, {double cx = 0, double cy = 0}) {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawColor(const Color(Tokens.colorUiSheet), BlendMode.src);
  c.translate(w / 2, h / 2);
  c.scale(scale, -scale);
  c.translate(-cx, -cy);
  paint(c);
  return rec.endRecording().toImage(w, h);
}

Uint8List _gz(List<int> b) => Uint8List.fromList(gzip.encode(b));

class _MemPack implements PackSource {
  _MemPack(this.files);
  final Map<String, Uint8List> files;
  @override
  Future<Uint8List> read(String path) async => files[path] ?? (throw StateError('no $path'));
}

Future<City> _track() {
  pb.Edge e(int from, int to, List<int> pts) => pb.Edge(
    from: from,
    to: to,
    points: [for (final v in pts) v * 10],
    class_4: pb.RoadClass.PRIMARY,
    lanes: 2,
    oneway: 0,
    kept: true,
    widthM: 20,
  );
  return City.load(
    _MemPack({
      'manifest.pb': _gz(
        pb.Manifest(
          formatVersion: 1,
          cityId: 'test',
          chunkM: 256,
          driveSide: 'right',
          units: 'metric',
          start: pb.Spawn(x: -1500, y: 0, headingRad: 0),
        ).writeToBuffer(),
      ),
      'graph.pb': _gz(
        pb.Graph(
          names: [''],
          nodes: [pb.Node(x: -2000, y: 0), pb.Node(x: 0, y: 0), pb.Node(x: 2000, y: 0)],
          edges: [
            e(0, 1, [-200, 0, 0, 0]),
            e(1, 2, [0, 0, 200, 0]),
          ],
        ).writeToBuffer(),
      ),
      'landmarks.pb': _gz(pb.Landmarks().writeToBuffer()),
      'spots.pb': _gz(pb.Spots().writeToBuffer()),
    }),
  );
}

void main() {
  const body = Color(0xFF3A6EA5);

  test('upside down shows the underside colour, upright the body; height grows the outline', () async {
    final r = RamState()..startArc((style: RamStyle.flip, turns: 1, dir: 0), 28, tuning.ram, 1 / 60);
    r.mode = RamMode.fly;
    // On the roof after the first arc.
    for (var i = 0; i < 90 && !(r.z == 0 && r.pitch.abs() == math.pi); i++) {
      r.stepArc(1 / 60, tuning.ram);
    }
    expect(r.underside, isTrue);
    final img = await _render(200, 120, 6, (c) => paintRamCar(c, 0, 0, (_) => 0, 0, 5.75, 2.4, r, body, tuning.ram));
    final px = await _argb(img);
    expect(px[60 * 200 + 100] & 0xFFFFFF, Tokens.colorTrafficUnderside & 0xFFFFFF);
    // In the air, upright: the body colour, wider than at rest.
    final up = RamState()
      ..mode = RamMode.fly
      ..z = 4;
    final img2 = await _render(200, 120, 6, (c) => paintRamCar(c, 0, 0, (_) => 0, 0, 5.75, 2.4, up, body, tuning.ram));
    final px2 = await _argb(img2);
    expect(px2[60 * 200 + 100] & 0xFFFFFF, isNot(Tokens.colorTrafficUnderside & 0xFFFFFF));
    var w = 0;
    for (var x = 0; x < 200; x++) {
      if (px2[60 * 200 + x] & 0xFFFFFF == body.toARGB32() & 0xFFFFFF) w++;
    }
    // 2 × 5.75 m × 6 px × (1 + 4 · scale_per_m), minus the rounded ends and the cabin.
    expect(w, greaterThan(20));
  });

  test('snapshots: a flip in phases and a pile-up on the synthetic track', () async {
    await initializeForge2D();
    // A flip in eight phases, side by side.
    final r = RamState()..startArc((style: RamStyle.flip, turns: 1, dir: 0), 30, tuning.ram, 1 / 60);
    r.mode = RamMode.fly;
    final phases = <RamState>[];
    for (var i = 0; i < 8; i++) {
      for (var k = 0; k < 5; k++) {
        r.stepArc(1 / 60, tuning.ram);
      }
      phases.add(RamState()
        ..mode = RamMode.fly
        ..z = r.z
        ..roll = r.roll
        ..pitch = r.pitch);
    }
    final strip = await _render(960, 160, 4, (c) {
      c.drawRect(const Rect.fromLTRB(-120, -20, 120, 20), Paint()..color = const Color(0xFF8A8D93));
      for (var i = 0; i < phases.length; i++) {
        paintRamCar(c, -105 + 30.0 * i, 0, (_) => 0, 0, 5.75, 2.4, phases[i], body, tuning.ram);
      }
    });
    await _save(strip, 'f_flip_phases.png');

    // A pile-up: five standing cars, the player at 20 m/s, 1.3 s after the first launch.
    final tu = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync())..traffic.density = 0;
    final sedan = parseCarSpec(File('../content/cars/sedan_regent.json').readAsStringSync());
    final d = DriveWorld(city: await _track(), spec: sedan, tuning: tu);
    d.props.clear();
    final tr = d.traffic!;
    for (var i = 0; i < 5; i++) {
      final c = tr.addCar(0, 1, 100, 0)!;
      tr.setPose(c, -160 + 15.0 * i, i.isEven ? -2 : -3, 0);
      c.blocking = true;
    }
    d.spawn(-200, -2.5, 0);
    d.car.body.linearVelocity = Vector2(20, 0);
    var t0 = -1.0;
    for (var i = 0; i < 6 * 60; i++) {
      d.input
        ..reset()
        ..boost = true;
      d.update(1 / 60);
      if (t0 < 0 && d.ram.launches > 0) t0 = d.time;
      if (t0 >= 0 && d.time >= t0 + 1.3) break;
    }
    expect(d.ram.flyingCount(tr), greaterThan(0));
    final car = d.car;
    final scene = await _render(900, 600, 5, (c) {
      final road = Paint()..color = const Color(0xFF55585E);
      c.drawRect(const Rect.fromLTRB(-200, -10, 200, 10), road);
      paintTraffic(c, tr, 0, night: false, tuning: tu);
      c.save();
      c.translate(car.x, car.y);
      c.rotate(car.heading);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(-car.halfLength, -car.halfWidth, car.halfLength, car.halfWidth),
          const Radius.circular(1.2),
        ),
        Paint()..color = const Color(0xFFE0402A),
      );
      c.restore();
    }, cx: car.x + 25, cy: car.y + 10);
    await _save(scene, 'f_pileup_topdown.png');
    d.dispose();
  });
}

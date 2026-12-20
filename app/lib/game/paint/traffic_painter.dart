import 'dart:math' as math;
import 'dart:ui';

import 'package:drive_core/drive_core.dart';
import 'package:shared_gen/shared_gen.dart';
import 'package:world_engine/world_engine.dart' show Terrain;

import 'car_shape.dart' show carWheels;
import 'car_sprites.dart';
import 'relief.dart';

final _p = Paint();
final _bodies = [for (final c in Tokens.colorTrafficBodies) Color(c)];
const _lights = [
  Color(Tokens.colorTrafficLightGreen),
  Color(Tokens.colorTrafficLightAmber),
  Color(Tokens.colorTrafficLightRed),
];

/// Sprite id of the traffic cars (specs/art.md v2 "Auta": one generic shape for now).
const trafficSprite = 'traffic_sedan';

/// AI cars of [layer], top-down like the player's car (canvas in world metres, y north). With the
/// `traffic_sedan` sprite each car draws it in its random paint (specs/art.md v2 "Auta").
void paintTraffic(
  Canvas canvas,
  Traffic traffic,
  int layer, {
  required bool night,
  required Tuning tuning,
  Color shadow = const Color(Tokens.colorCarShadow),
}) {
  final sprite = carSprites.sprite(trafficSprite);
  final batch = CarSpriteBatch();
  for (final c in traffic.cars) {
    // Patrols are drawn by police_painter.dart.
    if (c.layer != layer || c.police) continue;
    final hl = c.halfLength, hw = c.halfWidth;
    if (c.ram.shows) {
      paintRamCar(
        canvas,
        c.x,
        c.y,
        c.surfaceZ,
        c.heading,
        hl,
        hw,
        c.ram,
        _bodies[c.colour % _bodies.length],
        tuning.ram,
        shadow: shadow,
      );
      continue;
    }
    final (px, py) = mapRelief.onMapZ(c.x, c.y, c.surfaceZ);
    canvas.save();
    canvas.translate(px, py);
    canvas.rotate(c.heading);
    _p.color = shadow;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(-hl + 0.6, -hw - 0.6, hl + 0.6, hw - 0.6), Radius.circular(hw * 0.5)),
      _p,
    );
    if (sprite != null) {
      canvas.restore();
      addTrafficSprite(
        batch,
        sprite,
        c,
        tuning,
        paint: _bodies[c.colour % _bodies.length].toARGB32(),
        night: night,
        braking: c.braking || c.hitTimer > 0,
      );
      continue;
    }
    _p.color = _bodies[c.colour % _bodies.length];
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-hl, -hw, hl, hw), Radius.circular(hw * 0.45)), _p);
    _p.color = const Color(Tokens.colorCarCabin);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(-hl * 0.42, -hw * 0.78, hl * 0.3, hw * 0.78), Radius.circular(hw * 0.25)),
      _p,
    );
    _p.color = night ? const Color(Tokens.colorCarHeadlightNight) : const Color(Tokens.colorCarHeadlightDay);
    canvas.drawRect(Rect.fromLTRB(hl * 0.9, hw * 0.5, hl, hw * 0.85), _p);
    canvas.drawRect(Rect.fromLTRB(hl * 0.9, -hw * 0.85, hl, -hw * 0.5), _p);
    _p.color = c.braking || c.hitTimer > 0 ? const Color(Tokens.colorCarBrake) : const Color(Tokens.colorCarTail);
    canvas.drawRect(Rect.fromLTRB(-hl, hw * 0.5, -hl * 0.92, hw * 0.85), _p);
    canvas.drawRect(Rect.fromLTRB(-hl, -hw * 0.85, -hl * 0.92, -hw * 0.5), _p);
    canvas.restore();
  }
  batch.flush(canvas);
}

/// Adds a traffic car or a patrol [c] drawn by [sprite] to [b] (specs/art.md v2 "Auta"): the sprite
/// stretched to the tuning size × 1.1 (the canvas margin), straight wheels at the axle rule, the
/// lights (`lights.png` at night whole, by day the rear half when [braking]; without it the code's
/// lamps). [paint] null = not tinted (the patrol).
void addTrafficSprite(
  CarSpriteBatch b,
  CarSprite sprite,
  TrafficCar c,
  Tuning tuning, {
  required int? paint,
  required bool night,
  required bool braking,
}) {
  final hl = c.halfLength, hw = c.halfWidth;
  final (px, py) = mapRelief.onMapZ(c.x, c.y, c.surfaceZ);
  final along = 2 * hl * carSpriteCanvas, across = 2 * hw * carSpriteCanvas;
  final h = sprite.height;
  final w = (h * across / along).round();
  final k = along / h;
  final kWheel = tuning.carScale / carSpritePxPerM;
  for (final (fx, sy) in carWheels('sedan', hl, hw, hl * tuning.drive.axleOffset)) {
    b.addWheel(sprite, px, py, c.heading, fx, sy, 0, kWheel, null);
  }
  b.addBody(carSprites.body(sprite, paint, outW: w, outH: h), px, py, c.heading, k);
  final lights = sprite.lights;
  if (lights != null) {
    // The lights layer has the source width: scale it across like the body.
    if (night || braking) {
      b.addLights(carSprites.lightsFor(sprite, w, h), px, py, c.heading, k, rearOnly: !night);
    }
    return;
  }
  b.over((canvas) {
    canvas.save();
    canvas.translate(px, py);
    canvas.rotate(c.heading);
    _p.color = night ? const Color(Tokens.colorCarHeadlightNight) : const Color(Tokens.colorCarHeadlightDay);
    canvas.drawRect(Rect.fromLTRB(hl * 0.9, hw * 0.5, hl, hw * 0.85), _p);
    canvas.drawRect(Rect.fromLTRB(hl * 0.9, -hw * 0.85, hl, -hw * 0.5), _p);
    _p.color = braking ? const Color(Tokens.colorCarBrake) : const Color(Tokens.colorCarTail);
    canvas.drawRect(Rect.fromLTRB(-hl, hw * 0.5, -hl * 0.92, hw * 0.85), _p);
    canvas.drawRect(Rect.fromLTRB(-hl, -hw * 0.85, -hl * 0.92, -hw * 0.5), _p);
    canvas.restore();
  });
}

/// Small light indicators at the stop lines of signalled crossings within [radius] of (x, y).
void paintTrafficLights(Canvas canvas, Traffic traffic, double x, double y, double radius, TuningTraffic t) {
  final ap = traffic.signals.approaches;
  final r2 = radius * radius, s = t.lightRadiusM;
  var n = 0;
  for (var a = 0; a < ap.length && n < t.lightDrawMax; a++) {
    final p = ap[a];
    final dx = p.x - x, dy = p.y - y;
    if (dx * dx + dy * dy > r2) continue;
    final (ox, oy) = mapRelief.onMap(p.x, p.y);
    final o = Offset(ox, oy);
    _p.color = const Color(Tokens.colorTrafficLightHousing);
    canvas.drawCircle(o, s * 1.45, _p);
    _p.color = _lights[traffic.light(a)];
    canvas.drawCircle(o, s * 0.7, _p);
    n++;
  }
}

/// A car of the tank in the air or turned over (specs/ram.md "Podívaná", top-down): the shadow
/// moves off and shrinks with the height, the outline grows with it and narrows with the roll
/// (width) and the pitch (length); upside down it shows the dark underside, no lights.
void paintRamCar(
  Canvas canvas,
  double x,
  double y,
  double Function(Terrain t) ground,
  double heading,
  double hl,
  double hw,
  RamState r,
  Color body,
  TuningRam t, {
  Color shadow = const Color(Tokens.colorCarShadow),
}) {
  final a = (1 - r.fade).clamp(0.0, 1.0);
  if (a <= 0) return;
  final z = r.z;
  final grow = 1 + z * t.scalePerM;
  final off = z * t.shadowPerM / math.sqrt2;
  final (px, py) = mapRelief.onMapZ(x, y, ground);
  // Shadow on the ground: moved towards (+1, −1), smaller as the car rises.
  canvas.save();
  canvas.translate(px + off, py - off);
  canvas.rotate(heading);
  canvas.scale(1 / grow);
  _p.color = shadow.withValues(alpha: shadow.a * a);
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-hl, -hw, hl, hw), Radius.circular(hw * 0.5)), _p);
  canvas.restore();
  // The car: scaled by height, narrowed by the roll (width) and the pitch (length).
  final kw = math.max(0.15, math.cos(r.roll).abs()), kl = math.max(0.15, math.cos(r.pitch).abs());
  canvas.save();
  canvas.translate(px, py);
  canvas.rotate(heading);
  canvas.scale(grow * kl, grow * kw);
  final under = r.underside;
  _p.color = (under ? const Color(Tokens.colorTrafficUnderside) : body).withValues(alpha: a);
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-hl, -hw, hl, hw), Radius.circular(hw * 0.45)), _p);
  if (!under) {
    _p.color = const Color(Tokens.colorCarCabin).withValues(alpha: a);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(-hl * 0.42, -hw * 0.78, hl * 0.3, hw * 0.78), Radius.circular(hw * 0.25)),
      _p,
    );
  } else {
    // Axles of the underside.
    _p.color = const Color(Tokens.colorCarTyre).withValues(alpha: a);
    canvas.drawRect(Rect.fromLTRB(hl * 0.55, -hw, hl * 0.75, hw), _p);
    canvas.drawRect(Rect.fromLTRB(-hl * 0.75, -hw, -hl * 0.55, hw), _p);
  }
  canvas.restore();
}

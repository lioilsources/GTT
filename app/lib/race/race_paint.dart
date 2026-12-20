import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drive_core/drive_core.dart' show paintArgb;
import 'package:feed_hub/feed_hub.dart' as feed show edgeArrow;
import 'package:flutter/rendering.dart';
import 'package:game_loop/game_loop.dart';
import 'package:shared_gen/shared_gen.dart';
import 'package:world_engine/world_engine.dart' show CameraRig;

import '../coop/coop_paint.dart' show coopText;
import '../game/metropole_game.dart';
import '../game/paint/car_painter.dart';
import '../game/paint/relief.dart';
import '../game/scene3d.dart' show Box3;
import 'race_turns.dart';

/// Race drawing of client F (specs/raceworld.md "Kreslení a HUD", P2): the track line with
/// chevrons, the next checkpoint bar, the start with its grid and gantry in world metres; the
/// computer drivers per road layer; name tags, edge arrows and the way-back pointer on the screen.
/// Port of web/src/race/draw.ts.

/// Vertices of the line from [s0] to [s1] (s1 > s0, may pass the start) in layer [group], split
/// where the line leaves the group.
List<List<double>> raceLineRuns(RaceGeom g, double s0, double s1, int group) {
  final runs = <List<double>>[];
  List<double>? cur;
  final l = g.length;
  void push(double x, double y, int layer) {
    if (raceLayerGroup(layer) != group) {
      cur = null;
      return;
    }
    if (cur == null) runs.add(cur = []);
    cur!.addAll([x, y]);
  }

  final a = g.at(s0);
  push(a.x, a.y, a.layer);
  var base = (s0 / l).floor() * l;
  var i = g.segAt(s0);
  for (var guard = 0; guard <= 2 * g.n; guard++) {
    final v = base + g.cum[i + 1];
    if (v >= s1) break;
    final j = (i + 1) % g.n;
    push(g.x[j], g.y[j], g.layer[i]);
    i++;
    if (i >= g.n) {
      i = 0;
      base += l;
    }
  }
  final b = g.at(s1);
  push(b.x, b.y, b.layer);
  return runs;
}

void _strokeRuns(ui.Canvas c, List<List<double>> runs, int color, double width) {
  final path = ui.Path();
  for (final r in runs) {
    for (var k = 0; k + 1 < r.length; k += 2) {
      k == 0 ? path.moveTo(r[k], r[k + 1]) : path.lineTo(r[k], r[k + 1]);
    }
  }
  c.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Color(color),
  );
}

/// The track line (world metres): fully `line_ahead_m` ahead of [from] (the player's projection,
/// or the start line), the rest of the lap faint; chevrons every `chevron_m` on the full part.
/// [ppm] keeps the band at least 3 px wide.
void paintTrackLine(ui.Canvas c, RaceTrackDef d, double from, int layer, TuningRace r, {required double ppm}) {
  final g = d.geom, l = g.length;
  final group = raceLayerGroup(layer);
  final ahead = math.min(r.lineAheadM, l - 1);
  final w = math.max(3 / ppm, r.lineWidthM);
  _strokeRuns(c, raceLineRuns(g, from + ahead, from + l, group), Tokens.colorRaceLineFar, w);
  _strokeRuns(c, raceLineRuns(g, from, from + ahead, group), Tokens.colorRaceLine, w);
  final size = math.max(4 / ppm, w * 0.9);
  final paint = Paint()..color = const Color(Tokens.colorRaceChevron);
  final first = (from / r.chevronM).ceil() * r.chevronM;
  for (var s = first; s < from + ahead; s += r.chevronM) {
    final p = g.at(s);
    if (raceLayerGroup(p.layer) != group) continue;
    c
      ..save()
      ..translate(p.x, p.y)
      ..rotate(math.atan2(p.dirY, p.dirX))
      ..drawPath(
        ui.Path()
          ..moveTo(size * 0.6, 0)
          ..lineTo(-size * 0.5, size * 0.55)
          ..lineTo(-size * 0.2, 0)
          ..lineTo(-size * 0.5, -size * 0.55)
          ..close(),
        paint,
      )
      ..restore();
  }
}

/// Striped barriers across the wrong exits of the junctions ahead of [from] (spec "Odbočky").
void paintBarriers(ui.Canvas c, List<RaceTurn> turns, double length, double from, int layer, TuningRace r) {
  final paint = Paint();
  for (final u in turns) {
    if (turnAhead(u, length, from) > r.barrierAheadM) continue;
    for (final x in u.exits) {
      if (raceLayerGroup(x.layer) != raceLayerGroup(layer)) continue;
      final n = math.max(3, (2 * x.halfWidth / r.barrierStripeM).round()), hw = x.halfWidth / n;
      for (var i = 0; i < n; i++) {
        final off = -x.halfWidth + (2 * i + 1) * hw;
        c.drawPath(
          _quad(x.x - x.dirY * off, x.y + x.dirX * off, x.dirX, x.dirY, r.barrierDepthM / 2, hw),
          paint..color = Color(i.isOdd ? Tokens.colorRaceBarrierAlt : Tokens.colorRaceBarrier),
        );
      }
    }
  }
}

/// The arrow of the next turn in the HUD: a stem from below, a bend in the middle and a head the way
/// to go.
class RaceTurnPainter extends CustomPainter {
  const RaceTurnPainter(this.dir);
  final TurnDir dir;

  @override
  void paint(Canvas c, Size size) {
    final k = size.width / 40;
    c
      ..translate(size.width / 2, size.height / 2)
      ..scale(k);
    final p = ui.Path();
    if (dir == TurnDir.uturn) {
      p
        ..moveTo(9, 16)
        ..lineTo(9, -3)
        ..arcToPoint(const Offset(-5, -3), radius: const Radius.circular(7), clockwise: false)
        ..lineTo(-5, 8)
        ..moveTo(-12, 1)
        ..lineTo(-5, 9)
        ..lineTo(2, 1);
    } else {
      final a = dir.deg * math.pi / 180;
      final tip = Offset(14 * math.sin(a), -14 * math.cos(a));
      Offset head(double b) => tip + Offset(10 * math.sin(b), -10 * math.cos(b));
      final l = head(a + 2.4), r = head(a - 2.4);
      p
        ..moveTo(0, 16)
        ..lineTo(0, 0)
        ..lineTo(tip.dx, tip.dy)
        ..moveTo(l.dx, l.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(r.dx, r.dy);
    }
    c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(Tokens.colorRaceTurn),
    );
  }

  @override
  bool shouldRepaint(RaceTurnPainter old) => old.dir != dir;
}

/// A bar across the road at a checkpoint.
void paintCpBar(ui.Canvas c, RaceCp cp, int color) {
  final nx = -cp.dirY, ny = cp.dirX, hw = cp.halfWidth;
  c.drawLine(
    Offset(cp.x + nx * hw, cp.y + ny * hw),
    Offset(cp.x - nx * hw, cp.y - ny * hw),
    Paint()
      ..color = Color(color)
      ..strokeWidth = 1.2,
  );
}

ui.Path _quad(double cx, double cy, double fx, double fy, double hl, double hw) {
  final nx = -fy, ny = fx;
  final p = ui.Path();
  for (final (i, (a, b)) in [(hl, hw), (hl, -hw), (-hl, -hw), (-hl, hw)].indexed) {
    final x = cx + fx * a + nx * b, y = cy + fy * a + ny * b;
    i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
  }
  return p..close();
}

/// Start and finish: a chequered strip across the road, the grid slots and the gantry with the
/// five lights ([lights] on, 0–5).
void paintStart(ui.Canvas c, RaceTrackDef d, int lights, int layer, Tuning t) {
  final cp = d.cps.first;
  if (raceLayerGroup(cp.layer) != raceLayerGroup(layer)) return;
  // Across the approach to the line (the grid is behind it; the lap may turn right at the line).
  final inn = d.geom.at(d.geom.length - 0.5);
  final fx = inn.dirX, fy = inn.dirY, nx = -fy, ny = fx;
  final hw = cp.halfWidth;
  const cell = 1.0;
  final n = math.max(2, (2 * hw / cell).round());
  for (var row = 0; row < 2; row++) {
    for (var i = 0; i < n; i++) {
      final off = -hw + (i + 0.5) * (2 * hw / n);
      c.drawPath(
        _quad(
          cp.x + nx * off + fx * (row - 0.5) * cell,
          cp.y + ny * off + fy * (row - 0.5) * cell,
          fx,
          fy,
          cell / 2,
          hw / n,
        ),
        Paint()..color = Color((i + row).isOdd ? Tokens.colorRaceStartDark : Tokens.colorRaceStart),
      );
    }
  }
  // Grid slots.
  final hl = t.traffic.carLengthM * t.carScale / 2 + 0.4, hwc = t.traffic.carWidthM * t.carScale / 2 + 0.3;
  final slot = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.25
    ..color = const Color(Tokens.colorRaceStart);
  for (final g in d.grid) {
    c.drawPath(_quad(g.x, g.y, math.cos(g.heading), math.sin(g.heading), hl, hwc), slot);
  }
  // Gantry: a bar over the line with five lights.
  final gx = cp.x - fx * 1.5, gy = cp.y - fy * 1.5;
  c.drawPath(_quad(gx, gy, fx, fy, 0.5, hw + 0.8), Paint()..color = const Color(Tokens.colorRaceStartDark));
  for (var i = 0; i < 5; i++) {
    final off = (i - 2) * math.min(1.6, 2 * hw / 6);
    c.drawCircle(
      Offset(gx + nx * off, gy + ny * off),
      0.45,
      Paint()..color = Color(i < lights ? Tokens.colorRaceLightOn : Tokens.colorRaceLightOff),
    );
  }
}

/// The car of computer driver k: `carIds[(3k + 1) mod N]` (content/cars order), paint `k mod 6 + 1`.
CarSpec raceAiSpec(MetropoleGame game, int k) =>
    game.data.cars[CarId.values[(3 * k + 1) % CarId.values.length].id] ?? game.drive.spec;

/// A computer driver as a Spolu ghost without a ring (world metres), [alpha] for a ghost.
void paintAiCar(ui.Canvas c, MetropoleGame game, RaceAiPose a, double alpha) {
  final spec = raceAiSpec(game, a.k);
  final layer = alpha < 1;
  final (x, y) = mapRelief.onRoad(a.x, a.y, a.heading, a.layer);
  if (layer) {
    c.saveLayer(
      Rect.fromCircle(center: Offset(x, y), radius: spec.lengthM + 2),
      Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
    );
  }
  final look = CarLook.of({'paint': a.k % 6 + 1});
  paintGhostCar(
    c,
    spec,
    x,
    y,
    a.heading,
    game.tuning,
    night: game.night,
    braking: false,
    look: lookPaint(look, game.tuning.garage, night: game.night, layer: a.layer),
  );
  if (layer) c.restore();
}

/// A computer driver as a box of the 3D views.
Box3 aiBox(MetropoleGame game, RaceAiPose a, double alpha) {
  final spec = raceAiSpec(game, a.k);
  return (
    x: a.x,
    y: a.y,
    heading: a.heading,
    layer: a.layer,
    carId: spec.id,
    hl: spec.lengthM * game.tuning.carScale / 2,
    hw: spec.widthM * game.tuning.carScale / 2,
    color: CarLook.of({'paint': a.k % 6 + 1}).paint ?? paintArgb(spec),
    alpha: alpha,
    ringR: 0,
    ringW: 0,
    ringColor: 0,
  );
}

/// Smoke over a wrecked car (no fire, R7): a few grey puffs rising with time (world metres).
void paintSmoke(ui.Canvas c, double x, double y, double t) {
  for (var i = 0; i < 4; i++) {
    final ph = (t * 0.7 + i / 4) % 1;
    c.drawCircle(
      Offset(x + math.sin(i * 2.1 + t) * 0.6, y + ph * 4),
      0.8 + ph * 1.4,
      Paint()..color = const Color(Tokens.colorRaceWrecked).withValues(alpha: 0.5 * (1 - ph)),
    );
  }
}

/// Screen drawing of a race frame (logical pixels).
class RaceScreen {
  RaceScreen(this.c, this.size, this.rig, this.t);
  final ui.Canvas c;
  final ui.Size size;
  final CameraRig rig;
  final Tuning t;

  Offset _p(double x, double y) => rig.toScreen(x, y, size, t);
  double get ppm => rig.pixelsPerMetre(size);

  /// An arrow at the screen edge towards a world point (as the navigation arrow).
  void arrow(double x, double y, int color) {
    final p = _p(x, y);
    final a = edgeArrowAt(p.dx, p.dy);
    if (a == null) return;
    final s = t.nav.arrowPx * 0.8;
    c
      ..save()
      ..translate(a.x, a.y)
      ..rotate(a.angle)
      ..drawPath(
        ui.Path()
          ..moveTo(s, 0)
          ..lineTo(-s * 0.7, s * 0.8)
          ..lineTo(-s * 0.3, 0)
          ..lineTo(-s * 0.7, -s * 0.8)
          ..close(),
        Paint()..color = Color(color),
      )
      ..restore();
  }

  ({double x, double y, double angle})? edgeArrowAt(double x, double y) => feed.edgeArrow(
    x,
    y,
    size.width,
    size.height,
    t.nav.arrowMarginPx,
    size.width * t.carAnchor.x,
    size.height * t.carAnchor.y,
  );

  /// A dashed line from the car to a point and an arrow head there (missed checkpoint, way back).
  void pointer(double fx, double fy, double tx, double ty, int color) {
    final a = _p(fx, fy), b = _p(tx, ty);
    final paint = Paint()
      ..color = Color(color)
      ..strokeWidth = math.max(3, 0.8 * ppm);
    final len = (b - a).distance;
    if (len > 1) {
      final dir = (b - a) / len;
      for (var d = 0.0; d < len; d += 18) {
        c.drawLine(a + dir * d, a + dir * math.min(len, d + 10), paint);
      }
    }
    arrow(tx, ty, color);
  }

  /// Name tags over the computer drivers in the player's layer group within race.label_m.
  void aiLabels(List<RaceAiPose> ais, List<String> names, String tag, double cx, double cy, int layer) {
    final lim = t.race.labelM;
    for (final a in ais) {
      if (a.hidden || raceLayerGroup(a.layer) != raceLayerGroup(layer)) continue;
      if (math.sqrt(math.pow(a.x - cx, 2) + math.pow(a.y - cy, 2)) > lim) continue;
      final p = _p(a.x, a.y);
      final tp = coopText('${a.k < names.length ? names[a.k] : a.id} · $tag', Tokens.fontLabel, Tokens.colorRaceAiInk);
      final y = p.dy - math.max(14, 2.2 * ppm);
      final r = Rect.fromLTWH(p.dx - tp.width / 2 - 5, y - tp.height - 3, tp.width + 10, tp.height + 6);
      c.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(6)),
        Paint()..color = const Color(Tokens.colorRaceAi),
      );
      tp.paint(c, Offset(p.dx - tp.width / 2, y - tp.height));
    }
  }
}

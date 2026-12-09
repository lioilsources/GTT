import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:shared_gen/shared_gen.dart';

import '../cableway.dart';
import '../palette.dart';
import '../silhouette.dart';
import '../view3d.dart';
import 'mesh3.dart';

/// Far scenery of the 3D views (specs/models.md v10): landmark silhouettes and cable cars, built
/// every frame into one mesh that World3D draws without the scene fog (Frame3.far). Vertices are
/// pulled in towards the eye to `draw_m` and their colours hazed with the horizon instead.
class FarScenery {
  FarScenery(this.silhouettes, List<CablewayData> cableways, this.t) : spans = cableSpans(cableways) {
    for (final w in cableways) {
      _stations.addAll(w.stations);
      _firstStation.add(_stationCount);
      _stationCount += w.stationCount;
    }
    _ground = List<double?>.filled(_stationCount, null);
  }

  final List<SilhouetteData> silhouettes;
  final List<CableSpan> spans;
  final TuningModels t;

  bool get isEmpty => silhouettes.isEmpty && spans.isEmpty;

  // Stations of all cableways (x, y, z), the index of each cableway's first one, ground cache.
  final _stations = <double>[];
  final _firstStation = <int>[];
  int _stationCount = 0;
  late List<double?> _ground;

  // Lit triangles per silhouette for the palette they were lit with.
  Palette? _pal;
  List<LitTris> _statues = const [];
  List<LitTris> _massifs = const [];

  /// Appends this frame's far scenery to [m] for the eye [eye], the car at ([carX], [carY]) and
  /// world time [time]; [horizon] is the haze colour, [groundAt] the terrain height (null where
  /// unknown). Returns the triangles added.
  int build(
    Mesh3 m,
    Palette pal,
    P3 eye,
    double carX,
    double carY,
    double time,
    ui.Color horizon,
    double? Function(double x, double y) groundAt,
  ) {
    final start = m.indexCount;
    if (silhouettes.isNotEmpty) _silhouettes(m, pal, eye, carX, carY, horizon);
    if (spans.isNotEmpty) _cableways(m, pal, eye, carX, carY, time, horizon, groundAt);
    return (m.indexCount - start) ~/ 3;
  }

  void _silhouettes(Mesh3 m, Palette pal, P3 eye, double carX, double carY, ui.Color horizon) {
    if (!identical(pal, _pal)) {
      _pal = pal;
      final l = (ambient: pal.ambient, sunX: pal.sunX, sunY: pal.sunY, roofLight: pal.roofLight);
      _statues = [for (final s in silhouettes) statueTris(s, l)];
      _massifs = [for (final s in silhouettes) massifTris(s, l)];
    }
    final st = t.silhouette;
    final statue = ui.Color(pal.night ? Tokens.colorSilhouetteNightStatue : Tokens.colorSilhouetteDayStatue);
    final massif = ui.Color(pal.night ? Tokens.colorSilhouetteNightMassif : Tokens.colorSilhouetteDayMassif);
    for (var i = 0; i < silhouettes.length; i++) {
      final s = silhouettes[i];
      final dx = s.ax - eye.x, dy = s.ay - eye.y, dz = s.baseZ - eye.z;
      final d = math.sqrt(dx * dx + dy * dy + dz * dz);
      final cx = s.ax - carX, cy = s.ay - carY;
      final withMassif = s.massifN >= 2 && cx * cx + cy * cy > st.massifMinM * st.massifMinM;
      // The massif's reach (to its corner) keeps its back edge within draw_m; the statue shares its k.
      final r = withMassif ? math.sqrt2 * (s.massifN - 1) / 2 * s.massifStepM : 0.0;
      final k = pullInK(st.drawM, d, r);
      if (withMassif) {
        _lit(m, _massifs[i], massif, eye, k, horizon, farHaze(d, st.massifHazeMax));
      }
      // The statue grows about its anchor with the distance, then is pulled in.
      final sc = farScale(d, st.statueScaleRefM, st.statueScaleMax);
      _lit(m, _statues[i], statue, eye, k, horizon, farHaze(d, st.hazeMax), anchor: P3(s.ax, s.ay, s.baseZ), scale: sc);
    }
  }

  void _lit(
    Mesh3 m,
    LitTris tr,
    ui.Color c,
    P3 eye,
    double k,
    ui.Color horizon,
    double h, {
    P3 anchor = const P3(0, 0, 0),
    double scale = 1,
  }) {
    final v = tr.v;
    final n = tr.vertexCount;
    if (n == 0) return;
    final ex = eye.x, ey = eye.y, ez = eye.z;
    double mix(double a, double b) => a + (b - a) * h;
    final base = m.vertexCount;
    for (var i = 0; i < n; i++) {
      final o = 4 * i;
      final l = v[o + 3];
      final x = anchor.x + (v[o] - anchor.x) * scale;
      final y = anchor.y + (v[o + 1] - anchor.y) * scale;
      final z = anchor.z + (v[o + 2] - anchor.z) * scale;
      m.vert(
        ex + (x - ex) * k,
        ey + (y - ey) * k,
        ez + (z - ez) * k,
        0,
        mix(math.min(1.0, c.r * l), horizon.r),
        mix(math.min(1.0, c.g * l), horizon.g),
        mix(math.min(1.0, c.b * l), horizon.b),
      );
    }
    for (var i = 0; i + 2 < n; i += 3) {
      m.tri(base + i, base + i + 1, base + i + 2);
    }
  }

  void _cableways(
    Mesh3 m,
    Palette pal,
    P3 eye,
    double carX,
    double carY,
    double time,
    ui.Color horizon,
    double? Function(double x, double y) groundAt,
  ) {
    final ct = t.cableway;
    final st = _stations;
    final sl = math.sqrt(pal.sunX * pal.sunX + pal.sunY * pal.sunY);
    final ux = sl > 1e-6 ? pal.sunX / sl : 0.0, uy = sl > 1e-6 ? pal.sunY / sl : 0.0;
    const cable = ui.Color(Tokens.colorCablewayCable);
    const cabin = ui.Color(Tokens.colorCablewayCabin);
    const station = ui.Color(Tokens.colorCablewayStation);
    var span = 0;
    for (var w = 0; w < _firstStation.length; w++) {
      final s0 = _firstStation[w];
      final n = (w + 1 < _firstStation.length ? _firstStation[w + 1] : _stationCount) - s0;
      final spans0 = span;
      span += n - 1;
      // Drawn while the car is within view_m of a station.
      var near = false;
      for (var j = s0; j < s0 + n && !near; j++) {
        final dx = st[3 * j] - carX, dy = st[3 * j + 1] - carY;
        near = dx * dx + dy * dy <= ct.viewM * ct.viewM;
      }
      if (!near) continue;
      for (var j = 0; j < n; j++) {
        // A station goes with the span it starts (the last one with the span it ends).
        final sp = spans[spans0 + math.min(j, n - 2)];
        final from = m.vertexCount;
        final x = st[3 * (s0 + j)], y = st[3 * (s0 + j) + 1], z = st[3 * (s0 + j) + 2];
        final g = _groundOf(s0 + j, x, y, z, groundAt);
        final hs = ct.stationM / 2;
        m.box(x, y, g, sp.heading, hs, hs, math.max(0.5, z - g), station, sunX: ux, sunY: uy);
        _farFix(m, from, eye, sp, horizon);
      }
      for (var i = spans0; i < span; i++) {
        final sp = spans[i];
        // Cable and hanger section and cabin size grow with the anchor's distance (not the gauge).
        final ax = sp.ax - eye.x, ay = sp.ay - eye.y, az = sp.az - eye.z;
        final sc = farScale(math.sqrt(ax * ax + ay * ay + az * az), ct.scaleRefM, ct.scaleMax);
        final cableW = ct.cableM * sc;
        final from = m.vertexCount;
        final segs = math.max(1, ct.segments);
        for (final side in const [1.0, -1.0]) {
          var (px, py) = sp.cableXY(0, side, ct.gaugeM);
          var pz = sp.cableZ(0, ct.sagFrac);
          for (var q = 1; q <= segs; q++) {
            final u = q / segs;
            final (qx, qy) = sp.cableXY(u, side, ct.gaugeM);
            final qz = sp.cableZ(u, ct.sagFrac);
            m.beam(px, py, pz, qx, qy, qz, cableW, cable, sunX: ux, sunY: uy);
            px = qx;
            py = qy;
            pz = qz;
          }
        }
        // Cabin A on the left cable at u, B on the right at 1 − u.
        final run = sp.length / math.max(ct.speedMps, 1e-3);
        final u = cabinU(i, time, run, ct.dwellS);
        for (final (side, cu) in [(1.0, u), (-1.0, 1 - u)]) {
          final (cx, cy) = sp.cableXY(cu, side, ct.gaugeM);
          final cz = sp.cableZ(cu, ct.sagFrac);
          final top = cz - ct.hangerM;
          m.box(
            cx,
            cy,
            top - ct.cabinHeightM * sc,
            sp.heading,
            ct.cabinLengthM / 2 * sc,
            ct.cabinWidthM / 2 * sc,
            ct.cabinHeightM * sc,
            cabin,
            sunX: ux,
            sunY: uy,
          );
          m.beam(cx, cy, top, cx, cy, cz, cableW, cable, sunX: ux, sunY: uy);
        }
        _farFix(m, from, eye, sp, horizon);
      }
    }
  }

  /// Pull-in and haze of the vertices from [from] on, anchored at the span's first station with the
  /// span's length as its reach.
  void _farFix(Mesh3 m, int from, P3 eye, CableSpan sp, ui.Color horizon) {
    final dx = sp.ax - eye.x, dy = sp.ay - eye.y, dz = sp.az - eye.z;
    final d = math.sqrt(dx * dx + dy * dy + dz * dz);
    m
      ..pullIn(from, eye.x, eye.y, eye.z, pullInK(t.silhouette.drawM, d, sp.length))
      ..haze(from, horizon, farHaze(d, t.cableway.hazeMax));
  }

  /// Terrain under station [j], cached once known; until then a block of station_m under the
  /// cable anchor.
  double _groundOf(int j, double x, double y, double z, double? Function(double x, double y) groundAt) {
    final g = _ground[j] ??= groundAt(x, y);
    return math.min(g ?? z - t.cableway.stationM, z - 0.5);
  }
}

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:shared_gen/shared_gen.dart';

import 'chunk.dart';
import 'palette.dart';
import 'style_geometry.dart';
import 'terrain.dart';
import 'tuning.dart';
import 'facades.dart';
import 'roofs.dart';
import 'textures.dart' show neonTexPx;

/// Window texture tiling: one window cell is 4 m wide and 3.2 m tall, 64 px square.
const double texPxPerMetreU = 16;
const double texPxPerMetreV = 20;

/// Texture coordinate of a plain wall pixel, used for roofs.
const double roofTexU = 2;
const double roofTexV = 2;

/// Brightness of a roof-plan polygon's roof (specs/models.md "Pohled shora"): 0.7 + 0.1 × shade.
double planRoofLight(int shade) => 0.7 + 0.1 * shade;

/// Fills one vertex buffer with walls and roofs of many buildings in painter order and
/// flushes it with a single drawVertices call (split only past the 16-bit index limit).
class BuildingBatcher {
  Float32List _pos = Float32List(1 << 15);
  Float32List _tex = Float32List(1 << 15);
  // Texture coordinates of the roof pass (specs/style.md v3): roofs at their world footprint,
  // everything else on the white texel.
  Float32List _tex2 = Float32List(1 << 15);
  Int32List _col = Int32List(1 << 14);
  Uint16List _idx = Uint16List(1 << 15);
  int _nv = 0;
  int _ni = 0;

  int drawCalls = 0;
  int buildingsDrawn = 0;

  // Scratch for projected footprint points.
  Float32List _bot = Float32List(1024);
  Float32List _top = Float32List(1024);

  /// Painted facades (specs/citylook.md v3); null = the window texture.
  FacadeAtlas? _facades;
  bool _items = true;
  ui.Paint? _roofPaint;
  double _whiteUv = 0;
  bool _anyRoof = false;
  final _multiply = ui.Paint()..blendMode = ui.BlendMode.multiply;

  /// [roofPaint] (a surface paint over world metres) turns on the roof texture: after each flush
  /// the same triangles are drawn again into a layer that multiplies onto the canvas, roofs with
  /// the roof map at their footprint, walls and the parapet band at world point ([roofWhiteUv],
  /// [roofWhiteUv]) where the map is white. Near walls then cover far roofs in the layer as well.
  void begin({ui.Paint? roofPaint, double roofWhiteUv = 0, FacadeAtlas? facades, bool roofItems = true}) {
    _facades = facades;
    _items = roofItems;
    _nv = 0;
    _ni = 0;
    drawCalls = 0;
    buildingsDrawn = 0;
    _roofPaint = roofPaint;
    _whiteUv = roofWhiteUv;
    _anyRoof = false;
  }

  void _ensure(int verts, int indices) {
    if (_nv + verts > _col.length) {
      final n = math.max(_col.length * 2, _nv + verts);
      _pos = _grow(_pos, n * 2);
      _tex = _grow(_tex, n * 2);
      _tex2 = _grow(_tex2, n * 2);
      final c = Int32List(n)..setRange(0, _nv, _col);
      _col = c;
    }
    if (_ni + indices > _idx.length) {
      final n = math.max(_idx.length * 2, _ni + indices);
      _idx = Uint16List(n)..setRange(0, _ni, _idx);
    }
  }

  static Float32List _grow(Float32List a, int n) => Float32List(n)..setRange(0, a.length, a);

  /// Adds one building. [vpX], [vpY] is the vanishing point (the player's car) in world metres.
  void add(
    ui.Canvas canvas,
    ui.Paint paint,
    BuildingData b,
    double vpX,
    double vpY,
    Palette pal,
    Tuning t, {
    int alpha = 255,
    Relief? relief,
  }) {
    final n = b.vertexCount;
    final walls = n; // upper bound of visible walls
    // Style A (specs/style.md v2): flat roof colour plus a parapet band, landmarks excepted.
    // Painted roof of the atlas (specs/citylook.md v5): no parapet over a ridge.
    final painted = _facades?.roofNow(b, pal.sunX, pal.sunY);
    final items = painted != null && _items ? painted.items : const <PlacedItem>[];
    final band = pal.flatRoofs && b.landmark == 0 && t.style.roofEdgeM > 0 && !(painted?.mesh.ridge ?? false);
    // Neon crown at night (specs/citylook.md v2): a band down the visible walls and one on the roof.
    final look = pal.nightLook;
    final neon = b.planShade >= 0 ? null : look?.neonOf(seed: b.seed, height: b.height, landmark: b.landmark);
    final bands = (band ? 1 : 0) + (neon != null ? 2 : 0);
    final fa = _facades;
    final own = fa == null || b.planShade >= 0 ? null : fa.of(b);
    final rows = own?.bands.length ?? 1;
    final roofV = painted == null ? n : painted.mesh.v.length ~/ RoofMesh.stride + 4 * items.length;
    final roofI = painted == null ? b.roof.length : painted.mesh.idx.length + 6 * items.length;
    final needV = walls * 4 * rows + roofV + 4 * n * bands;
    final needI = walls * 6 * rows + roofI + 6 * n * bands;
    if (needV > 65535) return;
    if (_nv + needV > 65535) flush(canvas, paint);
    _ensure(needV, needI);
    if (_bot.length < n * 2) {
      _bot = Float32List(n * 2);
      _top = Float32List(n * 2);
    }
    var s0 = b.minHeight > 0.5 ? extrusionScale(b.minHeight, t) : 1.0;
    var s1 = extrusionScale(b.height, t);
    if (relief != null && relief.on) {
      // specs/terrain.md: the foot at base_z, the roof at base_z + the displayed height (the
      // height whose flat projection is the extrusion factor).
      // A landmark roof plan stands on the terrain at its centre (its parts carry no base_z).
      final bz = b.planShade >= 0 ? (relief.terrain?.terrainAt(b.cx, b.cy) ?? b.baseZ) : b.baseZ;
      s0 = relief.scale(bz + relief.heightOfScale(s0));
      s1 = relief.scale(bz + relief.heightOfScale(s1));
    }
    final xy = b.xy;
    for (var i = 0; i < n; i++) {
      final dx = xy[2 * i] - vpX, dy = xy[2 * i + 1] - vpY;
      _bot[2 * i] = vpX + dx * s0;
      _bot[2 * i + 1] = vpY + dy * s0;
      _top[2 * i] = vpX + dx * s1;
      _top[2 * i + 1] = vpY + dy * s1;
    }

    final base = b.landmark > 0 ? pal.landmark : pal.facades[b.seed % pal.facades.length];
    // A landmark roof plan (specs/models.md "Pohled shora"): plain landmark walls without windows
    // or jitter, the roof in color.model roof × (0.7 + 0.1 × shade).
    final plan = b.planShade >= 0;
    final rtu = fa?.layout.plainX ?? roofTexU, rtv = fa?.layout.plainY ?? roofTexV;
    // The plain pixel of the atlas is white: at night roofs take the dark wall here.
    final dim = fa != null && pal.night;
    ui.Color rc(ui.Color c) => dim ? _nightWall(c) : c;
    final jitter = plan ? 1.0 : 0.94 + ((b.seed >> 8) & 0xff) / 255 * 0.12;
    final uOff = ((b.seed >> 16) & 0xff).toDouble();
    final vBot = b.minHeight * texPxPerMetreV, vTop = b.height * texPxPerMetreV;
    final pos = _pos, tex = _tex, col = _col, idx = _idx;
    var nv = _nv, ni = _ni;

    var start = 0;
    for (final end in b.ringEnds) {
      for (var i = start; i < end; i++) {
        final j = i + 1 < end ? i + 1 : start;
        final ax = xy[2 * i], ay = xy[2 * i + 1], bx = xy[2 * j], by = xy[2 * j + 1];
        final ex = bx - ax, ey = by - ay;
        final len = math.sqrt(ex * ex + ey * ey);
        if (len < 0.05) continue;
        // Outward normal (rings are CCW outer, CW holes).
        final nx = ey / len, ny = -ex / len;
        if (nx * (vpX - (ax + bx) / 2) + ny * (vpY - (ay + by) / 2) <= 0) continue;
        final l = pal.wallLight(nx, ny, landmark: b.landmark > 0);
        // Painted: the wall colour is in the atlas, by night the light too.
        final c = own != null
            ? (pal.night ? _shade(_white, jitter, alpha) : _shade3(_white, l.r * jitter, l.g * jitter, l.b * jitter, alpha))
            : _shade3(rc(base), l.r * jitter, l.g * jitter, l.b * jitter, alpha);
        for (var q = 0; q < rows; q++) {
          double u0, u1, v0, v1, f0, f1;
          if (own != null) {
            final band = own.bands[q];
            final (a0, a1) = facadeU(own.a, fa!.t, len, b.wallU[i], b.seed);
            (u0, u1) = (a0 * fa.layout.width, a1 * fa.layout.width);
            (v0, v1, f0, f1) = (band.strip.bottom, band.strip.top, band.f0, band.f1);
          } else {
            u0 = plan ? rtu : uOff + b.wallU[i] * texPxPerMetreU;
            u1 = plan ? rtu : u0 + len * texPxPerMetreU;
            (v0, v1, f0, f1) = (plan ? rtv : vBot, plan ? rtv : vTop, 0, 1);
          }
          for (final (k, p) in [(0, i), (1, j)]) {
            final x0 = _bot[2 * p], y0 = _bot[2 * p + 1], dx = _top[2 * p] - x0, dy = _top[2 * p + 1] - y0;
            pos[2 * (nv + k)] = x0 + dx * f0;
            pos[2 * (nv + k) + 1] = y0 + dy * f0;
            pos[2 * (nv + 3 - k)] = x0 + dx * f1;
            pos[2 * (nv + 3 - k) + 1] = y0 + dy * f1;
          }
          tex[2 * nv] = u0;
          tex[2 * nv + 1] = v0;
          tex[2 * nv + 2] = u1;
          tex[2 * nv + 3] = v0;
          tex[2 * nv + 4] = u1;
          tex[2 * nv + 5] = v1;
          tex[2 * nv + 6] = u0;
          tex[2 * nv + 7] = v1;
          for (var k = 0; k < 4; k++) {
            col[nv + k] = c;
          }
          idx[ni] = nv;
          idx[ni + 1] = nv + 1;
          idx[ni + 2] = nv + 2;
          idx[ni + 3] = nv;
          idx[ni + 4] = nv + 2;
          idx[ni + 5] = nv + 3;
          nv += 4;
          ni += 6;
        }
        if (neon != null) {
          final f = math.min(1.0, look!.neonEdge / math.max(b.height - b.minHeight, 0.1));
          final nc = _shade(neon, 1, alpha);
          for (final (k, p) in [(0, i), (1, j)]) {
            final tx = _top[2 * p], ty = _top[2 * p + 1];
            pos[2 * (nv + k)] = tx + (_bot[2 * p] - tx) * f;
            pos[2 * (nv + k) + 1] = ty + (_bot[2 * p + 1] - ty) * f;
            pos[2 * (nv + 3 - k)] = tx;
            pos[2 * (nv + 3 - k) + 1] = ty;
          }
          for (var k = 0; k < 4; k++) {
            tex[2 * (nv + k)] = fa?.layout.plainX ?? neonTexPx;
            tex[2 * (nv + k) + 1] = fa?.layout.plainY ?? neonTexPx;
            col[nv + k] = nc;
          }
          idx[ni] = nv;
          idx[ni + 1] = nv + 1;
          idx[ni + 2] = nv + 2;
          idx[ni + 3] = nv;
          idx[ni + 4] = nv + 2;
          idx[ni + 5] = nv + 3;
          nv += 4;
          ni += 6;
        }
      }
      start = end;
    }

    final flat = pal.flatRoofs && b.landmark == 0;
    final roofC = plan
        ? _shade(rc(pal.modelRoof), planRoofLight(b.planShade), alpha)
        : flat
        ? _shade(rc(pal.sunny(pal.roof!)), jitter, alpha)
        : _shade(rc(b.landmark > 0 ? base : pal.sunny(base)), pal.roofLight * jitter, alpha);
    final rb = nv;
    if (painted != null) {
      final m = painted.mesh, aw = fa!.layout.width;
      final sun = pal.night ? _white : pal.sunny(_white);
      void vert(double x, double y, double u, double v, int c) {
        pos[2 * nv] = vpX + (x - vpX) * s1;
        pos[2 * nv + 1] = vpY + (y - vpY) * s1;
        tex[2 * nv] = u * aw;
        tex[2 * nv + 1] = v;
        col[nv++] = c;
      }

      for (var i = 0; i < m.v.length; i += RoofMesh.stride) {
        vert(m.v[i], m.v[i + 1], m.v[i + 2], m.v[i + 3], _shade(sun, jitter * m.v[i + 4], alpha));
      }
      for (final k in m.idx) {
        idx[ni++] = rb + k;
      }
      final c = _shade(sun, jitter, alpha);
      for (final o in items) {
        final it = o.item, hx = o.dx * it.w / 2, hy = o.dy * it.w / 2, wx = -o.dy * it.h / 2, wy = o.dx * it.h / 2;
        final q = nv;
        vert(o.x - hx - wx, o.y - hy - wy, it.u0, it.strip.bottom, c);
        vert(o.x + hx - wx, o.y + hy - wy, it.u1, it.strip.bottom, c);
        vert(o.x + hx + wx, o.y + hy + wy, it.u1, it.strip.top, c);
        vert(o.x - hx + wx, o.y - hy + wy, it.u0, it.strip.top, c);
        for (final k in const [0, 1, 2, 0, 2, 3]) {
          idx[ni++] = q + k;
        }
      }
    } else {
      for (var i = 0; i < n; i++) {
        pos[2 * nv] = _top[2 * i];
        pos[2 * nv + 1] = _top[2 * i + 1];
        tex[2 * nv] = rtu;
        tex[2 * nv + 1] = rtv;
        col[nv] = roofC;
        nv++;
      }
      final roof = b.roof;
      for (var k = 0; k < roof.length; k++) {
        idx[ni++] = rb + roof[k];
      }
    }
    if (_roofPaint != null) {
      // Walls (from _nv to rb) white; a plain roof at its world footprint, so the texture stays
      // on the roof however far the projection moves it; landmarks, roof plans and translucent
      // (tunnel) buildings keep a plain roof.
      final t2 = _tex2;
      final w = _whiteUv;
      for (var v = 2 * _nv; v < 2 * (painted == null ? rb : nv); v++) {
        t2[v] = w;
      }
      final textured = !plan && b.landmark == 0 && alpha == 255 && painted == null;
      for (var i = 0; i < n && painted == null; i++) {
        t2[2 * (rb + i)] = textured ? xy[2 * i] : w;
        t2[2 * (rb + i) + 1] = textured ? xy[2 * i + 1] : w;
      }
      if (textured) _anyRoof = true;
    }
    for (final (width, colour, uvx, uvy) in [
      if (band) (t.style.roofEdgeM, rc(pal.roofEdge!), rtu, rtv),
      if (neon != null) (look!.neonEdge, neon, fa?.layout.plainX ?? neonTexPx, fa?.layout.plainY ?? neonTexPx),
    ]) {
      // Inner band points are world metres; project them like the roof (scale s1 about the VP).
      final inner = roofBandOf(b, width);
      final edgeC = _shade(colour, 1, alpha);
      for (var i = 0; i < n; i++) {
        final j = _next(b.ringEnds, i);
        pos[2 * nv] = _top[2 * i];
        pos[2 * nv + 1] = _top[2 * i + 1];
        pos[2 * nv + 2] = _top[2 * j];
        pos[2 * nv + 3] = _top[2 * j + 1];
        pos[2 * nv + 4] = vpX + (inner[4 * i + 2] - vpX) * s1;
        pos[2 * nv + 5] = vpY + (inner[4 * i + 3] - vpY) * s1;
        pos[2 * nv + 6] = vpX + (inner[4 * i] - vpX) * s1;
        pos[2 * nv + 7] = vpY + (inner[4 * i + 1] - vpY) * s1;
        for (var k = 0; k < 4; k++) {
          tex[2 * (nv + k)] = uvx;
          tex[2 * (nv + k) + 1] = uvy;
          col[nv + k] = edgeC;
          _tex2[2 * (nv + k)] = _whiteUv;
          _tex2[2 * (nv + k) + 1] = _whiteUv;
        }
        idx[ni] = nv;
        idx[ni + 1] = nv + 1;
        idx[ni + 2] = nv + 2;
        idx[ni + 3] = nv;
        idx[ni + 4] = nv + 2;
        idx[ni + 5] = nv + 3;
        nv += 4;
        ni += 6;
      }
    }
    _nv = nv;
    _ni = ni;
    buildingsDrawn++;
  }

  /// The vertex after [i] in its ring (wrapping to the ring start).
  static int _next(Int32List ends, int i) {
    var start = 0;
    for (final end in ends) {
      if (i < end) return i + 1 < end ? i + 1 : start;
      start = end;
    }
    return i;
  }

  static const _white = ui.Color(0xFFFFFFFF);

  static ui.Color _nightWall(ui.Color c) {
    const w = ui.Color(Tokens.colorFacadeNightWall);
    return ui.Color.from(alpha: c.a, red: c.r * w.r, green: c.g * w.g, blue: c.b * w.b);
  }

  /// [c] × a light per channel (specs/citylook.md: the sun has a colour).
  static int _shade3(ui.Color c, double kr, double kg, double kb, int alpha) {
    int ch(double v) => (v * 255).clamp(0, 255).toInt();
    return alpha << 24 | ch(c.r * kr) << 16 | ch(c.g * kg) << 8 | ch(c.b * kb);
  }

  static int _shade(ui.Color c, double k, int alpha) {
    int ch(double v) => (v * 255 * k).clamp(0, 255).toInt();
    return alpha << 24 | ch(c.r) << 16 | ch(c.g) << 8 | ch(c.b);
  }

  void flush(ui.Canvas canvas, ui.Paint paint) {
    if (_ni == 0) return;
    final v = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(_pos, 0, _nv * 2),
      textureCoordinates: Float32List.sublistView(_tex, 0, _nv * 2),
      colors: Int32List.sublistView(_col, 0, _nv),
      indices: Uint16List.sublistView(_idx, 0, _ni),
    );
    canvas.drawVertices(v, ui.BlendMode.modulate, paint);
    v.dispose();
    drawCalls++;
    final rp = _roofPaint;
    if (rp != null && _anyRoof) {
      final pos = _pos;
      var x0 = double.infinity, y0 = double.infinity, x1 = -double.infinity, y1 = -double.infinity;
      for (var i = 0; i < 2 * _nv; i += 2) {
        final x = pos[i], y = pos[i + 1];
        if (x < x0) x0 = x;
        if (x > x1) x1 = x;
        if (y < y0) y0 = y;
        if (y > y1) y1 = y;
      }
      final r = ui.Vertices.raw(
        ui.VertexMode.triangles,
        Float32List.sublistView(_pos, 0, _nv * 2),
        textureCoordinates: Float32List.sublistView(_tex2, 0, _nv * 2),
        indices: Uint16List.sublistView(_idx, 0, _ni),
      );
      canvas.saveLayer(ui.Rect.fromLTRB(x0, y0, x1, y1), _multiply);
      // src, not dst: Impeller fails on dst with an image shader, texture coordinates and no
      // vertex colours.
      canvas.drawVertices(r, ui.BlendMode.src, rp);
      canvas.restore();
      r.dispose();
      drawCalls++;
    }
    _anyRoof = false;
    _nv = 0;
    _ni = 0;
  }
}

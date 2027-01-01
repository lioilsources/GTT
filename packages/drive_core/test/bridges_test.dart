import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show Rot, Vector2;
import 'package:world_engine/core.dart';

/// specs/terrain.md v3 "Konstrukce" (F-070) on the real packs: every named bridge crossed both
/// ways at cruise from the ground approach stays on the deck (port of the crossing part of
/// web/test/bridges.test.ts). Skipped when build/packs has no such pack (`citypack pull all`).

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

bool isStructure(RoadEdge e) => e.bridge || e.tunnel || e.layerFrom != 0 || e.layerTo != 0;

final bridges = <String, List<(String, bool Function(RoadEdge))>>{
  'prague': [
    for (final n in [
      'Mánesův most',
      'Čechův most',
      'most Legií',
      'Jiráskův most',
      'Palackého most',
      'Hlávkův most',
      'Štefánikův most',
      'Libeňský most',
      'Nuselský most',
    ])
      (n, (RoadEdge e) => e.name == n),
  ],
  'nyc': [
    ('Brooklyn Bridge', (e) => e.name == 'Brooklyn Bridge'),
    ('Manhattan Bridge (Canal Street)', (e) => e.name == 'Canal Street' && isStructure(e) && e.length > 1000),
    ('Williamsburg Bridge', (e) => e.name == 'Williamsburg Bridge'),
    ('Queensboro Bridge upper', (e) => e.name == 'Ed Koch Queensboro Bridge Upper Level'),
    ('Queensboro Bridge lower', (e) => e.name == 'Ed Koch Queensboro Bridge Lower Level'),
  ],
  'istanbul': [
    ('Bosphorus Bridge', (e) => e.name == '15 Temmuz Şehitler Köprüsü' && e.bridge),
    ('Galata Bridge', (e) => e.name == 'Galata Köprüsü'),
    ('Atatürk Bridge', (e) => RegExp(r'^Atatürk (Bridge|Köprüsü)$').hasMatch(e.name)),
  ],
  // Rio (M10): the Laranjeiras viaduct by the Santa Bárbara tunnel.
  'rio': [('Viaduto Engenheiro Noronha', (e) => e.name == 'Viaduto Engenheiro Noronha' && e.bridge)],
};

class Route {
  Route(this.pts, this.s0, this.s1, this.chain, this.startsOnGround) : cum = _cumOf(pts);
  final List<double> pts;
  final List<double> cum;
  final double s0, s1;
  final Set<int> chain;
  bool startsOnGround;

  double get length => cum.last;

  static List<double> _cumOf(List<double> p) {
    final c = [0.0];
    for (var i = 2; i < p.length; i += 2) {
      c.add(c.last + math.sqrt(math.pow(p[i] - p[i - 2], 2) + math.pow(p[i + 1] - p[i - 1], 2)));
    }
    return c;
  }

  Route reversed() {
    final p = <double>[];
    for (var i = pts.length - 2; i >= 0; i -= 2) {
      p.addAll([pts[i], pts[i + 1]]);
    }
    return Route(p, length - s1, length - s0, chain, false);
  }

  ({double x, double y, double dir}) at(double s, double off) {
    s = s.clamp(0.0, length);
    var i = 0;
    while (i < cum.length - 2 && cum[i + 1] < s) {
      i++;
    }
    final ax = pts[2 * i], ay = pts[2 * i + 1], bx = pts[2 * i + 2], by = pts[2 * i + 3];
    var l = cum[i + 1] - cum[i];
    if (l == 0) l = 1;
    final t = (s - cum[i]) / l;
    final dx = (bx - ax) / l, dy = (by - ay) / l;
    return (x: ax + (bx - ax) * t + dy * off, y: ay + (by - ay) * t - dx * off, dir: math.atan2(by - ay, bx - ax));
  }

  double project(double x, double y, double a, double b) {
    var best = double.infinity, bs = a;
    for (var i = 0; i + 1 < cum.length; i++) {
      if (cum[i + 1] < a || cum[i] > b) continue;
      final ax = pts[2 * i], ay = pts[2 * i + 1], bx = pts[2 * i + 2], by = pts[2 * i + 3];
      final dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy;
      final t = l2 == 0 ? 0.0 : (((x - ax) * dx + (y - ay) * dy) / l2).clamp(0.0, 1.0);
      final d = math.sqrt(math.pow(ax + dx * t - x, 2) + math.pow(ay + dy * t - y, 2));
      if (d < best) {
        best = d;
        bs = cum[i] + math.sqrt(l2) * t;
      }
    }
    return bs;
  }
}

typedef Step = ({RoadEdge e, int from});

Route buildRoute(City city, String label, bool Function(RoadEdge) pick) {
  final g = city.graph;
  final set = g.edges.where((e) => pick(e) && !e.tunnel).toList();
  expect(set, isNotEmpty, reason: '$label: edges in the pack');
  double nx(int n) => g.nodeXY[2 * n];
  double ny(int n) => g.nodeXY[2 * n + 1];
  final adj = <int, List<({RoadEdge e, int o})>>{};
  for (final e in set) {
    (adj[e.from] ??= []).add((e: e, o: e.to));
    (adj[e.to] ??= []).add((e: e, o: e.from));
  }
  // The two chain ends farthest apart that are connected: one carriageway across.
  final ends = [for (final n in adj.keys) if (adj[n]!.length == 1) n];
  final cand = ends.length >= 2 ? ends : adj.keys.toList();
  ({int a, int b, Map<int, ({RoadEdge e, int p})?> prev})? best;
  var bd = -1.0;
  for (final a in cand) {
    final prev = <int, ({RoadEdge e, int p})?>{a: null};
    final q = Queue<int>()..add(a);
    while (q.isNotEmpty) {
      final n = q.removeFirst();
      for (final x in adj[n]!) {
        if (!prev.containsKey(x.o)) {
          prev[x.o] = (e: x.e, p: n);
          q.add(x.o);
        }
      }
    }
    for (final z in cand) {
      final d = math.sqrt(math.pow(nx(a) - nx(z), 2) + math.pow(ny(a) - ny(z), 2));
      if (z != a && prev.containsKey(z) && d > bd) {
        bd = d;
        best = (a: a, b: z, prev: prev);
      }
    }
  }
  expect(best, isNotNull, reason: '$label: a chain');
  final chain = <Step>[];
  for (var n = best!.b; best.prev[n] != null; n = best.prev[n]!.p) {
    chain.insert(0, (e: best.prev[n]!.e, from: best.prev[n]!.p));
  }
  final used = {for (final c in chain) c.e.index};
  List<Step> extend(int node, double dx0, double dy0) {
    final out = <Step>[];
    var len = 0.0, cur = node, dx = dx0, dy = dy0, ground = false;
    while ((len < 100 || !ground) && len < 800) {
      RoadEdge? p;
      var pd = -2.0;
      for (final ei in g.nodeEdges[cur]) {
        final e = g.edges[ei];
        if (used.contains(e.index) || e.tunnel || e.stairs) continue;
        final o = e.from == cur ? e.to : e.from;
        var l = math.sqrt(math.pow(nx(o) - nx(cur), 2) + math.pow(ny(o) - ny(cur), 2));
        if (l == 0) l = 1;
        final d = ((nx(o) - nx(cur)) * dx + (ny(o) - ny(cur)) * dy) / l - (e.kept ? 0 : 0.5);
        if (d > pd) {
          pd = d;
          p = e;
        }
      }
      if (p == null || pd < 0.3) break;
      used.add(p.index);
      final o = p.from == cur ? p.to : p.from;
      out.add((e: p, from: cur));
      len += p.length;
      var l = math.sqrt(math.pow(nx(o) - nx(cur), 2) + math.pow(ny(o) - ny(cur), 2));
      if (l == 0) l = 1;
      dx = (nx(o) - nx(cur)) / l;
      dy = (ny(o) - ny(cur)) / l;
      ground = !isStructure(p);
      cur = o;
    }
    return out;
  }

  final first = chain.first, last = chain.last;
  final a = first.from, a1 = first.e.from == a ? first.e.to : first.e.from;
  final z1 = last.e.from == last.from ? last.e.to : last.e.from, z0 = last.from;
  final pre = [
    for (final c in extend(a, nx(a) - nx(a1), ny(a) - ny(a1))) (e: c.e, from: c.e.from == c.from ? c.e.to : c.e.from),
  ].reversed.toList();
  final post = extend(z1, nx(z1) - nx(z0), ny(z1) - ny(z0));
  final pts = <double>[];
  var s0 = 0.0, s1 = 0.0;
  final all = [...pre, ...chain, ...post];
  for (var k = 0; k < all.length; k++) {
    final c = all[k];
    if (k == pre.length) s0 = Route._cumOf(pts).last;
    final n = c.e.pointCount;
    for (var i = pts.isEmpty ? 0 : 1; i < n; i++) {
      final j = c.from == c.e.from ? i : n - 1 - i;
      pts.addAll([c.e.pts[2 * j], c.e.pts[2 * j + 1]]);
    }
    if (k == pre.length + chain.length - 1) s1 = Route._cumOf(pts).last;
  }
  final startEdge = (pre.isNotEmpty ? pre.first : chain.first).e;
  return Route(pts, s0, s1, {for (final c in chain) c.e.index}, !isStructure(startEdge));
}

final _chunks = <String, ChunkData>{};

Future<void> loadAround(DriveWorld d, City city, PackSource src, Route r, {double pad = 200}) async {
  final cm = city.chunkM;
  var x0 = double.infinity, x1 = -double.infinity, y0 = double.infinity, y1 = -double.infinity;
  for (var i = 0; i < r.pts.length; i += 2) {
    x0 = math.min(x0, r.pts[i]);
    x1 = math.max(x1, r.pts[i]);
    y0 = math.min(y0, r.pts[i + 1]);
    y1 = math.max(y1, r.pts[i + 1]);
  }
  for (final ch in city.manifest.chunks) {
    if ((ch.x + 1) * cm < x0 - pad || ch.x * cm > x1 + pad || (ch.y + 1) * cm < y0 - pad || ch.y * cm > y1 + pad) continue;
    final k = '${city.id}/${ch.x}_${ch.y}';
    d.addChunk(_chunks[k] ??= prepareChunk(await src.read(chunkPath(ch.x, ch.y))));
  }
}

typedef CrossResult = ({bool finished, int rescues, int falls, int treeHits, bool crossed, int deckLost, double maxGap});

/// Drives [r] from where the car is, a lane [off] metres right of the axis; on the bridge chain
/// [railOff] (null = the lane) and for 25 m in the middle 2 m through the railing (it holds).
CrossResult drive(DriveWorld d, Route r, double speed, double off, [double? railOff]) {
  final b = d.tuning.bench, len = r.length;
  final path = RoutePath(Float64List.fromList(r.pts), 1);
  var s = r.project(d.car.x, d.car.y, 0, len);
  var rescues = 0, falls = 0, treeHits = 0, deckLost = 0, crossed = false, maxGap = 0.0;
  bool inWindow() => s > r.s0 - 60 && s < r.s1 + 60;
  final mid = (r.s0 + r.s1) / 2;
  double offAt(double q) {
    // The railing is there where the deck is (the car on a structure layer), not at the ramp foot.
    if (railOff == null || q < r.s0 + 20 || q > r.s1 - 20 || d.car.layer == 0) return off;
    return q > mid && q < mid + 25 ? railOff + 2 : railOff;
  }

  d.onRescue = (_) {
    if (inWindow()) rescues++;
  };
  d.beforeStep = (_) {
    final car = d.car;
    s = r.project(car.x, car.y, s - 30, s + 60);
    final q = s + b.lookaheadM + b.lookaheadPerMps * car.speed;
    final tg = r.at(q, offAt(q));
    var e = math.atan2(tg.y - car.y, tg.x - car.x) - car.heading;
    while (e > math.pi) {
      e -= 2 * math.pi;
    }
    while (e < -math.pi) {
      e += 2 * math.pi;
    }
    d.input
      ..reset()
      ..steer = (-b.steerGain * e).clamp(-1.0, 1.0)
      ..boost = speed > d.tuning.speedMps.topDefault - 1;
    final turn = path.maxTurn(s, s + b.cornerLookaheadM + 1.5 * car.speed);
    if (turn > b.cornerTurnRad) {
      final want = turn > 1.2 ? b.cornerSpeedMps : math.max(b.cornerSpeedMps, 15.0);
      d.input
        ..brake = ((car.speed - want) * b.brakePerMps).clamp(0.0, 1.0)
        ..boost = false;
    }
  };
  var t = 0.0;
  final limit = len / (speed * 0.5) + 10;
  while (t < limit && s < len - 15) {
    final f0 = d.water.falls, h0 = d.trees.hits;
    d.update(1 / 60);
    if (inWindow()) {
      falls += d.water.falls - f0;
      treeHits += d.trees.hits - h0;
    }
    t += 1 / 60;
    if (s >= r.s1) crossed = true;
    final h = d.layers.hit;
    if (h != null && r.chain.contains(h.edge.index)) {
      // Beside the carriageway of an approach on a slope the car may hop: no gap of the bridge.
      if (h.dist <= h.edge.width / 2) maxGap = math.max(maxGap, d.jump.gap);
      // On the deck: its surface (terrain packs) or its layer (flat packs).
      final lost = d.terrain.enabled && h.edge.z != null ? d.rideEdge == null : d.car.layer == 0 && h.edge.drawLayer != 0;
      if (isStructure(h.edge) && h.dist <= h.edge.width / 2 - 1 && lost) deckLost++;
    }
  }
  d.beforeStep = null;
  d.onRescue = null;
  return (
    finished: s >= len - 15,
    rescues: rescues,
    falls: falls,
    treeHits: treeHits,
    crossed: crossed,
    deckLost: deckLost,
    maxGap: maxGap,
  );
}

({double x, double y, double dir}) startAt(City city, Route r, double off) {
  final p = r.at(math.max(0, r.s0 - 100), off);
  final h = city.graph.nearest(p.x, p.y, maxDist: 15);
  return h != null && !isStructure(h.edge) ? p : r.at(0, off);
}

void main() {
  setUpAll(initializeForge2D);
  final yaml = File('../../content/tuning.yaml').readAsStringSync();
  final sedan = parseCarSpec(File('../../content/cars/sedan_regent.json').readAsStringSync());
  const speed = 25.0;
  Tuning tuningAt() {
    final t = Tuning.fromYaml(yaml);
    t.speedMps.cruise = speed;
    t.speedMps.topDefault = math.max(t.speedMps.topDefault, speed);
    t.traffic.enabled = false;
    t.trams.enabled = false;
    return t;
  }

  for (final id in bridges.keys) {
    final root = '../../build/packs/$id/';
    final have = File('${root}manifest.pb').existsSync();
    group('$id: bridge crossings on the real pack (specs/terrain.md v3)', () {
      City? city;
      final src = _FilePack(root);
      setUpAll(() async {
        if (have) city = await City.load(src);
      });
      // One crossing in direction [rev] from the ground approach; a deck ending at the pack edge
      // is driven up the other way first and back after a U-turn, as a player would.
      Future<(CrossResult, double)> cross(String label, bool Function(RoadEdge) pick, bool rev, [double? railOff]) async {
        final c = city!;
        expect(c.terrain.enabled, isTrue, reason: 'the bundled packs carry heights');
        final fwd = buildRoute(c, label, pick), back = fwd.reversed();
        final p0 = back.at(0, 0);
        final h0 = c.graph.nearest(p0.x, p0.y, maxDist: 15);
        back.startsOnGround = h0 != null && !isStructure(h0.edge);
        final r = rev ? back : fwd, other = rev ? fwd : back;
        final d = DriveWorld(city: c, spec: sedan, tuning: tuningAt());
        await loadAround(d, c, src, fwd);
        if (!r.startsOnGround) {
          // Up the other way first, then a U-turn at the end of the deck.
          final p = startAt(c, other, 2);
          d.spawn(p.x, p.y, p.dir);
          final up = drive(d, other, speed, 2);
          expect(up.finished, isTrue, reason: '$label: way up for the U-turn');
          final body = d.car.body;
          body.linearVelocity = Vector2.zero();
          body.setTransform(body.position.clone(), Rot.fromAngle(body.angle + math.pi));
        } else {
          final p = startAt(c, r, 2);
          d.spawn(p.x, p.y, p.dir);
          final v0 = math.min(speed, 15.0);
          d.car.body.linearVelocity = Vector2(math.cos(p.dir) * v0, math.sin(p.dir) * v0);
        }
        final res = drive(d, r, speed, 2, railOff);
        final clear = d.tuning.terrain.pipeline.bridgeMinClearM;
        d.dispose();
        return (res, clear);
      }

      for (final (label, pick) in bridges[id]!) {
        for (final rev in [false, true]) {
          test('$label ${rev ? 'back' : 'there'} at $speed m/s', () async {
            final (res, clear) = await cross(label, pick, rev);
            expect(res.finished, isTrue, reason: '$label $res');
            expect(res.rescues, 0, reason: '$label $res');
            expect(res.falls, 0, reason: '$label $res');
            expect(res.treeHits, 0, reason: '$label $res');
            expect(res.deckLost, 0, reason: '$label $res');
            expect(res.maxGap, lessThan(clear), reason: '$label $res');
          }, skip: have ? false : 'no build/packs/$id', timeout: const Timeout(Duration(minutes: 2)));
        }
        // Along the railing (web/test/bridges.test.ts): the body edge at the rail of the narrowest
        // structure edge of the chain, 2 m through it for 25 m in the middle.
        test('$label along the railing', () async {
          final route = buildRoute(city!, label, pick);
          var w = double.infinity;
          for (final ei in route.chain) {
            final e = city!.graph.edges[ei];
            if (isStructure(e)) w = math.min(w, e.width);
          }
          final (res, clear) = await cross(label, pick, false, w / 2 - 2);
          expect(res.falls, 0, reason: '$label $res');
          expect(res.treeHits, 0, reason: '$label $res');
          expect(res.deckLost, 0, reason: '$label $res');
          expect(res.maxGap, lessThan(clear), reason: '$label $res');
        }, skip: label == 'Bosphorus Bridge' ? 'M30: thrown off the hillside before the bridge (web/test/bridges.test.ts noRail)' : have ? false : 'no build/packs/$id', timeout: const Timeout(Duration(minutes: 2)));
      }
    });
  }
}

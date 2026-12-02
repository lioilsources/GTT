import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:world_engine/world_engine.dart';

/// A name on the phone Map: water along its axis, parks at a point (specs/nature.md "mapa v telefonu").
class MapLabel {
  MapLabel(this.name, this.x, this.y, this.angle, this.water, this.area);
  final String name;
  final double x, y;

  /// Axis direction (radians, world), 0 for a point label.
  final double angle;
  final bool water;
  final double area;
}

/// Midpoint of a polyline by length and its direction there.
(double, double, double) axisMid(List<double> a) {
  final n = a.length >> 1;
  if (n <= 1) return (a.isEmpty ? 0 : a[0], a.length < 2 ? 0 : a[1], 0);
  var total = 0.0;
  for (var i = 1; i < n; i++) {
    total += math.sqrt(math.pow(a[2 * i] - a[2 * i - 2], 2) + math.pow(a[2 * i + 1] - a[2 * i - 1], 2));
  }
  var acc = 0.0;
  for (var i = 1; i < n; i++) {
    final ax = a[2 * i - 2], ay = a[2 * i - 1], bx = a[2 * i], by = a[2 * i + 1];
    final l = math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));
    if (acc + l >= total / 2 && l > 0) {
      final k = (total / 2 - acc) / l;
      return (ax + (bx - ax) * k, ay + (by - ay) * k, math.atan2(by - ay, bx - ax));
    }
    acc += l;
  }
  return (a[0], a[1], 0);
}

/// Water and parks of the whole city for the phone Map (specs/nature.md "mapa v telefonu"): fills
/// from the lod tiles (water as one surface, wood and parkland masses), names from the chunks'
/// labels, biggest first. Loaded once in the background when the Map first opens. Port of
/// web/src/phone/mapNature.ts.
class MapNatureSource extends ChangeNotifier {
  MapNatureSource(this.city, this.source);

  final City city;
  final PackSource source;

  /// Water triangles, interleaved metres (x0, y0, x1, y1, x2, y2 per triangle).
  final water = <Float32List>[];

  /// Mass outlines (all rings, `ends` exclusive vertex ends per ring), metres.
  final wood = <({Float32List xy, List<int> ends})>[];
  final park = <({Float32List xy, List<int> ends})>[];

  /// Unique names sorted by area, biggest first.
  List<MapLabel> labels = const [];

  /// Bumped while data arrives (the map rebuilds its fill).
  int version = 0;

  bool _started = false;
  bool _disposed = false;
  final _names = <String, MapLabel>{};

  /// Starts the background load (idempotent); a pack without nature has nothing to load.
  void start() {
    if (_started || city.manifest.natureVersion <= 0) return;
    _started = true;
    unawaited(_loadLods().then((_) => _loadLabels()));
  }

  void _changed() {
    version++;
    if (!_disposed) notifyListeners();
  }

  Future<void> _loadLods() async {
    for (final r in city.manifest.lods) {
      if (_disposed) return;
      try {
        final l = decodeLod(await source.read('lod/${r.x}_${r.y}.pb'));
        for (final w in l.water) {
          final out = Float32List(w.indices.length * 2);
          for (var i = 0; i < w.indices.length; i++) {
            out[2 * i] = w.vertices[2 * w.indices[i]] / 10;
            out[2 * i + 1] = w.vertices[2 * w.indices[i] + 1] / 10;
          }
          water.add(out);
        }
        for (final m in l.masses) {
          if (m.kind == LodKind.LOD_BLOCK) continue;
          final g = (
            xy: Float32List.fromList([for (final v in m.rings) v / 10]),
            ends: m.ringEnds.isNotEmpty ? [...m.ringEnds] : [m.rings.length >> 1],
          );
          (m.kind == LodKind.LOD_WOOD ? wood : park).add(g);
        }
        _changed();
      } catch (_) {
        // A missing tile only leaves a gap on the map.
      }
    }
  }

  Future<void> _loadLabels() async {
    var sinceSort = 0;
    for (final r in city.manifest.chunks) {
      if (_disposed) return;
      try {
        final c = decodeChunk(await source.read(chunkPath(r.x, r.y)));
        var changed = false;
        for (final l in c.labels) {
          if (l.name.isEmpty || l.axis.length < 2) continue;
          final prev = _names[l.name];
          if (prev != null && prev.area >= l.areaM2) continue;
          final (x, y, a) = axisMid([for (final v in l.axis) v / 10]);
          _names[l.name] = MapLabel(l.name, x, y, l.water ? a : 0, l.water, l.areaM2.toDouble());
          changed = true;
        }
        if (changed && ++sinceSort >= 25) {
          _sort();
          sinceSort = 0;
        }
      } catch (_) {
        // Skipped; the name may come from another chunk of the same body.
      }
    }
    _sort();
  }

  void _sort() {
    labels = [..._names.values]..sort((a, b) => b.area != a.area ? b.area.compareTo(a.area) : a.name.compareTo(b.name));
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Label size (px) by area: ≥ 1 km² 12, ≥ 10 ha 11, else 10 (as client W).
double mapLabelPx(double area) => area >= 1000000 ? 12 : (area >= 100000 ? 11 : 10);

import 'dart:math' as math;

import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Interpolation of a peer car (specs/coop.md v4 "Prokládání", P1): a short queue of poses by the
/// unwrapped sender clock, drawn interp_ms in the past, dead-reckoned over short gaps, faded and
/// hidden over long ones; corrections of the target are smoothed. Port of web/src/coop/interp.ts.

/// One received pose in game units (metres, radians CCW from east, m/s); t = Pose.t_ms.
class PoseIn {
  const PoseIn({
    required this.x,
    required this.y,
    required this.heading,
    required this.speed,
    required this.layer,
    required this.t,
  });
  final double x, y, heading, speed;
  final int layer, t;
}

class _Item {
  _Item(this.u, this.x, this.y, this.h, this.v, this.layer);
  final int u;
  final double x, y, h, v;
  final int layer;
}

/// The interpolation numbers of TuningCoop.
class InterpTuning {
  const InterpTuning({
    required this.interpMs,
    required this.extrapolateMs,
    required this.fadeAfterMs,
    required this.driftMsPerS,
    required this.queueMax,
    required this.correctRate,
    required this.snapM,
    required this.fadedAlpha,
  });
  factory InterpTuning.of(TuningCoop c) => InterpTuning(
    interpMs: c.interpMs,
    extrapolateMs: c.extrapolateMs,
    fadeAfterMs: c.fadeAfterMs,
    driftMsPerS: c.driftMsPerS,
    queueMax: c.queueMax,
    correctRate: c.correctRate,
    snapM: c.snapM,
    fadedAlpha: c.fadedAlpha,
  );
  final int interpMs, extrapolateMs, fadeAfterMs, queueMax;
  final double driftMsPerS, correctRate, snapM, fadedAlpha;
}

double _wrapPi(double a) {
  a = (a + math.pi) % (2 * math.pi);
  if (a < 0) a += 2 * math.pi;
  return a - math.pi;
}

/// Half the range of Pose.t_ms (ms): a longer gap in arrivals resets the track (v4).
const halfClockMs = 32767;

class PeerTrack {
  PeerTrack(this._t);

  final InterpTuning _t;
  final List<_Item> _q = [];
  int? _lastU;
  double _iv = 0;
  double _off = 0;
  double _offAt = 0;
  double _arrivedAt = 0;
  double _tx = 0, _ty = 0, _tvx = 0, _tvy = 0, _ex = 0, _ey = 0;
  bool _fresh = true;

  /// Drawn pose of the last sample.
  double x = 0, y = 0, heading = 0, speed = 0;
  int layer = 0;

  /// 0 = hidden, faded_alpha, or 1.
  double alpha = 0;
  bool get visible => alpha > 0;

  /// Poses received (tests, debug).
  int received = 0;

  /// v8 (derby between people): the last pose as it came and its local arrival time (ms).
  PoseIn? latest;
  double latestAt = double.negativeInfinity;

  /// A pose arrived at local time nowMs.
  void push(PoseIn p, double nowMs) {
    latest = p;
    latestAt = nowMs;
    if (_lastU != null && nowMs - _arrivedAt > halfClockMs) {
      _q.clear();
      _lastU = null;
      _iv = 0;
      _fresh = true;
    }
    _arrivedAt = nowMs;
    final first = _lastU == null;
    final u = first ? p.t : unwrap16(_lastU!, p.t);
    if (!first && u > _lastU!) _iv = _iv == 0 ? (u - _lastU!).toDouble() : _iv * 0.8 + (u - _lastU!) * 0.2;
    _lastU = u;
    received++;
    final d = nowMs - u;
    if (first) {
      _off = d;
    } else {
      _off = math.min(_off + _t.driftMsPerS * (nowMs - _offAt) / 1000, d);
    }
    _offAt = nowMs;
    var i = _q.length;
    while (i > 0 && _q[i - 1].u > u) {
      i--;
    }
    if (i > 0 && _q[i - 1].u == u) return;
    _q.insert(i, _Item(u, p.x, p.y, p.heading, p.speed, p.layer));
    while (_q.length > _t.queueMax) {
      _q.removeAt(0);
    }
  }

  /// Writes the drawn pose for local time nowMs (dt = seconds since the last sample).
  void sample(double nowMs, double dt) {
    final q = _q, t = _t;
    if (q.isEmpty) {
      alpha = 0;
      return;
    }
    final r = nowMs - _off - t.interpMs;
    double px, py, h, v;
    int ly;
    var a = 1.0;
    final last = q.last;
    final ext = math.max(t.extrapolateMs.toDouble(), 1.25 * _iv);
    final fade = math.max(t.fadeAfterMs.toDouble(), 2.5 * _iv);
    if (r >= last.u) {
      final g = r - last.u;
      final e = math.min(g, ext) / 1000;
      px = last.x + math.cos(last.h) * last.v * e;
      py = last.y + math.sin(last.h) * last.v * e;
      h = last.h;
      v = g > ext ? 0 : last.v;
      ly = last.layer;
      if (g >= fade) {
        a = 0;
      } else if (g > ext) {
        a = t.fadedAlpha;
      }
    } else if (r <= q.first.u) {
      final f = q.first;
      px = f.x;
      py = f.y;
      h = f.h;
      v = f.v;
      ly = f.layer;
    } else {
      var i = q.length - 2;
      while (i > 0 && q[i].u > r) {
        i--;
      }
      final p0 = q[i], p1 = q[i + 1];
      final f = (r - p0.u) / (p1.u - p0.u);
      px = p0.x + (p1.x - p0.x) * f;
      py = p0.y + (p1.y - p0.y) * f;
      h = p0.h + _wrapPi(p1.h - p0.h) * f;
      v = p0.v + (p1.v - p0.v) * f;
      ly = f < 0.5 ? p0.layer : p1.layer;
    }
    if (a == 0) {
      alpha = 0;
      _fresh = true;
      return;
    }
    if (_fresh || math.sqrt((px - _tx) * (px - _tx) + (py - _ty) * (py - _ty)) > t.snapM) {
      _ex = _ey = 0;
      _fresh = false;
    } else {
      final jx = px - (_tx + _tvx * dt), jy = py - (_ty + _tvy * dt);
      _ex -= jx;
      _ey -= jy;
      final k = math.exp(-t.correctRate * dt);
      _ex *= k;
      _ey *= k;
    }
    _tx = px;
    _ty = py;
    _tvx = math.cos(h) * v;
    _tvy = math.sin(h) * v;
    x = px + _ex;
    y = py + _ey;
    heading = h;
    speed = v;
    layer = ly;
    alpha = a;
  }
}

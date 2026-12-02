import 'dart:math' as math;
import 'dart:typed_data';

import 'package:rules_core/rules_core.dart';

import 'interp.dart';
import 'rules.dart';

/// Simulations of Spolu without a server: the interpolation scenario (scenarios/coop/interp_jitter.json,
/// P1) and made-up cars for measuring. Pure; port of web/src/coop/sim.ts.

class Segment {
  const Segment(this.t, this.speedMps, this.turnDps);
  factory Segment.fromJson(Map<String, Object?> j) =>
      Segment((j['t'] as num).toDouble(), (j['speed_mps'] as num).toDouble(), (j['turn_dps'] as num).toDouble());
  final double t, speedMps, turnDps;
}

/// A car driving a looping program of segments (speed eased by accel, constant turn rate).
class ProgramDriver {
  ProgramDriver(this.segs, this.loopS, this.accel);
  final List<Segment> segs;
  final double loopS, accel;
  double x = 0, y = 0, h = 0, v = 0;

  void step(double tS, double dt) {
    final lt = tS % loopS;
    var seg = segs.first;
    for (final s in segs) {
      if (s.t <= lt) seg = s;
    }
    final dv = seg.speedMps - v;
    v += dv.sign * math.min(dv.abs(), accel * dt);
    if (v > 0.1) h += seg.turnDps * math.pi / 180 * dt;
    x += math.cos(h) * v * dt;
    y += math.sin(h) * v * dt;
  }
}

/// Quantises a pose like the wire does (dm, 1024 heading units, cm/s, 16-bit ms).
PoseIn wirePose(double x, double y, double h, double v, int layer, double tMs) => PoseIn(
  x: (x * 10).round() / 10,
  y: (y * 10).round() / 10,
  heading: headingRad(headingUnits(h)),
  speed: (v * 100).round() / 100,
  layer: layer,
  t: ((tMs.round() % 65536) + 65536) % 65536,
);

class ScenarioResult {
  ScenarioResult(this.jumps, this.jumpsPerMin, this.meanErrorM, this.maxErrorM, this.frames, this.sent, this.lost);
  final int jumps, frames, sent, lost;
  final double jumpsPerMin, meanErrorM, maxErrorM;
  Map<String, num> toJson() => {
    'jumps': jumps,
    'jumps_per_min': jumpsPerMin,
    'mean_error_m': meanErrorM,
    'max_error_m': maxErrorM,
    'frames': frames,
    'sent': sent,
    'lost': lost,
  };
}

class _Flight {
  _Flight(this.at, this.p);
  final double at;
  final PoseIn p;
}

/// Runs the interpolation scenario (same procedure as W, see specs/coop.md "Scénář").
ScenarioResult runScenario(List<Map<String, Object?>> inputs, InterpTuning tun, double jumpM) {
  final cfg = inputs.first;
  num n(String k) => cfg[k] as num;
  final rng = Prng(n('seed').toInt());
  final drv = ProgramDriver(inputs.map(Segment.fromJson).toList(), n('loop_s').toDouble(), n('accel_mps2').toDouble());
  final track = PeerTrack(tun);
  final total = (n('duration_s') * 1000).toInt();
  final tx = Float32List(total + 1), ty = Float32List(total + 1);
  final inflight = <_Flight>[];
  final sendEvery = 1000 / n('send_hz');
  const senderClock = 40000;
  double nextSend = 0;
  var sent = 0, lost = 0;
  for (var ms = 0; ms <= total; ms++) {
    tx[ms] = drv.x;
    ty[ms] = drv.y;
    if (ms >= nextSend) {
      nextSend += sendEvery;
      sent++;
      final drop = rng.nextU32() / 4294967296 < n('loss');
      final delay = n('base_ms') + rng.nextU32() / 4294967296 * n('jitter_ms');
      if (drop) {
        lost++;
      } else {
        inflight.add(_Flight(ms + delay, wirePose(drv.x, drv.y, drv.h, drv.v, 0, (senderClock + ms).toDouble())));
      }
    }
    drv.step(ms / 1000, 0.001);
  }
  inflight.sort((a, b) => a.at.compareTo(b.at));
  final frame = 1000 / n('fps');
  var k = 0, jumps = 0, frames = 0;
  double errSum = 0, errMax = 0, px = 0, py = 0;
  var had = false;
  for (double now = 0; now <= total; now += frame) {
    while (k < inflight.length && inflight[k].at <= now) {
      track.push(inflight[k++].p, now);
    }
    track.sample(now, frame / 1000);
    if (!track.visible) {
      had = false;
      continue;
    }
    final step = math.sqrt((track.x - px) * (track.x - px) + (track.y - py) * (track.y - py));
    if (had && step - track.speed * (frame / 1000) > jumpM) jumps++;
    px = track.x;
    py = track.y;
    had = true;
    final tt = (now - n('base_ms') - tun.interpMs).round();
    if (now < 1000 || tt < 0) continue;
    final dx = track.x - tx[tt], dy = track.y - ty[tt];
    final e = math.sqrt(dx * dx + dy * dy);
    errSum += e;
    errMax = math.max(errMax, e);
    frames++;
  }
  return ScenarioResult(
    jumps,
    jumps / (n('duration_s') / 60),
    frames > 0 ? errSum / frames : 0,
    errMax,
    frames,
    sent,
    lost,
  );
}

class _Queued {
  _Queued(this.at, this.i, this.p);
  final double at;
  final int i;
  final PoseIn p;
}

/// N made-up peers circling a centre, each fed through a jittery link (debug, measurement).
class SimPeers {
  SimPeers(int n, double cx, double cy, double radius, InterpTuning tun, this.sendHz) {
    for (var i = 0; i < n; i++) {
      final v = 12 + 6 * i / math.max(1, n - 1);
      final d = ProgramDriver([Segment(0, v, v / radius * 180 / math.pi)], 1e9, 100);
      final a = 2 * math.pi * i / n;
      d.x = cx + math.cos(a) * radius;
      d.y = cy + math.sin(a) * radius;
      d.h = a + math.pi / 2;
      d.v = v;
      _drivers.add(d);
      tracks.add(PeerTrack(tun));
    }
  }

  final int sendHz;
  final List<PeerTrack> tracks = [];
  final List<ProgramDriver> _drivers = [];
  final List<_Queued> _queue = [];
  final Prng _rng = Prng(11);
  double _next = 0;
  double _last = -1;

  void update(double nowMs, double dt) {
    if (_last < 0) _last = nowMs;
    final step = math.min(nowMs - _last, 200) / 1000;
    _last = nowMs;
    for (final d in _drivers) {
      d.step(0, step);
    }
    if (nowMs >= _next) {
      _next = nowMs + 1000 / sendHz;
      for (var i = 0; i < _drivers.length; i++) {
        final d = _drivers[i];
        if (_rng.nextU32() / 4294967296 < 0.05) continue;
        _queue.add(_Queued(nowMs + 60 + _rng.nextU32() / 4294967296 * 150, i, wirePose(d.x, d.y, d.h, d.v, 0, nowMs)));
      }
    }
    for (var j = _queue.length - 1; j >= 0; j--) {
      final e = _queue[j];
      if (e.at > nowMs) continue;
      tracks[e.i].push(e.p, nowMs);
      _queue.removeAt(j);
    }
    for (final t in tracks) {
      t.sample(nowMs, dt);
    }
  }
}

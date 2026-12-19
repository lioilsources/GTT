import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';

/// Races, P0 (specs/race.md v1): one race per city as a pure state machine (phases, entries, grid,
/// checkpoints, laps, server bounds, standings), computer drivers on rails (`aiPos`) and the derby.
/// Integers only (`~/` truncates toward zero like Go). Replays vectors/race.json, recorded by the
/// Go reference (server/coop/internal/race).
const raceSpecVersion = 2;

int _isqrt(int n) => n <= 0 ? 0 : math.sqrt(n.toDouble()).floor();
int _mod(int a, int n) => ((a % n) + n) % n;

int _i(Object? v) => v is int ? v : (v is double ? v.toInt() : 0);
List<int> _il(Object? v) => [for (final x in (v as List? ?? const [])) _i(x)];

/// The track input of specs/race.md "Trať" (from races.pb `Race`).
class RaceTrack {
  const RaceTrack({required this.pts, required this.layers, required this.cps, required this.laps});

  factory RaceTrack.fromJson(Map<String, Object?> j) =>
      RaceTrack(pts: _il(j['pts']), layers: _il(j['layers']), cps: _il(j['cps']), laps: _i(j['laps']));

  /// Closed polyline of one lap in dm: x0, y0, x1, y1, … (a closing duplicate point is dropped).
  final List<int> pts;

  /// Layer per point (−1 tunnel, 0 ground, +1 bridge).
  final List<int> layers;

  /// Checkpoint distances from the start line in dm (Checkpoint.s_dm), cps[0] = 0.
  final List<int> cps;
  final int laps;
}

class RaceAiConfig {
  RaceAiConfig.fromJson(Map<String, Object?> j)
    : sampleDm = _i(j['sampleDm']),
      laneDm = _i(j['laneDm']),
      topDms = _il(j['topDms']),
      latDms2 = _il(j['latDms2']),
      accDms2 = _il(j['accDms2']),
      brakeDms2 = _il(j['brakeDms2']),
      paceSpreadPm = _i(j['paceSpreadPm']),
      reactMs = _il(j['reactMs']),
      slips = _i(j['slips']),
      slipMs = _il(j['slipMs']),
      slipDm = _i(j['slipDm']);

  final int sampleDm, laneDm, paceSpreadPm, slips, slipDm;
  final List<int> topDms, latDms2, accDms2, brakeDms2, reactMs, slipMs;
}

class RaceDerbyConfig {
  RaceDerbyConfig.fromJson(Map<String, Object?> j)
    : hp = _i(j['hp']),
      dvMin = _i(j['dvMin']),
      dmgPerDms = _i(j['dmgPerDms']),
      sidePm = _i(j['sidePm']),
      wallPm = _i(j['wallPm']),
      dmgRateS = _i(j['dmgRateS']),
      aiHitsMax = _i(j['aiHitsMax']),
      aiHitMsPerDms = _i(j['aiHitMsPerDms']),
      aiHitMaxMs = _i(j['aiHitMaxMs']);

  final int hp, dvMin, dmgPerDms, sidePm, wallPm, dmgRateS, aiHitsMax, aiHitMsPerDms, aiHitMaxMs;
}

/// Module config (specs/race.md "Config"); the JSON shape of the vectors.
class RaceConfig {
  RaceConfig.fromJson(Map<String, Object?> j)
    : field = _i(j['field']),
      offerS = _i(j['offerS']),
      gatherS = _i(j['gatherS']),
      lightsS = _i(j['lightsS']),
      finishWindowS = _i(j['finishWindowS']),
      finishWindowPm = j['finishWindowPm'] == null ? 0 : _i(j['finishWindowPm']),
      timeCapS = _i(j['timeCapS']),
      clockTolMs = _i(j['clockTolMs']),
      maxDms = _i(j['maxDms']),
      graceS = _i(j['graceS']),
      points = _il(j['points']),
      license = _il(j['license']),
      gridRowDm = _i(j['gridRowDm']),
      ai = RaceAiConfig.fromJson((j['ai'] as Map).cast()),
      derby = RaceDerbyConfig.fromJson((j['derby'] as Map).cast()),
      ncp = _i(j['ncp']),
      lenDm = _i(j['lenDm']),
      track = j['track'] is Map ? RaceTrack.fromJson((j['track'] as Map).cast()) : null;

  final int field, offerS, gatherS, lightsS, finishWindowS, timeCapS, clockTolMs, maxDms, graceS, gridRowDm;

  /// v2: the window after the winner grows with the winner's time (0 = finishWindowS only).
  final int finishWindowPm;

  /// Time after the first finish (ms) the others have to finish (spec "tick", v2); it applies
  /// only with at least two people in the field.
  int window(int first) => math.max(finishWindowS * 1000, first * finishWindowPm ~/ 1000);
  final List<int> points, license;
  final RaceAiConfig ai;
  final RaceDerbyConfig derby;
  final int ncp, lenDm;
  final RaceTrack? track;
}

/// A point on the track line.
typedef RacePoint = ({int x, int y, int dx, int dy, int layer, int seg});

/// A track with its integer geometry (specs/race.md "Trať").
class RaceLine {
  RaceLine(RaceTrack t, [int? laps]) : laps = laps ?? t.laps {
    if (t.pts.length.isOdd || t.pts.length < 6) throw ArgumentError('race: track needs at least 3 points');
    var n = t.pts.length ~/ 2;
    if (t.layers.length != n) throw ArgumentError('race: one layer per point');
    if (t.pts[0] == t.pts[2 * n - 2] && t.pts[1] == t.pts[2 * n - 1]) n--;
    for (var i = 0; i < n; i++) {
      x.add(t.pts[2 * i]);
      y.add(t.pts[2 * i + 1]);
      l.add(t.layers[i]);
    }
    for (var i = 0; i < n; i++) {
      final j = (i + 1) % n;
      final dx = x[j] - x[i], dy = y[j] - y[i];
      final s = _isqrt(dx * dx + dy * dy);
      if (s < 1) throw ArgumentError('race: zero-length segment');
      seg.add(s);
      cum.add(cum[i] + s);
    }
    len = cum[n];
    if (t.cps.isEmpty || t.cps[0] != 0) throw ArgumentError('race: cps[0] must be 0');
    for (var c = 0; c < t.cps.length; c++) {
      cps.add(c > 0 && t.cps[c] >= len ? len - 1 : t.cps[c]);
    }
    if (this.laps < 1) throw ArgumentError('race: laps ≥ 1');
  }

  final List<int> x = [], y = [], l = [], seg = [], cum = [0], cps = [];
  late final int len;
  final int laps;

  int get n => x.length;

  int _segAt(int s) {
    var lo = 0, hi = n - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (cum[mid] <= s) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// pointAt(s) of the spec (s taken mod len).
  RacePoint pointAt(int s0) {
    final s = _mod(s0, len);
    final i = _segAt(s), j = (i + 1) % n;
    final t = s - cum[i];
    final dx = x[j] - x[i], dy = y[j] - y[i];
    return (x: x[i] + dx * t ~/ seg[i], y: y[i] + dy * t ~/ seg[i], dx: dx, dy: dy, layer: l[i], seg: seg[i]);
  }
}

/// A hit on a computer driver (`RaceHit`).
class RaceHit {
  const RaceHit({required this.k, required this.ms, required this.dv, required this.by});
  final int k, ms, dv;
  final String by;
  Map<String, Object?> toJson() => {'k': k, 'ms': ms, 'dv': dv, 'by': by};
}

/// aiPos of specs/race.md.
class AiPos {
  const AiPos({
    required this.lap,
    required this.s,
    required this.x,
    required this.y,
    required this.dx,
    required this.dy,
    required this.layer,
    required this.cps,
    required this.cpMs,
    required this.d,
    required this.finish,
    required this.wrecked,
    required this.hp,
    required this.best,
  });
  final int lap, s, x, y, dx, dy, layer, cps, cpMs, d, finish, hp, best;
  final bool wrecked;

  Map<String, Object?> toJson() => {
    'lap': lap,
    's': s,
    'x': x,
    'y': y,
    'dx': dx,
    'dy': dy,
    'layer': layer,
    'cps': cps,
    'cpMs': cpMs,
    'd': d,
    'finish': finish,
    'wrecked': wrecked,
    'hp': hp,
    'best': best,
  };
}

/// A computer driver on rails (specs/race.md "aiPos"). Build once per race (and per new hit).
class RaceDriver {
  RaceDriver(
    this.line,
    RaceAiConfig ai,
    RaceDerbyConfig dc,
    int gridRowDm,
    int level,
    int seed,
    this.k,
    int grid,
    Iterable<RaceHit> hits,
  ) : laneDm = ai.laneDm,
      back = (grid ~/ 2 + 1) * gridRowDm {
    final l = line;
    final lv = (level - 1).clamp(0, 4);
    final top = ai.topDms[lv], lat = ai.latDms2[lv], acc = ai.accDms2[lv], brake = ai.brakeDms2[lv];
    end = back + l.laps * l.len;
    final sd = ai.sampleDm;
    final m = (end + sd - 1) ~/ sd;
    for (var i = 0; i <= m; i++) {
      _d.add(math.min(i * sd, end));
    }
    final lim = <int>[];
    for (var i = 0; i <= m; i++) {
      final s = _mod(_d[i] - back, l.len);
      final a = l.pointAt(s - sd), b = l.pointAt(s), c = l.pointAt(s + sd);
      final ab = _isqrt((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y));
      final bc = _isqrt((c.x - b.x) * (c.x - b.x) + (c.y - b.y) * (c.y - b.y));
      final ca = _isqrt((a.x - c.x) * (a.x - c.x) + (a.y - c.y) * (a.y - c.y));
      final cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
      final v = cross == 0 ? top : math.min(top, _isqrt(lat * ab * bc * ca ~/ (2 * cross.abs())));
      lim.add(math.max(v, 1));
    }
    final v = List<int>.filled(m + 1, 0);
    for (var i = 0; i < m; i++) {
      v[i + 1] = math.min(lim[i + 1], _isqrt(v[i] * v[i] + 2 * acc * (_d[i + 1] - _d[i])));
    }
    for (var i = m - 1; i >= 1; i--) {
      v[i] = math.min(v[i], _isqrt(v[i + 1] * v[i + 1] + 2 * brake * (_d[i + 1] - _d[i])));
    }
    final r = Prng((seed ^ k) & 0xFFFFFFFF);
    final pace = 1000 - ai.paceSpreadPm + r.nextInt(2 * ai.paceSpreadPm + 1);
    _react = ai.reactMs[0] + r.nextInt(ai.reactMs[1] - ai.reactMs[0] + 1);
    final slip = List<int>.filled(m, 0);
    final w = math.max(1, ai.slipDm ~/ sd);
    for (var lap = 0; lap < l.laps; lap++) {
      for (var j = 0; j < ai.slips; j++) {
        final p = r.nextInt(l.len ~/ sd);
        final delta = ai.slipMs[0] + r.nextInt(ai.slipMs[1] - ai.slipMs[0] + 1);
        final m0 = (back + lap * l.len) ~/ sd + p;
        for (var q = 0; q < w; q++) {
          if (m0 + q < m) slip[m0 + q] += delta ~/ w + (q == 0 ? delta - w * (delta ~/ w) : 0);
        }
      }
    }
    _t.add(0);
    for (var i = 0; i < m; i++) {
      final dt = 2 * (_d[i + 1] - _d[i]) * 1000 ~/ math.max(1, v[i] + v[i + 1]);
      _t.add(_t[i] + dt * 1000 ~/ pace + slip[i]);
    }
    _maxT = _t[m];
    // Stable sort by time keeps equal times in list order.
    final mine = [
      for (final h in hits)
        if (h.k == k) h,
    ];
    final idx = [for (var i = 0; i < mine.length; i++) i]
      ..sort((a, b) => mine[a].ms != mine[b].ms ? mine[a].ms.compareTo(mine[b].ms) : a.compareTo(b));
    final sorted = [for (final i in idx) mine[i]].take(dc.aiHitsMax);
    var lastEnd = -(1 << 62);
    for (final h in sorted) {
      if (_e(h.ms) >= _maxT) continue;
      hp += math.max(0, h.dv - dc.dvMin) * dc.dmgPerDms;
      if (hp >= dc.hp) {
        hp = dc.hp;
        wrecked = true;
        wreckAt = h.ms;
        wreckBy = h.by;
        break;
      }
      final delta = math.min(dc.aiHitMaxMs, h.dv * dc.aiHitMsPerDms);
      final start = math.max(h.ms, lastEnd);
      _wins.add((start: start, delta: delta));
      lastEnd = start + 2 * delta;
    }
  }

  final RaceLine line;
  final int k, laneDm, back;
  late final int end;
  final List<int> _d = [], _t = [];
  late final int _react;
  late final int _maxT;
  final List<({int start, int delta})> _wins = [];
  bool wrecked = false;
  int wreckAt = 0, hp = 0;
  String wreckBy = '';

  int _e(int t) {
    var x = t - _react;
    for (final w in _wins) {
      x -= math.min(w.delta, math.max(0, t - w.start) ~/ 2);
    }
    return x;
  }

  int _eInv(int tau) {
    var hi = math.max(0, tau) + _react;
    for (final w in _wins) {
      hi += 2 * w.delta;
    }
    var lo = 0;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (_e(mid) >= tau) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return lo;
  }

  int _tauAt(int dd) {
    final m = _d.length - 1;
    if (dd >= end) return _t[m];
    var lo = 0, hi = m - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (_d[mid] <= dd) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return _t[lo] + (dd - _d[lo]) * (_t[lo + 1] - _t[lo]) ~/ (_d[lo + 1] - _d[lo]);
  }

  /// Race time of the last line crossing, −1 when wrecked.
  int finish() => wrecked ? -1 : _eInv(_maxT);

  /// aiPos at race time [ms].
  AiPos at(int ms) {
    final l = line, ncp = l.cps.length;
    final t = wrecked && wreckAt < ms ? wreckAt : ms;
    final tau = _e(t);
    final m = _d.length - 1;
    int dd;
    var done = false;
    if (tau <= 0) {
      dd = 0;
    } else if (tau >= _maxT) {
      dd = end;
      done = true;
    } else {
      var lo = 0, hi = m - 1;
      while (lo < hi) {
        final mid = (lo + hi + 1) ~/ 2;
        if (_t[mid] <= tau) {
          lo = mid;
        } else {
          hi = mid - 1;
        }
      }
      dd = _d[lo] + (tau - _t[lo]) * (_d[lo + 1] - _d[lo]) ~/ (_t[lo + 1] - _t[lo]);
    }
    final x0 = dd - back;
    final s = _mod(x0, l.len);
    var lap = 0, cps = 0;
    if (x0 >= 0) {
      lap = math.min(l.laps, x0 ~/ l.len);
      if (done) {
        cps = l.laps * ncp;
      } else {
        var n = 0;
        for (var c = 1; c < ncp; c++) {
          if (l.cps[c] <= s) n++;
        }
        cps = lap * ncp + n;
      }
    }
    var cpMs = 0;
    if (cps > 0) {
      final cl = (cps - 1) ~/ ncp, c = (cps - 1) % ncp;
      final dc = c == ncp - 1 ? back + (cl + 1) * l.len : back + cl * l.len + l.cps[c + 1];
      cpMs = _eInv(_tauAt(dc));
    }
    var best = -1;
    for (var q = 0; q < lap; q++) {
      final a = _eInv(_tauAt(back + q * l.len)), b = _eInv(_tauAt(back + (q + 1) * l.len));
      if (best < 0 || b - a < best) best = b - a;
    }
    final p = l.pointAt(s);
    final off = (_mod(k, 3) - 1) * laneDm;
    return AiPos(
      lap: lap,
      s: s,
      x: p.x + (-p.dy * off) ~/ p.seg,
      y: p.y + (p.dx * off) ~/ p.seg,
      dx: p.dx,
      dy: p.dy,
      layer: p.layer,
      cps: cps,
      cpMs: cpMs,
      d: dd,
      finish: done ? _eInv(_maxT) : -1,
      wrecked: wrecked && wreckAt <= ms,
      hp: hp,
      best: best,
    );
  }
}

/// Licence class of [pts]: 0 = D … 4 = S.
int raceTier(List<int> license, int pts) {
  var t = 0;
  for (var i = 0; i < license.length; i++) {
    if (license[i] <= pts) t = i;
  }
  return t;
}

/// award{place, finished, pts} of specs/race.md.
({int points, int stars, int pts, int tier, bool up, int level}) raceAward(
  List<int> points,
  List<int> license,
  int place,
  bool finished,
  int pts,
) {
  final p = finished && place >= 1 && place <= points.length ? points[place - 1] : 0;
  final stars = !finished
      ? 0
      : place == 1
      ? 3
      : place <= 3
      ? 2
      : 1;
  final total = pts + p;
  final tier = raceTier(license, total);
  return (points: p, stars: stars, pts: total, tier: tier, up: tier > raceTier(license, pts), level: tier + 1);
}

/// aiName: indices into the name lists of computer driver [k].
({int adj, int noun}) raceAiName(int seed, int k, int adj, int noun) {
  final r = Prng((seed + 7919 * (k + 1)) & 0xFFFFFFFF);
  final a = r.nextInt(adj);
  return (adj: a, noun: r.nextInt(noun));
}

/// One racer (specs/race.md "Stav").
class RaceEntry {
  RaceEntry(this.id, this.tier, {this.ai = -1, this.grid = -1});
  final String id;
  final int ai;
  int tier, grid, lap = 0, cp = 0, cpMs = 0, lapMs = 0, best = -1, ms = -1, hp = 0, hpAt = 0, td = 0, wCps = 0, wMs = 0;
  String out = '';

  Map<String, Object?> toJson() => {
    'id': id,
    'ai': ai,
    'tier': tier,
    'grid': grid,
    'lap': lap,
    'cp': cp,
    'cpMs': cpMs,
    'lapMs': lapMs,
    'best': best,
    'ms': ms,
    'out': out,
    'hp': hp,
    'hpAt': hpAt,
    'td': td,
    'wCps': wCps,
    'wMs': wMs,
  };
}

/// A standings row.
class RaceRow {
  RaceRow(this.id, this.ai, this.lap, this.cps, this.cpMs, this.ms, this.best, this.out, this.hp, this.td, this.grid);
  final String id;
  final int ai, lap, cps, cpMs, ms, best, hp;
  int td, grid, place = 0, s = 0, wCps = 0, wMs = 0;
  String out;

  int get group => ms >= 0
      ? 0
      : out == ''
      ? 1
      : out == 'wrecked'
      ? 2
      : 3;

  Map<String, Object?> toJson() => {
    'id': id,
    'ai': ai,
    'place': place,
    'lap': lap,
    'cps': cps,
    'cpMs': cpMs,
    'ms': ms,
    'best': best,
    'out': out,
    'hp': hp,
    'td': td,
  };
}

/// The race of one city: config, measured line (null without a track) and the state.
class Race {
  Race(this.c) : line = c.track == null ? null : RaceLine(c.track!) {
    ncp = line?.cps.length ?? c.ncp;
    lenDm = line?.len ?? c.lenDm;
    if (ncp < 1 || lenDm < 1) throw ArgumentError('race: ncp and lenDm needed');
  }

  final RaceConfig c;
  final RaceLine? line;
  late final int ncp, lenDm;

  String phase = 'none', last = 'ok';
  int t0 = 0, track = -1, laps = 0, fp = 0, seed = 0, level = 1, slots = 0, first = -1;
  bool collisions = false;
  List<RaceHit> hits = [];
  List<RaceEntry> entries = [];

  void _reset() {
    phase = 'none';
    t0 = 0;
    track = -1;
    laps = 0;
    collisions = false;
    fp = 0;
    seed = 0;
    level = 1;
    slots = 0;
    first = -1;
    hits = [];
    _drivers.clear();
    entries = [];
    last = 'ok';
  }

  Map<String, Object?> toJson() => {
    'phase': phase,
    't0': t0,
    'track': track,
    'laps': laps,
    'collisions': collisions,
    'fp': fp,
    'seed': seed,
    'level': level,
    'slots': slots,
    'first': first,
    'hits': [for (final h in hits) h.toJson()],
    'entries': [for (final e in entries) e.toJson()],
    'last': last,
  };

  int _find(String id) => entries.indexWhere((e) => e.id == id && e.ai < 0);
  int get _humans => entries.where((e) => e.ai < 0).length;
  int _cps(RaceEntry e) => e.lap * ncp + e.cp;

  /// Computer driver [k] on rails, or null without a track.
  RaceDriver? driver(int k) {
    final ln = line;
    if (ln == null) return null;
    final i = entries.indexWhere((e) => e.ai == k);
    if (i < 0) return null;
    // Cached per driver: the profile only changes with the grid slot, level, seed, laps and hits
    // (hits are only appended), so a frame of the client builds no driver twice (as W).
    final key = '${entries[i].grid}|$level|$seed|$laps|${hits.length}';
    final hit = _drivers[k];
    if (hit != null && hit.key == key) return hit.d;
    final lapLine = _lapLine != null && _lapLine!.laps == laps ? _lapLine! : (_lapLine = RaceLine(c.track!, laps));
    final d = RaceDriver(lapLine, c.ai, c.derby, c.gridRowDm, level, seed, k, entries[i].grid, hits);
    _drivers[k] = (key: key, d: d);
    return d;
  }

  final Map<int, ({String key, RaceDriver d})> _drivers = {};

  /// Drops the cached drivers (a Spolu mirror reordered its hits to the server's order).
  void forgetDrivers() => _drivers.clear();
  RaceLine? _lapLine;

  void _fill() {
    final tiers = [for (final e in entries) e.tier]..sort();
    final h = tiers.length;
    level = tiers[(h - 1) ~/ 2] + 1;
    for (var k = 0; k < c.field - h; k++) {
      entries.add(RaceEntry('ai$k', level - 1, ai: k, grid: h + k));
    }
  }

  /// Time transitions (specs/race.md "tick").
  void tick(int now) {
    while (true) {
      final before = phase;
      switch (phase) {
        case 'open':
          if (now >= t0 - c.gatherS * 1000) {
            phase = 'gather';
            _fill();
          }
        case 'gather':
          if (now >= t0 - c.lightsS * 1000) {
            phase = 'lights';
            for (final e in entries) {
              if (e.ai < 0 && e.grid < 0) e.grid = slots++;
            }
          }
        case 'lights':
          if (now >= t0) {
            phase = 'run';
            for (final e in entries) {
              e.lapMs = 0;
              e.cpMs = 0;
            }
          }
        case 'run':
          final ms = now - t0;
          var f0 = -1;
          var settled = true;
          var humans = 0;
          for (final e in entries) {
            var f = e.ms;
            if (e.ai < 0) humans++;
            if (e.ai >= 0) {
              final d = driver(e.ai);
              if (d == null) continue;
              final p = d.at(ms);
              f = p.finish;
              if (f < 0 && !p.wrecked) settled = false;
            } else if (f < 0 && e.out == '') {
              settled = false;
            }
            if (f >= 0 && (f0 < 0 || f < f0)) f0 = f;
          }
          first = f0;
          if (now >= t0 + c.timeCapS * 1000 || (humans >= 2 && f0 >= 0 && now >= t0 + f0 + c.window(f0)) || settled) {
            phase = 'done';
          }
        case 'done':
          if (now >= t0 + (c.timeCapS + c.finishWindowS) * 1000) _reset();
      }
      if (phase == before) return;
    }
  }

  String _s(Map<String, Object?> a, String k) => a[k] is String ? a[k] as String : '';

  /// One action of specs/race.md "Akce" (changes the state; [last] tells the outcome).
  void apply(Map<String, Object?> a) {
    last = 'ok';
    final now = _i(a['now']);
    switch (a['op']) {
      case 'tick':
        tick(now);
      case 'announce':
        tick(now);
        if (phase != 'none') {
          last = 'busy';
          return;
        }
        track = _i(a['track']);
        laps = _i(a['laps']);
        fp = _i(a['fp']);
        seed = _i(a['seed']);
        collisions = a['collisions'] == true;
        entries = [RaceEntry(_s(a, 'id'), _i(a['tier']))];
        if (a['alone'] == true) {
          phase = 'gather';
          t0 = now + c.gatherS * 1000;
          _fill();
        } else {
          phase = 'open';
          t0 = now + (c.offerS + c.gatherS) * 1000;
        }
      case 'join':
        tick(now);
        final id = _s(a, 'id');
        if (phase != 'open') {
          last = 'closed';
        } else if (_find(id) >= 0) {
        } else if (_humans >= c.field) {
          last = 'full';
        } else if (_i(a['fp']) != fp) {
          last = 'pack';
        } else {
          entries.add(RaceEntry(id, _i(a['tier'])));
        }
      case 'ready':
        tick(now);
        final i = _find(_s(a, 'id'));
        if (i < 0) {
          last = 'unknown';
        } else if (phase != 'open' && phase != 'gather' && phase != 'lights') {
          last = 'phase';
        } else if (entries[i].grid < 0) {
          entries[i].grid = slots++;
        }
      case 'cp':
        _cp(a);
        tick(now);
      case 'leave':
        tick(now);
        final i = _find(_s(a, 'id'));
        if (i < 0) {
          last = 'unknown';
          return;
        }
        if (phase == 'open' || phase == 'gather') {
          entries.removeAt(i);
          if (_humans == 0) _reset();
        } else if (phase == 'lights' || phase == 'run') {
          final e = entries[i];
          if (e.ms < 0 && e.out == '') e.out = _s(a, 'why');
          tick(now);
        }
      case 'close':
        _reset();
      case 'damage' || 'hp':
        _damage(a);
        tick(now);
      case 'hit':
        _hit(a);
        tick(now);
      default:
        throw ArgumentError('race: unknown op ${a['op']}');
    }
  }

  void _cp(Map<String, Object?> a) {
    if (phase != 'run') {
      last = 'phase';
      return;
    }
    final i = _find(_s(a, 'id'));
    if (i < 0) {
      last = 'unknown';
      return;
    }
    final e = entries[i];
    if (e.ms >= 0 || e.out != '') {
      last = 'order';
      return;
    }
    final lap = _i(a['lap']), cp = _i(a['cp']), ms = _i(a['ms']), now = _i(a['now']);
    if (lap < e.lap || (lap == e.lap && cp >= 1 && cp <= e.cp)) {
      last = 'order';
      return;
    }
    var next = e.cp + 1;
    if (next >= ncp) next = 0;
    final clock = ms - (now - t0);
    if (lap != e.lap ||
        cp != next ||
        ms <= e.cpMs ||
        clock.abs() > c.clockTolMs ||
        (cp == 0 && ms - e.lapMs < lenDm * 1000 ~/ c.maxDms)) {
      e.out = 'dnf';
      last = 'bounds';
      return;
    }
    e.cp = cp;
    e.cpMs = ms;
    if (cp == 0) {
      final t = ms - e.lapMs;
      if (e.best < 0 || t < e.best) e.best = t;
      e.lap++;
      e.lapMs = ms;
      if (e.lap == laps) e.ms = ms;
    }
  }

  void _damage(Map<String, Object?> a) {
    final now = _i(a['now']);
    if (!(collisions && phase == 'run' && now - t0 >= c.graceS * 1000)) {
      last = 'phase';
      return;
    }
    final i = _find(_s(a, 'id'));
    if (i < 0) {
      last = 'unknown';
      return;
    }
    final e = entries[i];
    if (e.ms >= 0 || e.out != '') {
      last = 'order';
      return;
    }
    final d = c.derby;
    final op = a['op'];
    if (op == 'hp') {
      final hp = _i(a['hp']);
      if (hp < e.hp || hp > d.hp || (hp > e.hp && now - e.hpAt < d.dmgRateS * 1000)) {
        last = 'bounds';
        return;
      }
      e.hp = hp;
      e.hpAt = now;
    } else {
      final kind = _s(a, 'kind');
      final pm = kind == 'side'
          ? d.sidePm
          : kind == 'wall'
          ? d.wallPm
          : 1000;
      e.hp = math.min(d.hp, e.hp + math.max(0, _i(a['dv']) - d.dvMin) * d.dmgPerDms * pm ~/ 1000);
      e.hpAt = now;
    }
    if (e.hp == d.hp) {
      e.out = 'wrecked';
      e.wCps = _cps(e);
      e.wMs = now - t0;
      final by = _s(a, 'by');
      if (op == 'damage' && by != e.id) {
        final j = _find(by);
        if (j >= 0) entries[j].td++;
      }
    }
  }

  void _hit(Map<String, Object?> a) {
    final ms = _i(a['ms']);
    if (!collisions || phase != 'run' || ms < c.graceS * 1000) {
      last = 'phase';
      return;
    }
    final k = _i(a['k']);
    if (!entries.any((e) => e.ai >= 0 && e.ai == k)) {
      last = 'unknown';
      return;
    }
    if (hits.where((h) => h.k == k).length >= c.derby.aiHitsMax) {
      last = 'bounds';
      return;
    }
    hits.add(RaceHit(k: k, ms: ms, dv: _i(a['dv']), by: _s(a, 'by')));
  }

  /// Live order (after `done` the final one); [sMap] = drawn lap distance per id.
  List<RaceRow> standings(int now, [Map<String, int>? sMap]) {
    final ms = now - t0;
    final rows = <RaceRow>[];
    final kills = <String, int>{};
    for (final e in entries) {
      if (e.ai >= 0) {
        final d = driver(e.ai);
        if (d == null) continue;
        final p = d.at(ms);
        final w = RaceRow(e.id, e.ai, p.lap, p.cps, p.cpMs, p.finish, p.best, '', p.hp, 0, e.grid)..s = p.s;
        if (p.wrecked) {
          w
            ..out = 'wrecked'
            ..wCps = p.cps
            ..wMs = d.wreckAt;
          if (d.wreckBy != '') kills[d.wreckBy] = (kills[d.wreckBy] ?? 0) + 1;
        }
        rows.add(w);
        continue;
      }
      rows.add(
        RaceRow(e.id, -1, e.lap, _cps(e), e.cpMs, e.ms, e.best, e.out, e.hp, e.td, e.grid)
          ..s = sMap?[e.id] ?? 0
          ..wCps = e.wCps
          ..wMs = e.wMs,
      );
    }
    for (final r in rows) {
      r.td += kills[r.id] ?? 0;
      if (r.grid < 0) r.grid = 99;
    }
    final useS = sMap != null;
    final idx = [for (var i = 0; i < rows.length; i++) i];
    int cmp(int i, int j) {
      final a = rows[i], b = rows[j];
      if (a.group != b.group) return a.group - b.group;
      if (a.group == 0 && a.ms != b.ms) return a.ms - b.ms;
      if (a.group == 1) {
        if (a.cps != b.cps) return b.cps - a.cps;
        if (useS && a.s != b.s) return b.s - a.s;
        if (a.cpMs != b.cpMs) return a.cpMs - b.cpMs;
      }
      if (a.group == 2) {
        if (a.wCps != b.wCps) return b.wCps - a.wCps;
        if (a.wMs != b.wMs) return b.wMs - a.wMs;
      }
      if (a.grid != b.grid) return a.grid - b.grid;
      return i - j;
    }

    idx.sort(cmp);
    final out = [for (final i in idx) rows[i]];
    for (var i = 0; i < out.length; i++) {
      out[i].place = i + 1;
    }
    return out;
  }

  /// One vector step: queries answer without changing the state, actions answer with the state.
  Map<String, Object?> step(Map<String, Object?> a) {
    switch (a['op']) {
      case 'standings':
        final sm = a['s'] is Map ? {for (final e in (a['s'] as Map).entries) e.key as String: _i(e.value)} : null;
        return {
          'rows': [for (final r in standings(_i(a['now']), sm)) r.toJson()],
        };
      case 'aiPos':
        final d = driver(_i(a['k'])) ?? (throw StateError('race: aiPos without a track or driver'));
        return d.at(_i(a['ms'])).toJson();
      case 'aiName':
        final n = raceAiName(seed, _i(a['k']), _i(a['adj']), _i(a['noun']));
        return {'adj': n.adj, 'noun': n.noun};
      case 'award':
        final w = raceAward(c.points, c.license, _i(a['place']), a['finished'] == true, _i(a['pts']));
        return {'points': w.points, 'stars': w.stars, 'pts': w.pts, 'tier': w.tier, 'up': w.up, 'level': w.level};
      case 'track':
        final ln = line ?? (throw StateError('race: track query without a track'));
        return {
          'len': ln.len,
          'cps': [...ln.cps],
          'n': ln.n,
        };
    }
    apply(a);
    return toJson();
  }
}

/// vectors/race.json replay: one answer per step.
List<Map<String, Object?>> raceReplay(Map<String, Object?> c) {
  final r = Race(RaceConfig.fromJson((c['config'] as Map).cast()));
  return [for (final s in (c['steps'] as List).cast<Map>()) r.step((s['action'] as Map).cast())];
}

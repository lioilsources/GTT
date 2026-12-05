import 'dart:math' as math;

import 'package:shared_gen/coop_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart' show TuningCoop;

import 'rules.dart';

/// Spolu S3 without UI (specs/coop.md v5 "Město žije i o samotě"): age texts, the trace recorder and
/// player, the challenge cards, sign thanks. Port of web/src/coop/city.ts.

/// coopAgo* key name and its argument.
({String key, Map<String, Object> args}) ago(int ageS) {
  final s = math.max(0, ageS);
  if (s < 60) return (key: 'coopAgoNow', args: const {});
  if (s < 3600) return (key: 'coopAgoMin', args: {'minutes': s ~/ 60});
  if (s < 86400) return (key: 'coopAgoH', args: {'hours': s ~/ 3600});
  return (key: 'coopAgoD', args: {'days': s ~/ 86400});
}

class TracePartOut {
  TracePartOut(this.gapDs, this.xDm, this.yDm, this.heading, this.layer, this.d);
  final int gapDs, xDm, yDm, heading, layer;
  final List<int> d;
}

class _S {
  _S(this.t, this.x, this.y, this.heading, this.layer, this.ms);
  int t;
  final int x, y, heading, layer;
  final double ms;
}

/// Collects the own drive into TraceParts ("Stopy"): samples at trace_hz while moving.
class TraceRecorder {
  TraceRecorder(this.ct);
  final TuningCoop ct;
  List<_S> _part = [];
  double _lastMs = double.negativeInfinity;
  _S? _last;
  int _gap = 0;

  /// [car] null = paused / in a minigame; returns a part to send or null.
  TracePartOut? update(double nowMs, ({double x, double y, double heading, int layer, double speed})? car) {
    final gapMs = ct.traceGapS * 1000;
    final moving = car != null && car.speed.abs() >= ct.movingMps;
    if (!moving) {
      if (nowMs - _lastMs > gapMs) return end();
      return null;
    }
    if (nowMs - _lastMs < 1000 / ct.traceHz - 4) return null;
    final s = _S(0, (car.x * 10).round(), (car.y * 10).round(), headingUnits(car.heading), car.layer.clamp(-8, 8), nowMs);
    TracePartOut? out;
    // No previous sample yet: _lastMs is -infinity and (inf).round() throws in the Dart VM (on the
    // web it is just Infinity), which stopped the game loop on iOS. dtDs is only read with a sample.
    final dtDs = _lastMs.isFinite ? ((nowMs - _lastMs) / 100).round() : 0;
    final l = _last;
    final jump = l != null &&
        math.sqrt(math.pow(s.x - l.x, 2) + math.pow(s.y - l.y, 2)) / 10 > ct.maxSpeedMps * math.max(dtDs, 1) / 10;
    if (l == null || dtDs > ct.traceGapS * 10 || jump) {
      out = end();
      _gap = 0;
    } else if (_part.isEmpty) {
      _gap = math.max(1, dtDs);
    }
    if (_part.isNotEmpty) s.t = math.max(_part.last.t + 1, ((nowMs - _part.first.ms) / 100).round());
    _part.add(s);
    _last = s;
    _lastMs = nowMs;
    if (out == null && (nowMs - _part.first.ms >= ct.tracePartS * 1000 - 4 || _part.length >= ct.tracePartMax)) {
      out = _flush();
    }
    return out;
  }

  TracePartOut? end() {
    final out = _flush();
    _last = null;
    _lastMs = double.negativeInfinity;
    return out;
  }

  TracePartOut? _flush() {
    final p = _part;
    if (p.isEmpty) return null;
    _part = [];
    final d = <int>[];
    for (var i = 1; i < p.length; i++) {
      final a = p[i - 1], b = p[i];
      d.addAll([b.t - a.t, b.x - a.x, b.y - a.y, ((b.heading - a.heading + 512) % 1024 + 1024) % 1024 - 512, b.layer]);
    }
    final f = p.first;
    return TracePartOut(_gap, f.x, f.y, f.heading, f.layer, d);
  }
}

/// Replays one trace in a loop with a pause at the end.
class TracePlayer {
  TracePlayer(this.trace, this._startMs, this._pauseS) {
    final ss = decodeTrace(trace.xDm, trace.yDm, trace.heading, trace.layer, trace.d) ?? const [];
    samples = [for (final s in ss) (ms: s.t * 100.0, x: s.x / 10, y: s.y / 10, heading: headingRad(s.heading), layer: s.layer)];
    durationMs = samples.isEmpty ? 0 : samples.last.ms;
  }
  final pb.Trace trace;
  final double _startMs, _pauseS;
  late final List<({double ms, double x, double y, double heading, int layer})> samples;
  late final double durationMs;

  ({double x, double y, double heading, int layer})? at(double nowMs) {
    if (samples.isEmpty) return null;
    final cycle = durationMs + _pauseS * 1000;
    final t = cycle > 0 ? (((nowMs - _startMs) % cycle) + cycle) % cycle : 0.0;
    if (t >= durationMs) {
      final l = samples.last;
      return (x: l.x, y: l.y, heading: l.heading, layer: l.layer);
    }
    var i = 1;
    while (i < samples.length - 1 && samples[i].ms < t) {
      i++;
    }
    final a = samples[i - 1], b = i < samples.length ? samples[i] : a;
    final span = b.ms - a.ms;
    final k = span > 0 ? ((t - a.ms) / span).clamp(0.0, 1.0) : 0.0;
    var dh = b.heading - a.heading;
    while (dh > math.pi) {
      dh -= 2 * math.pi;
    }
    while (dh < -math.pi) {
      dh += 2 * math.pi;
    }
    return (x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k, heading: a.heading + dh * k, layer: k < 0.5 ? a.layer : b.layer);
  }
}

class ChallengeCard {
  ChallengeCard(this.spot, this.best, this.seed, this.ageS, this.contact, this.dist);
  final int spot, seed, ageS;
  final pb.Best best;
  final bool contact;
  final double dist;
}

/// Challenges of other people for the feed: one per spot, contacts first, then the nearest spot.
List<ChallengeCard> pickChallenges(
  pb.Board? board,
  String me,
  bool Function(String id) isBlocked,
  bool Function(String id) isContact,
  ({double x, double y})? Function(int spot) spotPos,
  double x,
  double y,
  int n,
) {
  if (board == null) return const [];
  final per = <int, ChallengeCard>{};
  for (final c in board.challenges) {
    if (!c.hasBest() || per.containsKey(c.spot)) continue;
    final id = hex(c.best.id);
    if (id == me || isBlocked(id)) continue;
    final p = spotPos(c.spot);
    if (p == null) continue;
    per[c.spot] = ChallengeCard(c.spot, c.best, c.seed, c.ageS, isContact(id), math.sqrt(math.pow(p.x - x, 2) + math.pow(p.y - y, 2)));
  }
  final l = per.values.toList()
    ..sort((a, b) {
      final c = (b.contact ? 1 : 0) - (a.contact ? 1 : 0);
      if (c != 0) return c;
      final d = a.dist.compareTo(b.dist);
      return d != 0 ? d : a.spot - b.spot;
    });
  return l.take(n).toList();
}

const noteKinds = [
  pb.NoteKind.NOTE_VIEW,
  pb.NoteKind.NOTE_BUMPY,
  pb.NoteKind.NOTE_TRAM,
  pb.NoteKind.NOTE_MEET,
  pb.NoteKind.NOTE_SLOW,
  pb.NoteKind.NOTE_SHORTCUT,
  pb.NoteKind.NOTE_GAME,
  pb.NoteKind.NOTE_LANDMARK,
  pb.NoteKind.NOTE_PHOTO,
];

bool noteNeedsThing(pb.NoteKind k) =>
    k == pb.NoteKind.NOTE_GAME || k == pb.NoteKind.NOTE_LANDMARK || k == pb.NoteKind.NOTE_PHOTO;

/// The nearest foreign sign not thanked yet within [range].
pb.Note? thankTarget(List<pb.Note>? notes, String me, double x, double y, double range, Set<int> done) {
  pb.Note? best;
  var bd = range;
  for (final n in notes ?? const <pb.Note>[]) {
    if (n.thanked || done.contains(n.note) || hex(n.id) == me) continue;
    final d = math.sqrt(math.pow(n.xDm / 10 - x, 2) + math.pow(n.yDm / 10 - y, 2));
    if (d <= bd) {
      bd = d;
      best = n;
    }
  }
  return best;
}

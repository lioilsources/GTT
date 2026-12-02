import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fixnum/fixnum.dart';
import 'package:protobuf/protobuf.dart';
import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/coop_pb.dart';

/// P0 parts of Spolu (specs/coop.md v7): the 16-bit sender clock, city of the day, meetup, crew
/// week, duo result, state fingerprint, message encoding, crew link code, People badges, record
/// order, trace samples, a table move as numbers and the outcome at one table. Integers only;
/// replayed by vectors/coop.json (reference: server/coop/internal/rules, port of
/// web/src/coop/rules.ts and social.ts). No Flutter, no network.

const coopSpecVersion = 7;

/// Non-negative a mod m.
int _mod(int a, int m) => ((a % m) + m) % m;

/// Unwraps a 16-bit t_ms next to the previous unwrapped value ("Hodiny odesílatele").
int unwrap16(int prev, int t) => prev + _mod(t - _mod(prev, 65536) + 32768, 65536) - 32768;

/// UTC day of unix seconds t.
int dayOf(int t) => (t / 86400).floor();

/// Index of the city of the day in the CityId order.
int cityOfDay(int t, int n) => _mod(dayOf(t), n);

/// 32-bit FNV-1a over the UTF-8 bytes of a string or over bytes.
int fnv1a32(Object s) {
  final b = s is String ? utf8.encode(s) : s as List<int>;
  var h = 2166136261;
  for (final c in b) {
    h = ((h ^ c) * 16777619) & 0xFFFFFFFF;
  }
  return h;
}

List<int> _shuffled(String city, int b, int n) =>
    Prng((_mod(b, 0x100000000) ^ fnv1a32(city)) & 0xFFFFFFFF).shuffle(List<int>.generate(n, (i) => i));

/// Candidate order of block b; no landmark twice across a block edge (n ≥ 3).
List<int> meetOrder(String city, int b, int n) {
  final o = _shuffled(city, b, n);
  if (n >= 3 && o[0] == _shuffled(city, b - 1, n)[n - 1]) {
    final x = o[0];
    o[0] = o[1];
    o[1] = x;
  }
  return o;
}

int meetPick(String city, int h, int n) {
  final b = (h / n).floor();
  return meetOrder(city, b, n)[h - b * n];
}

class Meet {
  const Meet(this.phase, this.hour, this.pick, this.startS);

  /// on | soon | off
  final String phase;
  final int hour, pick, startS;
}

Meet meetAt(String city, int t, int n, int meetMin, int noticeMin) {
  final h = (t / 3600).floor();
  final m = ((t - h * 3600) / 60).floor();
  final phase = m < meetMin ? 'on' : (m >= 60 - noticeMin ? 'soon' : 'off');
  final hour = phase == 'on' ? h : h + 1;
  return Meet(phase, hour, meetPick(city, hour, n), hour * 3600);
}

/// The UTC week of the crew goal (v7): Monday 00:00 UTC on; bounds in unix seconds.
({int week, int startS, int endS}) weekOf(int t) {
  final week = ((dayOf(t) + 3) / 7).floor();
  final startS = (7 * week - 3) * 86400;
  return (week: week, startS: startS, endS: startS + 7 * 86400);
}

class DuoScore {
  const DuoScore({required this.stars, required this.score, required this.ms, this.aborted = false});
  factory DuoScore.fromJson(Map<String, Object?> j) => DuoScore(
    stars: j['stars'] as int,
    score: j['score'] as int,
    ms: j['ms'] as int,
    aborted: (j['aborted'] as bool?) ?? false,
  );
  final int stars, score, ms;
  final bool aborted;
}

/// Head to head on the same task: 'a', 'b' or 'draw'.
String versus(DuoScore a, DuoScore b) {
  if (a.aborted && b.aborted) return 'draw';
  if (a.aborted) return 'b';
  if (b.aborted) return 'a';
  for (final d in [a.stars - b.stars, a.score - b.score, b.ms - a.ms]) {
    if (d > 0) return 'a';
    if (d < 0) return 'b';
  }
  return 'draw';
}

/// A result beats a record (v5): more stars, higher score, shorter time; equal does not.
bool beats(DuoScore a, DuoScore b) =>
    versus(DuoScore(stars: a.stars, score: a.score, ms: a.ms), DuoScore(stars: b.stars, score: b.score, ms: b.ms)) ==
    'a';

({int stars, bool bonus}) team(DuoScore a, DuoScore b, int goal) {
  final stars = (a.aborted ? 0 : a.stars) + (b.aborted ? 0 : b.stars);
  return (stars: stars, bonus: stars >= goal && !a.aborted && !b.aborted);
}

/// One trace sample in protocol units: t in tenths of a second from the first sample.
class TraceSample {
  const TraceSample(this.t, this.x, this.y, this.heading, this.layer);
  final int t, x, y, heading, layer;
}

const traceStride = 5;

/// TracePart / Trace samples (v5 "Stopy"); null when d is not whole samples.
List<TraceSample>? decodeTrace(int x, int y, int heading, int layer, List<int> d) {
  if (d.length % traceStride != 0) return null;
  var s = TraceSample(0, x, y, _mod(heading, 1024), layer);
  final out = [s];
  for (var i = 0; i < d.length; i += traceStride) {
    s = TraceSample(s.t + d[i], s.x + d[i + 1], s.y + d[i + 2], _mod(s.heading + d[i + 3], 1024), d[i + 4]);
    out.add(s);
  }
  return out;
}

/// The inverse of decodeTrace: dheading the shortest way (-512..511).
({int xDm, int yDm, int heading, int layer, List<int> d}) encodeTrace(List<TraceSample> s) {
  if (s.isEmpty) return (xDm: 0, yDm: 0, heading: 0, layer: 0, d: <int>[]);
  final d = <int>[];
  for (var i = 1; i < s.length; i++) {
    final p = s[i - 1], q = s[i];
    d.addAll([q.t - p.t, q.x - p.x, q.y - p.y, _mod(q.heading - p.heading + 512, 1024) - 512, q.layer]);
  }
  final f = s.first;
  return (xDm: f.x, yDm: f.y, heading: f.heading, layer: f.layer, d: d);
}

int _byteCompare(String a, String b) {
  final x = utf8.encode(a), y = utf8.encode(b);
  final n = math.min(x.length, y.length);
  for (var i = 0; i < n; i++) {
    if (x[i] != y[i]) return x[i] - y[i];
  }
  return x.length - y.length;
}

/// A string as JSON.stringify writes it (control characters as \u00xx lower case).
String _jsonString(String s) {
  final b = StringBuffer('"');
  for (final c in s.runes) {
    switch (c) {
      case 0x22:
        b.write(r'\"');
      case 0x5C:
        b.write(r'\\');
      case 0x08:
        b.write(r'\b');
      case 0x0C:
        b.write(r'\f');
      case 0x0A:
        b.write(r'\n');
      case 0x0D:
        b.write(r'\r');
      case 0x09:
        b.write(r'\t');
      default:
        if (c < 0x20) {
          b.write('\\u${c.toRadixString(16).padLeft(4, '0')}');
        } else {
          b.writeCharCode(c);
        }
    }
  }
  b.write('"');
  return b.toString();
}

/// Canonical JSON of "Otisk stavu": no spaces, keys by bytes, integers only.
String canonicalState(Object? v) {
  if (v == null) return 'null';
  if (v is bool) return v ? 'true' : 'false';
  if (v is int) return '$v';
  if (v is double) {
    if (v != v.truncateToDouble() || !v.isFinite) throw FormatException('canonical: not an integer: $v');
    return '${v.toInt()}';
  }
  if (v is String) return _jsonString(v);
  if (v is List) return '[${v.map(canonicalState).join(',')}]';
  if (v is Map) {
    final keys = v.keys.cast<String>().toList()..sort(_byteCompare);
    return '{${keys.map((k) => '${_jsonString(k)}:${canonicalState(v[k])}').join(',')}}';
  }
  throw FormatException('canonical: unsupported ${v.runtimeType}');
}

({String canonical, int fp}) fingerprint(Object? state) {
  final c = canonicalState(state);
  return (canonical: c, fp: fnv1a32(c));
}

/// World heading (radians, CCW from east) → Pose.heading (0..1023, 0 = north, clockwise).
int headingUnits(double h) => _mod(((math.pi / 2 - h) * 512 / math.pi).round(), 1024);

/// Pose.heading → world heading (radians, CCW from east).
double headingRad(int u) => math.pi / 2 - u * math.pi / 512;

String hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

Uint8List? unhex(String s) {
  if (!RegExp(r'^([0-9a-f]{2})*$').hasMatch(s)) return null;
  return Uint8List.fromList([for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);
}

/// A message from its proto3 JSON (vectors) to bytes.
Uint8List encodeJson(String dir, Object? msg) {
  final m = dir == 'client' ? ClientMsg() : ServerMsg();
  m.mergeFromProto3Json(msg);
  return normalized(m).writeToBuffer();
}

// ---------- crew link code and badges (ops partyCode, partyBytes, badges)

const _b32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

/// base32 RFC 4648, upper case, no padding.
String partyCode(List<int> b) {
  final out = StringBuffer();
  var acc = 0, bits = 0;
  for (final x in b) {
    acc = (acc << 8) | x;
    bits += 8;
    while (bits >= 5) {
      out.write(_b32[(acc >> (bits - 5)) & 31]);
      bits -= 5;
    }
    acc &= (1 << bits) - 1;
  }
  if (bits > 0) out.write(_b32[(acc << (5 - bits)) & 31]);
  return out.toString();
}

/// A link code back to n bytes; lower case and trailing '=' tolerated; null when not canonical.
Uint8List? partyBytes(String code, int n) {
  final c = code.trim().toUpperCase().replaceFirst(RegExp(r'=+$'), '');
  final out = <int>[];
  var acc = 0, bits = 0;
  for (final ch in c.split('')) {
    final v = _b32.indexOf(ch);
    if (v < 0) return null;
    acc = (acc << 5) | v;
    bits += 5;
    if (bits >= 8) {
      out.add((acc >> (bits - 8)) & 255);
      bits -= 8;
      acc &= (1 << bits) - 1;
    }
  }
  final b = Uint8List.fromList(out);
  return b.length == n && partyCode(b) == c ? b : null;
}

/// People badges: thresholds reached and the next one (0 = all).
({int badges, int next}) badges(int met, List<int> thresholds) {
  var k = 0, next = 0;
  for (final t in thresholds) {
    if (met >= t) {
      k++;
    } else if (next == 0) {
      next = t;
    }
  }
  return (badges: k, next: next);
}

// ---------- S4: one table ("Tah jako čísla", "Výsledek u stolu")

/// Integer fields of each table game's action in Move.a order ("path": the whole draughts path).
const moveFields = <String, List<String>>{
  'piskvorky': ['cell'],
  'ctyri': ['col'],
  'reversi': ['cell'],
  'dama': ['path'],
  'mlyn': ['from', 'to', 'remove'],
  'sachy': ['from', 'to'],
};

/// Seat 1 (host) plays the rules side player, seat 2 (guest) ai.
String seatSide(int seat) => seat == 2 ? 'ai' : 'player';

/// A table game's action as the numbers of Move.a; null when it is not a move.
List<int>? moveNumbers(String game, Map<String, Object?> action) {
  final fs = moveFields[game];
  if (fs == null) return null;
  final out = <int>[];
  for (final f in fs) {
    final v = action[f];
    if (f == 'path') {
      if (v is! List || v.length < 2 || !v.every((x) => x is int)) return null;
      out.addAll(v.cast<int>());
    } else {
      if (v is! int) return null;
      out.add(v);
    }
  }
  return out;
}

/// The action of Move.a played from a seat; null for a wrong count, seat or game.
Map<String, Object?>? moveAction(String game, List<int> a, int seat) {
  final fs = moveFields[game];
  if (fs == null || (seat != 1 && seat != 2)) return null;
  final act = <String, Object?>{'by': seatSide(seat)};
  if (fs.first == 'path') {
    if (a.length < 2) return null;
    act['path'] = [...a];
    return act;
  }
  if (a.length != fs.length) return null;
  for (var i = 0; i < fs.length; i++) {
    act[fs[i]] = a[i];
  }
  return act;
}

/// The end of a table game for one seat and its stars (win 3, draw 1, else 0).
/// end: done | left | timeout | forfeit | mismatch | expired | replaced.
({String outcome, int stars}) tableOutcome(int seat, String end, String winner, int loser) {
  var outcome = 'void';
  if (end == 'done') {
    if (winner == 'draw') {
      outcome = 'draw';
    } else if (winner == seatSide(seat)) {
      outcome = 'win';
    } else if (winner == 'player' || winner == 'ai') {
      outcome = 'lose';
    }
  } else if (end == 'left' || end == 'timeout' || end == 'forfeit') {
    if (loser == seat) {
      outcome = 'lose';
    } else if (loser == 3 - seat) {
      outcome = 'win';
    }
  }
  return (outcome: outcome, stars: outcome == 'win' ? 3 : (outcome == 'draw' ? 1 : 0));
}

/// MatchEnd.reason as the name used by tableOutcome (EndReason in coop.proto).
String endName(EndReason k) => switch (k) {
  EndReason.END_DONE => 'done',
  EndReason.END_LEFT => 'left',
  EndReason.END_TIMEOUT => 'timeout',
  EndReason.END_FORFEIT => 'forfeit',
  EndReason.END_MISMATCH => 'mismatch',
  EndReason.END_EXPIRED => 'expired',
  EndReason.END_REPLACED => 'replaced',
  _ => 'void',
};

/// Clears scalar fields that hold their default value, recursively, so the bytes follow "Kódování
/// zpráv" (defaults are not written; Dart protobuf writes a field once it was set, even to 0).
T normalized<T extends GeneratedMessage>(T m) {
  for (final fi in m.info_.byIndex) {
    final tag = fi.tagNumber;
    if (!m.hasField(tag)) continue;
    final v = m.getField(tag);
    if (fi.isRepeated) {
      if (v is List) {
        for (final x in v) {
          if (x is GeneratedMessage) normalized(x);
        }
      }
      continue;
    }
    if (v is GeneratedMessage) {
      normalized(v);
      continue;
    }
    final isDefault = switch (v) {
      int x => x == 0,
      Int64 x => x == Int64.ZERO,
      bool x => !x,
      String x => x.isEmpty,
      List x => x.isEmpty,
      ProtobufEnum x => x.value == 0,
      _ => false,
    };
    if (isDefault) m.clearField(tag);
  }
  return m;
}

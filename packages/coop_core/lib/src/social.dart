import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:shared_gen/coop_pb.dart' show NoteKind, SignalKind, ThingKind;
import 'package:shared_gen/shared_gen.dart';

import 'identity.dart';
import 'rules.dart';

/// Spolu S2 without UI (specs/coop.md v4 "Signály, parta a kontakty"): signal groups and their
/// texts, the thing an invitation points at, the high five and convoy detector and the lists the
/// device keeps (muted, blocked, people, crew, money caps). Port of web/src/coop/social.ts.

const standingSignals = [
  SignalKind.SIGNAL_HELLO,
  SignalKind.SIGNAL_THANKS,
  SignalKind.SIGNAL_SORRY,
  SignalKind.SIGNAL_NICE,
  SignalKind.SIGNAL_FOLLOW_ME,
  SignalKind.SIGNAL_WAIT,
  SignalKind.SIGNAL_COMING,
  SignalKind.SIGNAL_MUST_GO,
];
const inviteSignals = [
  SignalKind.SIGNAL_INVITE_GAME,
  SignalKind.SIGNAL_INVITE_RACE,
  SignalKind.SIGNAL_INVITE_MEET,
  SignalKind.SIGNAL_INVITE_PHOTO,
  SignalKind.SIGNAL_INVITE_CONVOY,
];
const afterGameSignals = [SignalKind.SIGNAL_GOOD_GAME, SignalKind.SIGNAL_REMATCH, SignalKind.SIGNAL_ONE_MORE];

bool isInvite(SignalKind k) => inviteSignals.contains(k);

String _camel(String upper) {
  final parts = upper.toLowerCase().split('_');
  return parts.first + parts.skip(1).map((p) => p.isEmpty ? '' : p[0].toUpperCase() + p.substring(1)).join();
}

MessageKey _key(String k) => MessageKey.values.firstWhere((m) => m.key == k, orElse: () => MessageKey.values.first);

/// `coopSig_<druh>`: SIGNAL_FOLLOW_ME → coopSig_followMe.
MessageKey signalKey(SignalKind k) => _key('coopSig_${_camel(k.name.replaceFirst('SIGNAL_', ''))}');

/// `coopNote_<druh>`: NOTE_VIEW → coopNote_view.
MessageKey noteKey(NoteKind k) => _key('coopNote_${_camel(k.name.replaceFirst('NOTE_', ''))}');

/// A message key by its string (`mg_<id>`, `coopAdj_3` …), null when missing.
MessageKey? messageKey(String k) {
  for (final m in MessageKey.values) {
    if (m.key == k) return m;
  }
  return null;
}

class ThingRef {
  const ThingRef(this.kind, this.index);
  final ThingKind kind;
  final int index;
}

class Pt {
  const Pt(this.x, this.y);
  final double x, y;
}

class SpotPt extends Pt {
  const SpotPt(super.x, super.y, {required this.minigame, required this.kind});
  final String minigame, kind;
}

/// The game data an invitation can point at (indices in the coop lists = pack order).
class ThingWorld {
  const ThingWorld({
    required this.spots,
    required this.landmarks,
    required this.districts,
    this.meet,
    this.ownDistrict,
  });
  final List<SpotPt> spots;
  final List<Pt> landmarks;
  final List<Pt> districts;
  final int? meet;
  final int? ownDistrict;
}

int _nearest(List<Pt> pts, double x, double y, double range, bool Function(int) ok) {
  var best = -1;
  var bd = range * range;
  for (var i = 0; i < pts.length; i++) {
    if (!ok(i)) continue;
    final p = pts[i];
    final d = (p.x - x) * (p.x - x) + (p.y - y) * (p.y - y);
    if (d <= bd) {
      bd = d;
      best = i;
    }
  }
  return best;
}

/// The thing of an invitation around (x, y) ("Věc pozvánky"); null = none in range.
ThingRef? pickThing(SignalKind k, ThingWorld w, double x, double y, double range) {
  int i;
  switch (k) {
    case SignalKind.SIGNAL_INVITE_GAME:
      i = _nearest(w.spots, x, y, range, (j) => w.spots[j].minigame != '');
      return i < 0 ? null : ThingRef(ThingKind.THING_SPOT, i);
    case SignalKind.SIGNAL_INVITE_PHOTO:
      i = _nearest(w.spots, x, y, range, (j) => w.spots[j].kind == 'photo');
      return i < 0 ? null : ThingRef(ThingKind.THING_SPOT, i);
    case SignalKind.SIGNAL_INVITE_MEET:
      final m = w.meet;
      if (m != null && m < w.landmarks.length) return ThingRef(ThingKind.THING_LANDMARK, m);
      i = _nearest(w.landmarks, x, y, range, (_) => true);
      return i < 0 ? null : ThingRef(ThingKind.THING_LANDMARK, i);
    case SignalKind.SIGNAL_INVITE_RACE:
      i = _nearest(w.landmarks, x, y, range, (_) => true);
      return i < 0 ? null : ThingRef(ThingKind.THING_LANDMARK, i);
    case SignalKind.SIGNAL_INVITE_CONVOY:
      i = _nearest(w.districts, x, y, range, (j) => j != w.ownDistrict);
      if (i < 0 && w.ownDistrict != null) i = w.ownDistrict!;
      return i < 0 ? null : ThingRef(ThingKind.THING_DISTRICT, i);
    default:
      return null;
  }
}

/// Things of a sign (v5 "Cedulky"): the nearest spot with a game, landmark, photo spot.
ThingRef? noteThing(NoteKind k, ThingWorld w, double x, double y, double range) => switch (k) {
  NoteKind.NOTE_GAME => pickThing(SignalKind.SIGNAL_INVITE_GAME, w, x, y, range),
  NoteKind.NOTE_LANDMARK => pickThing(SignalKind.SIGNAL_INVITE_RACE, w, x, y, range),
  NoteKind.NOTE_PHOTO => pickThing(SignalKind.SIGNAL_INVITE_PHOTO, w, x, y, range),
  _ => null,
};

/// Centre of a ring (metres, x y pairs): the mean of its points.
Pt ringCentre(List<double> ring) {
  double x = 0, y = 0;
  final n = ring.length ~/ 2;
  for (var i = 0; i < n; i++) {
    x += ring[2 * i];
    y += ring[2 * i + 1];
  }
  return n > 0 ? Pt(x / n, y / n) : const Pt(0, 0);
}

// ---------- high five and convoy ("Plácnutí a konvoj")

class Mover {
  const Mover(this.x, this.y, this.vx, this.vy, this.layer, [this.key = '']);
  final double x, y, vx, vy;
  final int layer;
  final String key;
}

class Encounter {
  const Encounter(this.kind, this.key);

  /// highfive | convoy
  final String kind;
  final String key;
}

/// Pure detector: call every frame with the own car and the drawn peers (key = id hex).
class Encounters {
  Encounters(this.t);
  final TuningCoop t;
  final Map<String, double> _lastFive = {};
  final Map<String, double> _together = {};

  List<Encounter> update(double nowS, double dt, Mover own, List<Mover> peers) {
    final out = <Encounter>[];
    final ownSpeed = math.sqrt(own.vx * own.vx + own.vy * own.vy);
    final seen = <String>{};
    for (final p in peers) {
      seen.add(p.key);
      if (p.layer != own.layer) {
        _together.remove(p.key);
        continue;
      }
      final d = math.sqrt((p.x - own.x) * (p.x - own.x) + (p.y - own.y) * (p.y - own.y));
      final rel = math.sqrt((p.vx - own.vx) * (p.vx - own.vx) + (p.vy - own.vy) * (p.vy - own.vy));
      final last = _lastFive[p.key];
      if (d < t.highfiveM && rel >= t.highfiveMinMps && (last == null || nowS - last >= t.highfiveCooldownS)) {
        _lastFive[p.key] = nowS;
        out.add(Encounter('highfive', p.key));
      }
      if (d <= t.convoyM && ownSpeed >= t.convoyMinMps && math.sqrt(p.vx * p.vx + p.vy * p.vy) >= t.convoyMinMps) {
        var s = (_together[p.key] ?? 0) + dt;
        if (s >= t.convoyTickS) {
          s -= t.convoyTickS;
          out.add(Encounter('convoy', p.key));
        }
        _together[p.key] = s;
      } else {
        _together.remove(p.key);
      }
    }
    _together.removeWhere((k, _) => !seen.contains(k));
    return out;
  }
}

// ---------- lists on the device (every access in try/catch)

const mutedKey = 'metropole:coopMuted';
const blockedKey = 'metropole:coopBlocked';
const peopleKey = 'metropole:coopPeople';
const partyKey = 'metropole:coopParty';
const ecoKey = 'metropole:coopEco';
const coopOnKey = 'metropole:coopOn';
const tracesOnKey = 'metropole:coopTraces';
const cardsKey = 'metropole:coopCards';
const pushKey = 'metropole:coopPush';

class PersonRef {
  const PersonRef(this.id, this.name, [this.day = 0]);
  final String id;
  final Name name;
  final int day;
  Map<String, Object?> toJson() => {'id': id, 'name': name.toList(), 'day': day};
  Map<String, Object?> toPeerJson() => {'id': id, 'name': name.toList()};
}

Object? readJson(KeyStore? store, String key) {
  try {
    final raw = store?.getItem(key);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw);
  } catch (_) {
    return null;
  }
}

void writeJson(KeyStore? store, String key, Object? v) {
  try {
    store?.setItem(key, jsonEncode(v));
  } catch (_) {
    // blocked storage: kept until the next start
  }
}

Name? _nameOf(Object? v) {
  if (v is! List || v.length != 3 || !v.every((x) => x is int && x >= 0)) return null;
  return Name(v[0] as int, v[1] as int, v[2] as int);
}

List<PersonRef> _people(Object? v, {bool withDay = false}) {
  if (v is! List) return [];
  final out = <PersonRef>[];
  for (final p in v) {
    if (p is! Map || p['id'] is! String) return [];
    final n = _nameOf(p['name']);
    if (n == null) return [];
    if (withDay && p['day'] is! int) return [];
    out.add(PersonRef(p['id'] as String, n, withDay ? p['day'] as int : 0));
  }
  return out;
}

/// The settings switch (default on, K3); storage errors read as on.
bool readSwitch(KeyStore? store, String key, {bool fallback = true}) {
  try {
    final v = store?.getItem(key);
    if (v == null) return fallback;
    return v != '0';
  } catch (_) {
    return fallback;
  }
}

void writeSwitch(KeyStore? store, String key, bool on) {
  try {
    store?.setItem(key, on ? '1' : '0');
  } catch (_) {}
}

/// What the device keeps for Spolu S2 (specs/coop.md v4): muted, blocked, people met, crew, money caps.
class DeviceLists {
  DeviceLists(this._store, this._codeBytes)
    : muted = _people(readJson(_store, mutedKey)),
      blocked = _people(readJson(_store, blockedKey)),
      people = _people(readJson(_store, peopleKey), withDay: true);

  final KeyStore? _store;
  final int _codeBytes;
  List<PersonRef> muted, blocked, people;

  bool isMuted(String id) => muted.any((p) => p.id == id);
  bool isBlocked(String id) => blocked.any((p) => p.id == id);

  void setMuted(String id, Name name, bool on) {
    muted = [...muted.where((p) => p.id != id), if (on) PersonRef(id, name)];
    writeJson(_store, mutedKey, muted.map((p) => p.toPeerJson()).toList());
  }

  void setBlocked(String id, Name name, bool on) {
    blocked = [...blocked.where((p) => p.id != id), if (on) PersonRef(id, name)];
    writeJson(_store, blockedKey, blocked.map((p) => p.toPeerJson()).toList());
  }

  List<Uint8List> blockedIds() => [
    for (final p in blocked)
      if (unhex(p.id) case final b? when b.length == 16) b,
  ];

  /// A first meeting stamps the People page; true when the person is new.
  bool meet(String id, Name name, int day) {
    if (people.any((p) => p.id == id)) return false;
    people = [...people, PersonRef(id, name, day)];
    writeJson(_store, peopleKey, people.map((p) => p.toJson()).toList());
    return true;
  }

  Uint8List? party() {
    try {
      final b = unhex(_store?.getItem(partyKey) ?? '');
      return b != null && b.length == _codeBytes ? b : null;
    } catch (_) {
      return null;
    }
  }

  void setParty(List<int>? code) {
    try {
      _store?.setItem(partyKey, code == null ? '' : hex(code));
    } catch (_) {}
  }

  Object? readEco() => readJson(_store, ecoKey);
  void writeEco(Object? v) => writeJson(_store, ecoKey, v);
}

// The Spolu race host (specs/raceworld.md v2 "Závod Spolu", specs/coop.md v8 "Závody", M28-R4):
// the race lives on the server; this host sends the actions as messages and keeps a mirror of the
// P0 state (with the track, so the computer drivers come from aiPos like everyone else's) built
// from RaceOpen, RaceField, RaceState and RaceHit. The clock is the server clock. Own checkpoints,
// damage and hits apply to the mirror at once (the session sees them in the same frame); the
// server's rows win for everyone else and for the player once they are not behind. The phase done
// waits for RaceEnd, so every client ends at the same server time with the same rows.
// Port of web/src/race/spolu.ts; pure (no protobuf: the client maps the messages).
import 'race.dart';
import 'race_world.dart';

/// Messages to the server (the race part of coop.proto ClientMsg).
sealed class RaceSend {
  const RaceSend();
}

class RaceSendNew extends RaceSend {
  const RaceSendNew({
    required this.track,
    required this.laps,
    required this.collisions,
    required this.fp,
    required this.tier,
    required this.ncp,
    required this.lenDm,
  });
  final int track, laps, fp, tier, ncp, lenDm;
  final bool collisions;
}

class RaceSendJoin extends RaceSend {
  const RaceSendJoin(this.race, this.fp, this.tier);
  final int race, fp, tier;
}

class RaceSendReady extends RaceSend {
  const RaceSendReady(this.race);
  final int race;
}

class RaceSendCp extends RaceSend {
  const RaceSendCp(this.race, this.lap, this.cp, this.ms);
  final int race, lap, cp, ms;
}

class RaceSendLeave extends RaceSend {
  const RaceSendLeave(this.race);
  final int race;
}

class RaceSendDmg extends RaceSend {
  const RaceSendDmg(this.race, this.hp);
  final int race, hp;
}

class RaceSendHit extends RaceSend {
  const RaceSendHit(this.race, this.k, this.ms, this.dv, this.by);
  final int race, k, ms, dv, by;
}

/// Phases of RacePhase in enum order, outs of RaceOut in enum order.
const racePhases = ['none', 'open', 'gather', 'lights', 'run', 'done'];
const raceOuts = ['', 'gaveup', 'away', 'dnf', 'wrecked'];
const _rank = {'none': 0, 'open': 1, 'gather': 2, 'lights': 3, 'run': 4, 'done': 5};

/// A name of a person (coop Name), or null.
typedef RaceName = ({int adj, int noun, int num});

/// The server's view of the room race (RaceOpen), plain numbers.
class RaceOpenInfo {
  RaceOpenInfo({
    required this.race,
    required this.track,
    required this.startMs,
    required this.from,
    required this.laps,
    required this.collisions,
    required this.fp,
    required this.phase,
    required this.people,
  });
  final int race, track, startMs, from, laps, fp, people;
  final bool collisions;
  String phase;
}

class RaceRacerInfo {
  const RaceRacerInfo({required this.id, required this.slot, required this.tier, required this.grid, this.name});
  final String id;
  final int slot, tier, grid;
  final RaceName? name;
}

class RaceFieldInfo {
  const RaceFieldInfo({
    required this.race,
    required this.racers,
    required this.ai,
    required this.level,
    required this.seed,
    required this.startMs,
    required this.laps,
  });
  final int race, ai, level, seed, startMs, laps;
  final List<RaceRacerInfo> racers;
}

class RaceRowInfo {
  const RaceRowInfo({
    required this.i,
    required this.lap,
    required this.cp,
    required this.cpMs,
    required this.ms,
    required this.best,
    required this.out,
    required this.hp,
    required this.td,
    this.wCps = 0,
    this.wMs = 0,
  });
  final int i, lap, cp, cpMs, ms, best, hp, td, wCps, wMs;
  final String out;
}

class RaceBestInfo {
  const RaceBestInfo({required this.id, required this.name, required this.ms, required this.lapMs});
  final String id;
  final RaceName? name;
  final int ms, lapMs;
}

class RaceRecordInfo {
  const RaceRecordInfo({required this.track, this.day, this.all});
  final int track;
  final RaceBestInfo? day, all;
}

class RaceEndInfo {
  const RaceEndInfo({required this.race, required this.order, required this.record, required this.endMs});
  final int race, endMs;
  final List<int> order;
  final RaceRecordInfo? record;
}

/// The link to the coop client this host needs.
abstract interface class RaceLink {
  int serverNowMs();
  void send(RaceSend m);
}

/// Lowercase hex of an id (32 characters for the 16-byte device id).
String raceHexId(List<int> b) => [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();

RaceEntry _human(String id, int tier) => RaceEntry(id, tier);

typedef _Hit = ({int k, int ms, int dv, String by});

class SpoluRaceHost implements RaceHost {
  SpoluRaceHost(RaceConfig config, this.link, this.me, this.dmgRateMs, this.hitEchoMs) : race = Race(config);

  @override
  final Race race;
  final RaceLink link;
  @override
  final String me;
  final int dmgRateMs;

  /// race.derby.hit_echo_ms: an own hit without an echo by then was refused.
  final int hitEchoMs;

  /// The connection was lost during the race: finish locally against the computer.
  bool lost = false;
  @override
  bool get shared => !lost;

  /// Server id of the race (0 until RaceOpen).
  int id = 0;

  /// People of the last RaceField (racer index order).
  List<RaceRacerInfo> racers = const [];

  /// RaceEnd once it came.
  RaceEndInfo? end;

  /// Refused ('busy', 'full', 'pack', 'closed'): the session ends.
  String? refused;
  int _readyAt = -1 << 40;
  int _dmgSent = 0;
  int _dmgAt = -1 << 40;
  final List<_Hit> _serverHits = [];
  final List<({_Hit h, int at})> _pendingHits = [];

  @override
  int now() => link.serverNowMs();

  @override
  int? endAt() => end?.endMs;

  @override
  void advance(double dtMs) {
    if (refused != null) {
      race.phase = 'none';
      return;
    }
    if (race.phase == 'none') return;
    race.tick(now());
    // done only from RaceEnd (or when the link is lost: then the local end, spec "Výpadek spojení")
    if (end != null) {
      race.phase = 'done';
    } else if (race.phase == 'done' && !lost) {
      race.phase = 'run';
    }
    // An own hit without an echo was refused by the server (late, over the cap): drop it.
    final n = _pendingHits.length;
    if (!lost) _pendingHits.removeWhere((p) => now() - p.at > hitEchoMs);
    if (_pendingHits.length != n) _syncHits();
    _flushDmg();
  }

  /// Announce: RaceNew; the mirror is open until RaceOpen says more.
  @override
  void announce({
    required int track,
    required int laps,
    required bool collisions,
    required int fp,
    required int tier,
    required int seed,
  }) {
    race.apply({
      'op': 'announce',
      'id': me,
      'track': track,
      'laps': laps,
      'collisions': collisions,
      'fp': fp,
      'tier': tier,
      'seed': 0,
      'now': now(),
      'alone': false,
    });
    link.send(
      RaceSendNew(
        track: track,
        laps: laps,
        collisions: collisions,
        fp: fp,
        tier: tier,
        ncp: race.ncp,
        lenDm: race.lenDm,
      ),
    );
  }

  /// Enter the open race of the room (RaceJoin); the session starts with the field that names me.
  void join(RaceOpenInfo open, int tier) {
    id = open.race;
    onOpen(open);
    link.send(RaceSendJoin(open.race, open.fp, tier));
  }

  @override
  void ready() {
    final n = now();
    if (id != 0 && n - _readyAt >= 1000) {
      _readyAt = n;
      link.send(RaceSendReady(id));
    }
  }

  @override
  void cp(int lap, int cp, int ms) {
    race.apply({'op': 'cp', 'id': me, 'lap': lap, 'cp': cp, 'ms': ms, 'now': race.t0 + ms});
    if (race.last == 'ok' && id != 0) link.send(RaceSendCp(id, lap, cp, ms));
  }

  @override
  void leave(String why) {
    race.apply({'op': 'leave', 'id': me, 'why': why, 'now': now()});
    if (id != 0) link.send(RaceSendLeave(id));
  }

  @override
  void damage(int dv, String kind, String by) {
    race.apply({'op': 'damage', 'id': me, 'dv': dv, 'kind': kind, 'by': by, 'now': now()});
    _flushDmg();
  }

  /// Own hit: into the mirror until its echo (the server's order decides the cap for everyone).
  @override
  void hit(int k, int ms, int dv, String by) {
    race.apply({'op': 'hit', 'k': k, 'ms': ms, 'dv': dv, 'by': by, 'now': now()});
    if (race.last == 'ok' && id != 0) {
      _pendingHits.add((h: (k: k, ms: ms, dv: dv, by: by), at: now()));
      link.send(RaceSendHit(id, k, ms, dv, by == me ? 1 : 0));
    }
  }

  @override
  void close() {
    // Results closed: the server frees the room when everyone has (RaceLeave in done).
    if (id != 0 && end != null) link.send(RaceSendLeave(id));
    race.apply({'op': 'close'});
  }

  /// The own damage to the server, at most one rise per race.derby.dmg_rate_s (RaceDmg).
  void _flushDmg() {
    final e = _mine();
    if (e == null || id == 0 || e.hp <= _dmgSent) return;
    final n = now();
    if (n - _dmgAt < dmgRateMs) return;
    _dmgAt = n;
    _dmgSent = e.hp;
    link.send(RaceSendDmg(id, e.hp));
  }

  RaceEntry? _mine() {
    for (final e in race.entries) {
      if (e.id == me && e.ai < 0) return e;
    }
    return null;
  }

  // ---------- from the server

  void onOpen(RaceOpenInfo o) {
    if (id == 0) id = o.race;
    if (o.race != id) return;
    if (o.phase == 'none') {
      if (end == null) refused = 'closed';
      return;
    }
    race
      ..t0 = o.startMs
      ..track = o.track
      ..laps = o.laps
      ..collisions = o.collisions
      ..fp = o.fp;
    if (_rank[o.phase]! > _rank[race.phase]! && o.phase != 'done') race.phase = o.phase;
  }

  void onRefuse(int r, String why) {
    if (id != 0 && r != id && why != 'busy') return;
    refused = why;
    race.phase = 'none';
  }

  /// RaceField: rebuild the entries (people in entry order, then the computer drivers).
  void onField(RaceFieldInfo f) {
    if (id == 0) id = f.race;
    if (f.race != id) return;
    final old = {
      for (final e in race.entries)
        if (e.ai < 0) e.id: e,
    };
    final entries = <RaceEntry>[];
    for (final r in f.racers) {
      final e = old[r.id] ?? _human(r.id, r.tier);
      e
        ..tier = r.tier
        ..grid = r.grid;
      entries.add(e);
    }
    for (var k = 0; k < f.ai; k++) {
      entries.add(RaceEntry('ai$k', f.level - 1, ai: k, grid: f.racers.length + k));
    }
    racers = f.racers;
    race
      ..entries = entries
      ..seed = f.seed
      ..level = f.level
      ..t0 = f.startMs
      ..laps = f.laps
      ..slots = f.racers.where((r) => r.grid >= 0).length;
    race.forgetDrivers();
    // The computer drivers are in: the gather has begun (the mirror's own tick must not fill again).
    if (f.ai > 0 && _rank[race.phase]! < _rank['gather']!) race.phase = 'gather';
    if (_rank[race.phase]! < _rank['open']!) race.phase = 'open';
  }

  /// RaceState: the server's rows; mine only when it is not behind the mirror.
  void onState(List<RaceRowInfo> rows) {
    final ncp = race.ncp;
    for (final r in rows) {
      if (r.i >= racers.length) continue;
      final rc = racers[r.i];
      RaceEntry? e;
      for (final x in race.entries) {
        if (x.id == rc.id && x.ai < 0) e = x;
      }
      if (e == null) continue;
      if (e.id == me) {
        final behind = r.lap * ncp + r.cp < e.lap * ncp + e.cp || (r.ms < 0 && e.ms >= 0);
        if (behind && r.out == '') {
          if (r.hp > e.hp) e.hp = r.hp;
          continue;
        }
      }
      e
        ..lap = r.lap
        ..cp = r.cp
        ..cpMs = r.cpMs
        ..ms = r.ms
        ..best = r.best
        ..out = r.out
        ..td = r.td
        ..wCps = r.wCps
        ..wMs = r.wMs;
      if (e.id != me || r.hp > e.hp) e.hp = r.hp;
    }
  }

  /// RaceHit from the server (by = racer index + 1): the server's list, then own hits not yet echoed.
  void onHit(int k, int ms, int dv, int by) {
    final bid = by > 0 && by - 1 < racers.length ? racers[by - 1].id : '';
    if (_serverHits.any((h) => h.k == k && h.ms == ms && h.dv == dv && h.by == bid)) return; // resent after a reconnect
    _serverHits.add((k: k, ms: ms, dv: dv, by: bid));
    final i = _pendingHits.indexWhere((p) => p.h.k == k && p.h.ms == ms && p.h.dv == dv);
    if (i >= 0) _pendingHits.removeAt(i);
    _syncHits();
  }

  void _syncHits() {
    race.hits = [
      for (final h in [..._serverHits, ..._pendingHits.map((p) => p.h)]) RaceHit(k: h.k, ms: h.ms, dv: h.dv, by: h.by),
    ];
    race.forgetDrivers();
  }

  void onEnd(RaceEndInfo e) {
    if (e.race != id) return;
    end = e;
    race.phase = 'done';
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:game_loop/game_loop.dart';
import 'package:rules_core/vector_test_support.dart' show repoRoot;
import 'package:shared_gen/shared_gen.dart' show Tuning;
import 'package:test/test.dart';

/// specs/raceworld.md v2 "Závod Spolu" (F-230): the Spolu host mirrors the server's race (the same
/// cases as web/test/raceSpolu.test.ts).
final tuning = Tuning.fromYaml(File('$repoRoot/content/tuning.yaml').readAsStringSync());
final rt = tuning.race;
final a = 'a' * 32, b = 'b' * 32;

List<num> _nums(Object? v) => (v as List).cast<num>();

final RaceTrackDef track = () {
  final sc = jsonDecode(File('$repoRoot/scenarios/race/grid_hold.json').readAsStringSync()) as Map<String, Object?>;
  final i0 = (sc['inputs'] as List).first as Map<String, Object?>;
  return raceTrackFromLine(
    't',
    _nums(i0['track_m']),
    _nums(i0['cps_m']),
    [for (final g in i0['grid_m'] as List) _nums(g)],
    _nums(i0['staging_m']),
    (i0['half_width_m'] as num).toDouble(),
    2,
  );
}();

class _Link implements RaceLink {
  int now = 1000000;
  final sent = <RaceSend>[];
  @override
  int serverNowMs() => now;
  @override
  void send(RaceSend m) => sent.add(m);
}

({SpoluRaceHost h, _Link l}) host(String me) {
  final l = _Link();
  return (h: SpoluRaceHost(raceConfigOf(tuning, track.p0), l, me, rt.derby.dmgRateS * 1000, rt.derby.hitEchoMs), l: l);
}

final t0 = 1000000 + rt.offerS * 1000;
RaceOpenInfo open({String phase = 'open'}) => RaceOpenInfo(
  race: 5,
  track: 0,
  startMs: t0,
  from: 1,
  laps: 2,
  collisions: true,
  fp: 0,
  phase: phase,
  people: 1,
);
RaceFieldInfo field(int ai) => RaceFieldInfo(
  race: 5,
  ai: ai,
  level: 2,
  seed: 99,
  startMs: t0,
  laps: 2,
  racers: [
    RaceRacerInfo(id: a, slot: 1, tier: 1, grid: 0),
    RaceRacerInfo(id: b, slot: 2, tier: 1, grid: 1),
  ],
);
RaceRowInfo row(int i, int lap, int cp, int cpMs, {int ms = -1, String out = '', int hp = 0, int wCps = 0, int wMs = 0}) =>
    RaceRowInfo(i: i, lap: lap, cp: cp, cpMs: cpMs, ms: ms, best: -1, out: out, hp: hp, td: 0, wCps: wCps, wMs: wMs);
RaceEntry entry(SpoluRaceHost h, String id) => h.race.entries.firstWhere((x) => x.id == id);
List<Object> hits(SpoluRaceHost h) => [for (final x in h.race.hits) x.toJson()];

void main() {
  test('announces through the server with the P0 track size', () {
    final (:h, :l) = host(a);
    h.announce(track: 0, laps: 2, collisions: true, fp: 0, tier: 1, seed: 1);
    final m = l.sent.first as RaceSendNew;
    expect([m.track, m.laps, m.collisions, m.ncp, m.lenDm], [0, 2, true, h.race.ncp, h.race.lenDm]);
    expect(h.race.phase, 'open');
    h.onOpen(open());
    expect(h.id, 5);
    expect(h.race.t0, t0);
    expect(h.shared, isTrue);
  });

  test('builds the field: people in racer order, then the computer drivers', () {
    final (:h, l: _) = host(b);
    h.join(open(), 1);
    h.onField(field(4));
    expect([for (final x in h.race.entries) '${x.id}:${x.ai}:${x.grid}'], [
      '$a:-1:0',
      '$b:-1:1',
      'ai0:0:2',
      'ai1:1:3',
      'ai2:2:4',
      'ai3:3:5',
    ]);
    expect(h.race.entries[2].tier, 1);
    expect(h.race.phase, 'gather');
    expect(h.race.slots, 2);
  });

  test('applies own checkpoints at once and keeps them over an older server row', () {
    final (:h, :l) = host(a);
    h.join(open(), 1);
    h.onField(field(4));
    l.now = t0 + 1000;
    h.advance(0);
    expect(h.race.phase, 'run');
    h.cp(0, 1, 15000);
    expect(h.race.last, 'ok');
    final cp = l.sent.last as RaceSendCp;
    expect([cp.race, cp.lap, cp.cp, cp.ms], [5, 0, 1, 15000]);
    h.onState([row(0, 0, 0, 0), row(1, 0, 2, 20000)]);
    expect([entry(h, a).lap, entry(h, a).cp], [0, 1]);
    expect([entry(h, b).cp, entry(h, b).cpMs], [2, 20000]);
  });

  test('ends only with RaceEnd and both mirrors give the same order at end_ms', () {
    final x = [host(a), host(b)];
    final end = t0 + rt.timeCapS * 1000 + 5000;
    for (final p in x) {
      p.h.join(open(), 1);
      p.h.onField(field(4));
      p.l.now = end;
      p.h.advance(0);
      expect(p.h.race.phase, 'run');
      p.h.onState([row(0, 1, 3, 90000), row(1, 1, 2, 88000)]);
      p.h.onEnd(RaceEndInfo(race: 5, order: const [0, 1], record: null, endMs: end - 1000));
      p.h.advance(0);
      expect(p.h.race.phase, 'done');
      expect(p.h.endAt(), end - 1000);
    }
    final ra = [for (final r in x[0].h.race.standings(end - 1000)) r.id];
    final rb = [for (final r in x[1].h.race.standings(end - 1000)) r.id];
    expect(ra, rb);
    expect(ra.indexOf(a), lessThan(ra.indexOf(b)));
  });

  test("ranks wrecked people by the server's wreck progress in every mirror", () {
    final x = [host(a), host(b)];
    final end = t0 + 60000;
    for (final p in x) {
      p.h.join(open(), 1);
      p.h.onField(field(4));
      p.l.now = t0 + 30000;
      p.h.advance(0);
    }
    x[0].h.damage(rt.derby.hp, 'wall', '');
    RaceRowInfo wrecked(int i, int wMs) => row(i, 0, 1, 15000, out: 'wrecked', hp: rt.derby.hp, wCps: 1, wMs: wMs);
    for (final p in x) {
      p.l.now = end;
      p.h.onState([wrecked(0, 31000), wrecked(1, 30500)]);
      p.h.onEnd(RaceEndInfo(race: 5, order: const [0, 1], record: null, endMs: end));
      p.h.advance(0);
    }
    List<String> ids(SpoluRaceHost h) => [
      for (final r in h.race.standings(end))
        if (r.ai < 0) r.id,
    ];
    expect(ids(x[0].h), ids(x[1].h));
    expect(ids(x[0].h), [a, b]);
  });

  test('sends damage at most once per dmg_rate_s and does not double its own hit', () {
    final (:h, :l) = host(a);
    h.join(open(), 1);
    h.onField(field(4));
    l.now = t0 + rt.derby.graceS * 1000 + 1000;
    h.advance(0);
    h.damage(60, 'wall', '');
    h.damage(60, 'wall', '');
    expect(l.sent.whereType<RaceSendDmg>(), hasLength(1));
    l.now += rt.derby.dmgRateS * 1000;
    h.advance(0);
    final dm = l.sent.whereType<RaceSendDmg>().toList();
    expect(dm, hasLength(2));
    expect(dm[1].hp, entry(h, a).hp);
    final ms = l.now - t0;
    h.hit(0, ms, 50, a);
    expect((l.sent.last as RaceSendHit).by, 1);
    h.hit(2, ms, 30, '');
    expect([(l.sent.last as RaceSendHit).k, (l.sent.last as RaceSendHit).by], [2, 0]);
    // B's hit came to the server first, then the echo of A's: the server's order, own pending last.
    h.onHit(1, ms, 40, 2);
    final want = [
      {'k': 1, 'ms': ms, 'dv': 40, 'by': b},
      {'k': 0, 'ms': ms, 'dv': 50, 'by': a},
      {'k': 2, 'ms': ms, 'dv': 30, 'by': ''},
    ];
    expect(hits(h), want);
    h.onHit(0, ms, 50, 1);
    h.onHit(0, ms, 50, 1); // resent after a reconnect
    expect(hits(h), want);
    // No echo for k 2 within hit_echo_ms: the server refused it.
    l.now += rt.derby.hitEchoMs + 1;
    h.advance(0);
    expect(hits(h), want.take(2).toList());
  });

  test('a refusal or a vanished race ends the mirror', () {
    final (:h, l: _) = host(a);
    h.announce(track: 0, laps: 2, collisions: false, fp: 0, tier: 1, seed: 1);
    h.onRefuse(0, 'busy');
    h.advance(0);
    expect(h.race.phase, 'none');
    final j = host(b).h;
    j.join(open(), 1);
    j.onOpen(open(phase: 'none'));
    j.advance(0);
    expect(j.refused, 'closed');
    expect(j.race.phase, 'none');
  });

  test('finishes locally once the link is lost', () {
    final (:h, :l) = host(a);
    h.join(open(), 1);
    h.onField(field(0));
    h.lost = true;
    expect(h.shared, isFalse);
    l.now = t0 + rt.timeCapS * 1000 + 1000;
    h.advance(0);
    expect(h.race.phase, 'done');
  });
}

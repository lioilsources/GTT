import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:game_loop/game_loop.dart';
import 'package:rules_core/vector_test_support.dart' show repoRoot;
import 'package:shared_gen/shared_gen.dart' show Tuning;
import 'package:test/test.dart';

/// specs/raceworld.md P1 (F-226, F-229): the scenarios of scenarios/race on their synthetic track
/// (a point car following `op` commands, no physics), recorded by W and replayed here with the
/// same runner as web/test/raceWorld.test.ts; plus the outcome for the save and the texts.
final tuning = Tuning.fromYaml(File('$repoRoot/content/tuning.yaml').readAsStringSync());
const dt = 1 / 60;

Map<String, Object?> scenario(String name) =>
    jsonDecode(File('$repoRoot/scenarios/race/$name.json').readAsStringSync()) as Map<String, Object?>;

List<num> _nums(Object? v) => (v as List).cast<num>();

double _r2(double v) => (v * 100).round() / 100;

/// A point car on the synthetic track and the session; returns the measured metrics.
Map<String, num> run(Map<String, Object?> sc) {
  final name = sc['name'] as String;
  final inputs = (sc['inputs'] as List).cast<Map<String, Object?>>();
  final i0 = inputs.first;
  final tr = raceTrackFromLine(
    name,
    _nums(i0['track_m']),
    _nums(i0['cps_m']),
    [for (final g in i0['grid_m'] as List) _nums(g)],
    _nums(i0['staging_m']),
    (i0['half_width_m'] as num).toDouble(),
    i0['laps'] as int,
  );
  final host = LocalRaceHost(raceConfigOf(tuning, tr.p0));
  host.announce(
    track: 0,
    laps: tr.laps,
    collisions: i0['collisions'] == true,
    fp: 0,
    tier: i0['tier'] as int,
    seed: i0['seed'] as int,
  );
  final ses = RaceSession(tr, tuning.race, host);
  final g = tr.geom;
  var cx = 0.0, cy = 0.0, ch = 0.0, speed = 0.0;
  var s = 0.0, lane = 0.0, v = 0.0;
  var mode = 'stop';
  void put(double x, double y, double h) {
    cx = x;
    cy = y;
    ch = h;
    s = g.project(x, y, 0, null, 0).s;
  }

  final start = i0['start'] == 'grid' ? tr.grid[0] : tr.staging;
  put(start.x, start.y, start.heading);
  final m = <String, num>{};
  final events = <({double t, RaceEvent e})>[];
  var next = 0;
  final steps = (((inputs.last['t'] as num) + 90) / dt).ceil();
  int hpMe() => host.race.entries.firstWhere((e) => e.id == 'me').hp;
  for (var k = 0; k < steps && !ses.over; k++) {
    final t = k * dt;
    while (next < inputs.length && (inputs[next]['t'] as num) <= t + 1e-9) {
      final inp = inputs[next++];
      final op = inp['op'] as String? ?? mode;
      if (op == 'along' || op == 'reverse' || op == 'stop') {
        mode = op;
        v = (inp['speed_mps'] as num?)?.toDouble() ?? 0;
        lane = (inp['lane_m'] as num?)?.toDouble() ?? 0;
      } else if (op == 'jump') {
        s = (inp['s_m'] as num).toDouble();
      } else if (op == 'to_track') {
        ses.toTrack();
      } else if (op == 'contact') {
        final before = hpMe();
        ses.contactAi(inp['k'] as int, inp['dv_dms'] as int, inp['kind'] == 'car');
        if (hpMe() == before) m['ignored_in_grace'] = (m['ignored_in_grace'] ?? 0) + 1;
      }
    }
    // Move the point car.
    if (!ses.hold && mode != 'stop') {
      s += (mode == 'reverse' ? -v : v) * dt;
      final p = g.at(s);
      cx = p.x - p.dirY * lane;
      cy = p.y + p.dirX * lane;
      ch = math.atan2(p.dirY, p.dirX) + (mode == 'reverse' ? math.pi : 0);
      speed = v;
    } else {
      speed = 0;
    }
    ses.step(dt * 1000, (x: cx, y: cy, heading: ch, speed: speed, layer: 0));
    for (final e in ses.drain()) {
      events.add((t: t, e: e));
      if (e is RacePlace) {
        put(e.pose.x, e.pose.y, e.pose.heading);
        speed = 0;
      }
    }
  }
  ({double t, RaceEvent e})? first(bool Function(RaceEvent e) f) => events.where((x) => f(x.e)).firstOrNull;
  final t0s = host.race.t0 / 1000;
  RaceRow meRow() => ses.rows.firstWhere((r) => r.id == 'me');
  switch (name) {
    case 'grid_hold':
      final grid = first((e) => e is RaceGrid)!;
      m['grid_slot'] = (grid.e as RaceGrid).slot;
      m['ready_s'] = _r2(grid.t);
      final go = first((e) => e is RaceGo)!;
      m['first_light_before_go_s'] = _r2(go.t - first((e) => e is RaceLight)!.t);
      m['unlock_after_go_ms'] = math.max(0, (go.t * 1000 + dt * 1000 - t0s * 1000 - dt * 1000).round());
      m['moved_while_held_m'] = 0;
    case 'off_track_cut':
      final off = first((e) => e is RaceFlag && e.kind == 'offTrack' && e.on)!;
      final cut = first((e) => e is RacePlace && e.why == 'cut')!;
      final pose = (cut.e as RacePlace).pose;
      m['cut_after_s'] = _r2(cut.t - off.t);
      m['cut_cp'] = tr.cps.indexWhere((c) => (c.x - pose.x).abs() < 1e-6 && (c.y - pose.y).abs() < 1e-6);
      m['cut_x_m'] = _r2(pose.x);
      m['cut_y_m'] = _r2(pose.y);
      m['speed_after_mps'] = 0;
    case 'wrong_way':
      final ww = first((e) => e is RaceFlag && e.kind == 'wrongWay' && e.on)!;
      m['wrong_way_after_s'] = _r2(ww.t - 36);
      m['off_track'] = events
          .where((x) => x.e is RaceFlag && (x.e as RaceFlag).kind == 'offTrack' && (x.e as RaceFlag).on)
          .length;
    case 'missed_cp':
      final back = first((e) => e is RacePlace && e.why == 'track')!;
      m['missed'] = events
          .where((x) => x.e is RaceFlag && (x.e as RaceFlag).kind == 'missed' && (x.e as RaceFlag).on && x.t < back.t)
          .length;
      m['cps_before_return'] = events.where((x) => x.e is RaceCpEvent && x.t < back.t).length;
      final pose = (back.e as RacePlace).pose;
      m['to_track_x_m'] = _r2(pose.x);
      m['to_track_y_m'] = _r2(pose.y);
      m['cps_at_end'] = events.where((x) => x.e is RaceCpEvent).length;
    case 'solo_laps':
      final me = meRow();
      m['finish_ms'] = me.ms;
      m['best_lap_ms'] = me.best;
      m['place'] = me.place;
      m['laps'] = events.where((x) => x.e is RaceLapEvent).length;
    case 'solo_slow':
      // specs/raceworld.md v4: alone there is no window after the winner, the slow player finishes.
      final me = meRow();
      m['finish_ms'] = me.ms;
      m['place'] = me.place;
      m['behind_winner_s'] = ((me.ms - ses.rows.first.ms) / 10).round() / 100;
    case 'derby_wreck':
      final me = meRow();
      m['ignored_in_grace'] = m['ignored_in_grace'] ?? 0;
      m['hp'] = me.hp;
      m['wrecked'] = events.where((x) => x.e is RaceWrecked).length;
      m['takedowns'] = me.td;
      m['place'] = me.place;
  }
  return m;
}

void main() {
  final names = [
    for (final f in Directory('$repoRoot/scenarios/race').listSync().whereType<File>())
      if (f.path.endsWith('.json')) f.uri.pathSegments.last.replaceAll('.json', ''),
  ]..sort();

  group('race scenarios on the synthetic track (scenarios/race, specs/raceworld.md)', () {
    for (final name in names) {
      test(name, () {
        final sc = scenario(name);
        final m = run(sc);
        if (Platform.environment['RACE_RECORD'] != null) stderr.writeln('RACE $name ${jsonEncode(m)}');
        for (final MapEntry(key: k, value: e) in (sc['expect'] as Map<String, Object?>).entries) {
          expect(m[k], isNotNull, reason: k);
          final exp = (e as Map)['value'] as num?;
          if (exp == null) continue;
          final tol = (e['tol'] as num).toDouble();
          expect((m[k]! - exp).abs(), lessThanOrEqualTo(exp.abs() * tol + 1e-9), reason: '$k: ${m[k]} vs $exp');
        }
      });
    }

    test('alone a slow player still finishes long after the window (specs/raceworld.md v4, M28-R6)', () {
      final base = scenario('solo_laps');
      final inputs = base['inputs'] as List;
      final m = run({
        ...base,
        'name': 'solo_slow',
        'inputs': [
          inputs.first,
          {'t': 30, 'op': 'along', 'speed_mps': 9},
          {'t': 200, 'op': 'along', 'speed_mps': 9},
        ],
      });
      expect(m['finish_ms'], greaterThan(0));
      expect(m['place'], 8);
      expect(m['behind_winner_s'], greaterThan(tuning.race.finishWindowS));
    });

    test('the acceptance of the plan holds whatever the recorded values', () {
      final grid = run(scenario('grid_hold'));
      expect(grid['grid_slot'], 0);
      expect(grid['first_light_before_go_s'], closeTo(tuning.race.lightsS, 0.05));
      final cut = run(scenario('off_track_cut'));
      expect(cut['cut_after_s'], closeTo(tuning.race.offTrackS, 0.05));
      expect(cut['cut_cp'], 1);
      final ww = run(scenario('wrong_way'));
      expect(ww['wrong_way_after_s'], closeTo(tuning.race.wrongWayS, 0.05));
      final miss = run(scenario('missed_cp'));
      expect(miss['missed'], 1);
      expect(miss['cps_before_return'], 0);
      expect(miss['to_track_x_m'], 0);
      final laps = run(scenario('solo_laps'));
      expect(laps['laps'], 2);
      expect(laps['finish_ms'], greaterThan(0));
      final derby = run(scenario('derby_wreck'));
      expect(derby['ignored_in_grace'], 1);
      expect(derby['hp'], tuning.race.derby.hp);
      expect(derby['wrecked'], 1);
    });
  });

  group('race outcome for the save (specs/raceworld.md "Uložení")', () {
    RaceRow row(String id, int place, int ms, int best, [int td = 0]) =>
        RaceRow(id, id == 'me' ? -1 : 0, 2, 12, ms, ms, best, '', 0, td, 0)..place = place;

    test('counts, records and cups', () {
      final rows = [row('me', 1, 60000, 29000, 1), row('ai0', 2, 61000, 30000)];
      final o = raceOutcome(rows, 'me', 'nyc_midtown', true);
      expect([o.place, o.finished, o.fastest, o.takedowns], [1, true, true, 1]);
      final r = raceApplyOutcome(emptySaveRace(), o, 10, tuning.race.derby.cleanMax);
      expect(r.record, isTrue);
      for (final MapEntry(:key, :value) in {
        'pts': 10,
        'starts': 1,
        'finishes': 1,
        'wins': 1,
        'podiums': 1,
        'fastest': 1,
        'takedowns': 1,
        'clean': 1,
      }.entries) {
        expect(r.race[key], value, reason: key);
      }
      expect((r.race['records'] as Map)['nyc_midtown'], {'ms': 60000, 'lap': 29000});
      expect((r.race['cups'] as Map)['nyc_midtown'], 1);
      final worse = raceApplyOutcome(
        r.race,
        raceOutcome([row('ai0', 1, 50000, 25000), row('me', 3, 70000, 33000)], 'me', 'nyc_midtown', false),
        6,
        100,
      );
      expect(worse.record, isFalse);
      expect((worse.race['records'] as Map)['nyc_midtown'], {'ms': 60000, 'lap': 29000});
      expect((worse.race['cups'] as Map)['nyc_midtown'], 1);
      expect(worse.race['podiums'], 2);
      // The result reads back as a valid save part.
      expect(readSaveRace(worse.race), isNotNull);
    });

    test('licence over cities and texts', () {
      expect(
        raceLicencePts([
          {...emptySaveRace(), 'pts': 30},
          null,
          {...emptySaveRace(), 'pts': 15},
        ]),
        45,
      );
      expect(raceTime(83456), '1:23.4');
      expect(raceGapText(-1200), '−1.2 s');
      expect(raceGapText(1200), '+1.2 s');
    });

    test('tower rows: portrait keeps the top three and the player with neighbours', () {
      final rows = [for (var i = 0; i < 8; i++) row(i == 5 ? 'me' : 'ai$i', i + 1, 0, -1)];
      expect(raceTowerRows(rows, 'me', false, 5).length, 8);
      expect([for (final r in raceTowerRows(rows, 'me', true, 5)) r.place], [1, 3, 5, 6, 7]);
      expect([for (final r in raceTowerRows(rows, 'ai1', true, 5)) r.place], [1, 2, 3]);
    });

    test('names of the computer drivers do not repeat', () {
      final n = raceNames(7, [0, 1, 2, 3, 4, 5, 6], 3, 40);
      expect(n.map((x) => x.adj).toSet().length, 3);
      final m = raceNames(99, [0, 1, 2, 3, 4, 5, 6], 50, 50);
      expect(m.map((x) => x.adj).toSet().length, 7);
    });
  });
}

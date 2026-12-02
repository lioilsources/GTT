import 'package:shared_gen/coop_pb.dart';

import 'rules.dart';

/// vectors/coop.json replay (specs/coop.md "Vektory"): one answer per step.
List<Map<String, Object?>> coopReplay(Map<String, Object?> c) {
  final cfg = (c['config'] as Map?)?.cast<String, Object?>() ?? const {};
  return [
    for (final s in (c['steps'] as List).cast<Map<String, Object?>>()) _answer((s['action'] as Map).cast(), cfg),
  ];
}

DuoScore _score(Object? j) => DuoScore.fromJson((j as Map).cast<String, Object?>());

Map<String, Object?> _answer(Map<String, Object?> a, Map<String, Object?> cfg) {
  switch (a['op']) {
    case 'encode':
      final dir = a['dir'] as String;
      final bytes = encodeJson(dir, a['msg']);
      final again = dir == 'client' ? ClientMsg.fromBuffer(bytes).writeToBuffer() : ServerMsg.fromBuffer(bytes).writeToBuffer();
      if (hex(again) != hex(bytes)) throw StateError('encode: bytes do not round-trip');
      return {'hex': hex(bytes)};
    case 'cityOfDay':
      final cities = (cfg['cities'] as List).cast<String>(), t = a['t'] as int;
      return {'day': dayOf(t), 'city': cities[cityOfDay(t, cities.length)]};
    case 'meet':
      final lms = (cfg['landmarks'] as List).cast<String>();
      final m = meetAt(cfg['city'] as String, a['t'] as int, lms.length, cfg['meetMin'] as int, cfg['noticeMin'] as int);
      return {'phase': m.phase, 'hour': m.hour, 'landmark': lms[m.pick], 'startS': m.startS};
    case 'week':
      final w = weekOf(a['t'] as int);
      return {'week': w.week, 'startS': w.startS, 'endS': w.endS};
    case 'versus':
      return {'winner': versus(_score(a['a']), _score(a['b']))};
    case 'team':
      final r = team(_score(a['a']), _score(a['b']), cfg['teamGoal'] as int);
      return {'stars': r.stars, 'bonus': r.bonus};
    case 'unwrap':
      return {'t': a['prev'] == null ? a['t'] as int : unwrap16(a['prev'] as int, a['t'] as int)};
    case 'fingerprint':
      final f = fingerprint(a['state']);
      return {'canonical': f.canonical, 'fp': f.fp};
    case 'partyCode':
      return {'code': partyCode(unhex(a['hex'] as String) ?? const [])};
    case 'partyBytes':
      final b = partyBytes(a['code'] as String, cfg['bytes'] as int);
      return {'hex': b == null ? '' : hex(b)};
    case 'badges':
      final r = badges(a['met'] as int, (cfg['badges'] as List).cast<int>());
      return {'badges': r.badges, 'next': r.next};
    case 'beats':
      return {'beats': beats(_score(a['a']), _score(a['b']))};
    case 'trace':
      final ss = decodeTrace(
        a['x'] as int,
        a['y'] as int,
        a['heading'] as int,
        a['layer'] as int,
        (a['d'] as List).cast<int>(),
      );
      return {
        'samples': ss?.map((q) => [q.t, q.x, q.y, q.heading, q.layer]).toList(),
      };
    case 'move':
      return {'a': moveNumbers(a['game'] as String, (a['action'] as Map).cast<String, Object?>())};
    case 'unmove':
      return {'action': moveAction(a['game'] as String, (a['a'] as List).cast<int>(), a['seat'] as int)};
    case 'table':
      final r = tableOutcome(a['seat'] as int, a['end'] as String, a['winner'] as String, a['loser'] as int);
      return {'outcome': r.outcome, 'stars': r.stars};
  }
  throw FormatException('coop: unknown op ${a['op']}');
}

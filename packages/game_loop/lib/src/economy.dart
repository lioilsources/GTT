import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/economy.md, version 5: loop reward, tow fee, police fine and Spolu rewards with daily caps
/// (v2), thanks for a sign (v3), games together (v4), group photo at the meetup (v5). P0, integers only.
/// Port of web/src/loop/economy.ts.
class EconomyConfig {
  const EconomyConfig({
    required this.cash,
    required this.base,
    required this.enginePct,
    required this.starPct,
    required this.scoreBands,
    required this.bandBonus,
    required this.firstBonus,
    required this.firstMinStars,
    required this.rewardBase,
    required this.rewardPerMin,
    required this.driveDmPerS,
    required this.towFee,
    required this.coopHighFive,
    required this.coopConvoy,
    required this.coopDuo,
    required this.coopPairCap,
    required this.coopDayCap,
    this.coopThanks = 0,
    this.coopWin = 0,
    this.coopTeam = 0,
    this.coopArrive = 0,
    this.coopMeetPerCar = 0,
    this.coopMeetCap = 0,
    this.coop,
  });

  /// Config from tuning (economy.* and the feed's trip money) with the current cash.
  /// [coop] is the saved Spolu caps state (missing = empty).
  factory EconomyConfig.fromTuning(Tuning t, int cash, {EconomyCoop? coop}) {
    final e = t.economy, f = t.feed;
    return EconomyConfig(
      cash: cash,
      base: e.base,
      enginePct: e.enginePct.toJson().cast<String, int>(),
      starPct: List.unmodifiable(e.starPct),
      scoreBands: List.unmodifiable(e.scoreBands),
      bandBonus: List.unmodifiable(e.bandBonus),
      firstBonus: e.firstBonus,
      firstMinStars: e.firstMinStars,
      rewardBase: f.rewardBase,
      rewardPerMin: f.rewardPerMin,
      driveDmPerS: f.driveDmPerS,
      towFee: e.towFee,
      coopHighFive: e.coopHighfive,
      coopConvoy: e.coopConvoy,
      coopDuo: e.coopDuo,
      coopPairCap: e.coopPairCap,
      coopDayCap: e.coopDayCap,
      coopThanks: e.coopThanks,
      coopWin: e.coopWin,
      coopTeam: e.coopTeam,
      coopArrive: e.coopArrive,
      coopMeetPerCar: e.coopMeetPerCar,
      coopMeetCap: e.coopMeetCap,
      coop: coop,
    );
  }

  factory EconomyConfig.fromJson(Map<String, Object?> j) => EconomyConfig(
    cash: j['cash'] as int,
    base: j['base'] as int,
    enginePct: (j['enginePct'] as Map).cast<String, int>(),
    starPct: (j['starPct'] as List).cast<int>(),
    scoreBands: (j['scoreBands'] as List).cast<int>(),
    bandBonus: (j['bandBonus'] as List).cast<int>(),
    firstBonus: j['firstBonus'] as int,
    firstMinStars: j['firstMinStars'] as int,
    rewardBase: j['rewardBase'] as int,
    rewardPerMin: j['rewardPerMin'] as int,
    driveDmPerS: j['driveDmPerS'] as int,
    towFee: j['towFee'] as int,
    coopHighFive: j['coopHighFive'] as int? ?? 0,
    coopConvoy: j['coopConvoy'] as int? ?? 0,
    coopDuo: j['coopDuo'] as int? ?? 0,
    coopPairCap: j['coopPairCap'] as int? ?? 0,
    coopDayCap: j['coopDayCap'] as int? ?? 0,
    coopThanks: j['coopThanks'] as int? ?? 0,
    coopWin: j['coopWin'] as int? ?? 0,
    coopTeam: j['coopTeam'] as int? ?? 0,
    coopArrive: j['coopArrive'] as int? ?? 0,
    coopMeetPerCar: j['coopMeetPerCar'] as int? ?? 0,
    coopMeetCap: j['coopMeetCap'] as int? ?? 0,
    coop: EconomyCoop.read(j['coop']),
  );

  final int cash, base, firstBonus, firstMinStars, rewardBase, rewardPerMin, driveDmPerS, towFee;

  /// v2–v5: Spolu rewards (economy.coop_*); v3–v5 values missing from a config are 0.
  final int coopHighFive, coopConvoy, coopDuo, coopPairCap, coopDayCap;
  final int coopThanks, coopWin, coopTeam, coopArrive, coopMeetPerCar, coopMeetCap;

  /// The saved Spolu caps state; null = empty.
  final EconomyCoop? coop;
  final Map<String, int> enginePct;
  final List<int> starPct, scoreBands, bandBonus;
}

/// Spolu money of one UTC day (specs/economy.md v2), kept outside the city save.
class EconomyCoop {
  EconomyCoop({this.day = -1, this.total = 0, Map<String, int>? pairs, this.duo = false}) : pairs = pairs ?? {};

  /// A saved caps state read back: anything malformed is an empty one.
  factory EconomyCoop.read(Object? v) {
    if (v is! Map) return EconomyCoop();
    final day = v['day'], total = v['total'], duo = v['duo'], pairs = v['pairs'];
    if (day is! int || total is! int || duo is! bool || pairs is! Map) return EconomyCoop();
    return EconomyCoop(
      day: day,
      total: total < 0 ? 0 : total,
      pairs: {
        for (final e in pairs.entries)
          if (e.key is String && e.value is int && (e.value as int) > 0) e.key as String: e.value as int,
      },
      duo: duo,
    );
  }

  final int day;
  int total;
  final Map<String, int> pairs;
  bool duo;

  EconomyCoop copy() => EconomyCoop(day: day, total: total, pairs: {...pairs}, duo: duo);

  Map<String, Object?> toJson() => {
    'day': day,
    'total': total,
    'pairs': {...pairs},
    'duo': duo,
  };
}

/// The parts of the last economy action (for the result screen).
class EconomyLast {
  const EconomyLast(this.op, {this.amount = 0, this.base = 0, this.trip = 0, this.band = 0, this.first = 0});
  final String op;
  final int amount, base, trip, band, first;

  Map<String, Object?> toJson() => {
    'op': op,
    'amount': amount,
    'base': base,
    'trip': trip,
    'band': band,
    'first': first,
  };
}

class EconomyState {
  const EconomyState({
    required this.cash,
    required this.earned,
    required this.paid,
    required this.last,
    required this.coop,
  });
  final int cash, earned, paid;
  final EconomyLast last;

  /// v2: Spolu money of the day `coop.day` (treat as read-only; apply copies it).
  final EconomyCoop coop;

  EconomyState withCash(int c) => EconomyState(cash: c, earned: earned, paid: paid, last: last, coop: coop);

  Map<String, Object?> toJson() => {
    'cash': cash,
    'earned': earned,
    'paid': paid,
    'last': last.toJson(),
    'coop': coop.toJson(),
  };
}

/// `op` is reward, tow, fine or coop (v2).
class EconomyAction {
  const EconomyAction.reward({
    required String this.engine,
    required int this.stars,
    required int this.score,
    required bool this.first,
    required int this.driveDm,
    required bool this.aborted,
  }) : op = 'reward',
       amount = null,
       kind = null,
       peer = null,
       day = null,
       cars = null;
  const EconomyAction.tow()
    : op = 'tow',
      engine = null,
      stars = null,
      score = null,
      first = null,
      driveDm = null,
      aborted = null,
      amount = null,
      kind = null,
      peer = null,
      day = null,
      cars = null;
  const EconomyAction.fine(int this.amount)
    : op = 'fine',
      engine = null,
      stars = null,
      score = null,
      first = null,
      driveDm = null,
      aborted = null,
      kind = null,
      peer = null,
      day = null,
      cars = null;

  /// v2: a Spolu reward. [kind] is highfive, convoy, duo, thanks (v3), win, team, arrive (v4) or meet
  /// (v5, with [cars] ≥ 1 and [peer] `meet:<hour>`); [day] is the UTC day of the server time.
  const EconomyAction.coop({required String this.kind, required String this.peer, required int this.day, this.cars})
    : op = 'coop',
      engine = null,
      stars = null,
      score = null,
      first = null,
      driveDm = null,
      aborted = null,
      amount = null;

  final String op;
  final String? kind, peer;
  final int? day, cars;
  final String? engine;
  final int? stars, score, driveDm, amount;
  final bool? first, aborted;

  @override
  String toString() => 'economy $op';
}

class EconomyRules extends MgRules<EconomyState, EconomyAction, Map<String, Object?>> {
  @override
  String get id => 'economy';
  @override
  int get specVersion => 5;

  EconomyConfig? _cfg;
  EconomyConfig get _c => _cfg ?? (throw StateError('economy: init first'));

  EconomyState start(EconomyConfig c) {
    _cfg = c;
    return EconomyState(
      cash: c.cash,
      earned: 0,
      paid: 0,
      last: const EconomyLast(''),
      coop: c.coop?.copy() ?? EconomyCoop(),
    );
  }

  @override
  EconomyState init(Map<String, Object?> config, int seed) => start(EconomyConfig.fromJson(config));

  /// The reward parts for a loop result (specs/economy.md "apply – reward").
  EconomyLast reward({
    required String engine,
    required int stars,
    required int score,
    required bool first,
    required int driveDm,
    required bool aborted,
  }) {
    final c = _c;
    if (aborted || stars == 0) return const EconomyLast('reward');
    final sp = stars < c.starPct.length ? c.starPct[stars] : 0;
    final pct = c.enginePct[engine] ?? 100;
    final base = (c.base * pct ~/ 100) * sp ~/ 100;
    final trip = driveDm > 0 ? (c.rewardBase + (driveDm ~/ c.driveDmPerS) * c.rewardPerMin ~/ 60) * sp ~/ 100 : 0;
    final k = c.scoreBands.where((b) => b <= score).length;
    final band = k < c.bandBonus.length ? c.bandBonus[k] : 0;
    final f = first && stars >= c.firstMinStars ? c.firstBonus : 0;
    return EconomyLast('reward', amount: base + trip + band + f, base: base, trip: trip, band: band, first: f);
  }

  @override
  List<EconomyAction> legalActions(EconomyState state) => [const EconomyAction.tow()];

  @override
  EconomyState apply(EconomyState s, EconomyAction a) {
    switch (a.op) {
      case 'reward':
        final stars = a.stars!;
        if (stars < 0 || stars > 3 || a.driveDm! < 0) throw IllegalAction(id, a);
        final last = reward(
          engine: a.engine!,
          stars: stars,
          score: a.score!,
          first: a.first!,
          driveDm: a.driveDm!,
          aborted: a.aborted!,
        );
        return EconomyState(
          cash: s.cash + last.amount,
          earned: s.earned + last.amount,
          paid: s.paid,
          last: last,
          coop: s.coop.copy(),
        );
      case 'coop':
        return _coop(s, a);
      case 'tow':
        return _pay(s, 'tow', _c.towFee);
      case 'fine':
        if (a.amount! < 0) throw IllegalAction(id, a);
        return _pay(s, 'fine', a.amount!);
    }
    throw IllegalAction(id, a);
  }

  EconomyState _pay(EconomyState s, String op, int amount) {
    final fee = amount < s.cash ? amount : s.cash;
    return EconomyState(
      cash: s.cash - fee,
      earned: s.earned,
      paid: s.paid + fee,
      last: EconomyLast(op, amount: fee),
      coop: s.coop.copy(),
    );
  }

  /// specs/economy.md v5 "apply – coop": capped per person and per UTC day.
  EconomyState _coop(EconomyState s, EconomyAction a) {
    final c = _c;
    final peer = a.peer, day = a.day;
    if (peer == null || peer.isEmpty || day == null || day < 0) throw IllegalAction(id, a);
    var base = switch (a.kind) {
      'highfive' => c.coopHighFive,
      'convoy' => c.coopConvoy,
      'duo' => c.coopDuo,
      'thanks' => c.coopThanks,
      'win' => c.coopWin,
      'team' => c.coopTeam,
      'arrive' => c.coopArrive,
      'meet' => switch (a.cars) {
        final int cars when cars >= 1 => math.min(c.coopMeetCap, c.coopMeetPerCar * (cars - 1)),
        _ => throw IllegalAction(id, a),
      },
      _ => throw IllegalAction(id, a),
    };
    final coop = day == s.coop.day ? s.coop.copy() : EconomyCoop(day: day);
    if (a.kind == 'duo') {
      if (coop.duo) {
        base = 0;
      } else {
        coop.duo = true;
      }
    }
    final had = coop.pairs[peer] ?? 0;
    final amount = math.max(0, math.min(base, math.min(c.coopPairCap - had, c.coopDayCap - coop.total)));
    if (amount > 0) {
      coop.pairs[peer] = had + amount;
      coop.total += amount;
    }
    return EconomyState(
      cash: s.cash + amount,
      earned: s.earned + amount,
      paid: s.paid,
      last: EconomyLast('coop', amount: amount, base: base),
      coop: coop,
    );
  }

  @override
  EconomyAction aiAction(EconomyState state, int level, Prng ai) => throw UnsupportedError('economy: no opponent');

  @override
  Map<String, Object?>? result(EconomyState state) => null;

  /// Strict JSON reading: wrong types are illegal actions (the web side checks the same).
  @override
  EconomyAction actionFromJson(Map<String, Object?> j) {
    if (j['by'] != 'player') throw IllegalAction(id, j);
    switch (j['op']) {
      case 'reward':
        final engine = j['engine'], stars = j['stars'], score = j['score'];
        final first = j['first'], driveDm = j['driveDm'], aborted = j['aborted'];
        if (engine is! String ||
            stars is! int ||
            score is! int ||
            first is! bool ||
            driveDm is! int ||
            aborted is! bool) {
          throw IllegalAction(id, j);
        }
        return EconomyAction.reward(
          engine: engine,
          stars: stars,
          score: score,
          first: first,
          driveDm: driveDm,
          aborted: aborted,
        );
      case 'tow':
        return const EconomyAction.tow();
      case 'fine':
        final amount = j['amount'];
        if (amount is! int) throw IllegalAction(id, j);
        return EconomyAction.fine(amount);
      case 'coop':
        final kind = j['kind'], peer = j['peer'], day = j['day'], cars = j['cars'];
        if (kind is! String || peer is! String || day is! int) throw IllegalAction(id, j);
        // cars is read only for meet (spec: other kinds ignore it).
        if (kind == 'meet' && cars is! int) throw IllegalAction(id, j);
        return EconomyAction.coop(kind: kind, peer: peer, day: day, cars: kind == 'meet' ? cars as int : null);
    }
    throw IllegalAction(id, j);
  }

  @override
  Map<String, Object?> stateToJson(EconomyState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(Map<String, Object?> r) => r;
}

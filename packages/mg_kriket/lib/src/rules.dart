import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/kriket.md, version 1. Pure Dart: no Flutter imports here.
class KriketConfig {
  const KriketConfig({
    required this.level,
    required this.maxBalls,
    required this.maxWickets,
    required this.binPct,
    required this.flightMin,
    required this.flightVar,
    required this.perfectMs,
    required this.goodMs,
    required this.okMs,
    required this.edgeMs,
    required this.catchPct,
    required this.tipRun,
    required this.runoutPct,
    required this.firstBallSafe,
    required this.starRuns,
  });

  factory KriketConfig.fromTuning(TuningMinigamesKriket t, int level) => KriketConfig(
    level: level,
    maxBalls: t.maxBalls,
    maxWickets: t.maxWickets,
    binPct: List.unmodifiable(t.binPct),
    flightMin: List.unmodifiable(t.flightMin),
    flightVar: List.unmodifiable(t.flightVar),
    perfectMs: t.perfectMs,
    goodMs: t.goodMs,
    okMs: t.okMs,
    edgeMs: t.edgeMs,
    catchPct: List.unmodifiable(t.catchPct),
    tipRun: t.tipRun,
    runoutPct: List.unmodifiable(t.runoutPct),
    firstBallSafe: t.firstBallSafe,
    starRuns: List.unmodifiable(t.starRuns),
  );

  factory KriketConfig.fromJson(Map<String, Object?> j) {
    List<int> ints(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return KriketConfig(
      level: j['level'] as int,
      maxBalls: j['maxBalls'] as int,
      maxWickets: j['maxWickets'] as int,
      binPct: ints('binPct'),
      flightMin: ints('flightMin'),
      flightVar: ints('flightVar'),
      perfectMs: j['perfectMs'] as int,
      goodMs: j['goodMs'] as int,
      okMs: j['okMs'] as int,
      edgeMs: j['edgeMs'] as int,
      catchPct: ints('catchPct'),
      tipRun: j['tipRun'] as bool,
      runoutPct: ints('runoutPct'),
      firstBallSafe: j['firstBallSafe'] as bool,
      starRuns: ints('starRuns'),
    );
  }

  final int level, maxBalls, maxWickets, perfectMs, goodMs, okMs, edgeMs;
  final List<int> binPct, flightMin, flightVar, catchPct, runoutPct, starRuns;
  final bool tipRun, firstBallSafe;

  /// Timing grade of a shot before the direction: 3 perfect … 0 edge, −1 miss.
  int grade(int errMs) {
    final e = errMs.abs();
    return e <= perfectMs
        ? 3
        : e <= goodMs
        ? 2
        : e <= okMs
        ? 1
        : e <= edgeMs
        ? 0
        : -1;
  }
}

class KriketBall {
  const KriketBall(this.line, this.flightMs);

  static const none = KriketBall(0, 0);

  /// 0 left, 1 at the bin, 2 right (as the batter sees it).
  final int line;
  final int flightMs;

  Map<String, Object?> toJson() => {'line': line, 'flightMs': flightMs};
}

class KriketState {
  const KriketState({
    required this.phase,
    required this.balls,
    required this.wickets,
    required this.runs,
    required this.fours,
    required this.fresh,
    required this.ball,
    required this.last,
    required this.rng,
  });

  /// 'bowl', 'bat' or 'over'.
  final String phase;
  final int balls, wickets, runs, fours;

  /// A new batter who has not faced a ball yet.
  final bool fresh;
  final KriketBall ball;

  /// '', four, two, one, tip, edge, miss, leave, caught, runout, bowled, reprieve.
  final String last;
  final int rng;

  bool get over => phase == 'over';

  KriketState copyWith({
    String? phase,
    int? balls,
    int? wickets,
    int? runs,
    int? fours,
    bool? fresh,
    KriketBall? ball,
    String? last,
    int? rng,
  }) => KriketState(
    phase: phase ?? this.phase,
    balls: balls ?? this.balls,
    wickets: wickets ?? this.wickets,
    runs: runs ?? this.runs,
    fours: fours ?? this.fours,
    fresh: fresh ?? this.fresh,
    ball: ball ?? this.ball,
    last: last ?? this.last,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'phase': phase,
    'balls': balls,
    'wickets': wickets,
    'runs': runs,
    'fours': fours,
    'fresh': fresh,
    'ball': ball.toJson(),
    'last': last,
    'rng': rng,
  };
}

/// {by: ai, op: bowl, line, flightMs}, {by: player, op: shot, dir, errMs},
/// {by: player, op: leave} or {by: timeout}.
class KriketAction {
  const KriketAction.bowl(this.line, this.flightMs) : by = 'ai', op = 'bowl', dir = 0, errMs = 0;
  const KriketAction.shot(this.dir, this.errMs) : by = 'player', op = 'shot', line = 0, flightMs = 0;
  const KriketAction.leave() : by = 'player', op = 'leave', line = 0, flightMs = 0, dir = 0, errMs = 0;
  const KriketAction.timeout() : by = 'timeout', op = '', line = 0, flightMs = 0, dir = 0, errMs = 0;
  const KriketAction.raw(this.by, this.op, {this.line, this.flightMs, this.dir, this.errMs});

  final String by, op;

  /// Null in a malformed action (missing or wrong type): illegal.
  final int? line, flightMs, dir, errMs;

  Map<String, Object?> toJson() => switch (op) {
    _ when by == 'timeout' => {'by': by},
    'bowl' => {'by': by, 'op': op, 'line': line, 'flightMs': flightMs},
    'shot' => {'by': by, 'op': op, 'dir': dir, 'errMs': errMs},
    _ => {'by': by, 'op': op},
  };

  @override
  String toString() => toJson().toString();
}

class KriketResult {
  const KriketResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.fours,
    required this.wickets,
  });

  final String winner;
  final int stars, score, fours, wickets;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'fours': fours,
    'wickets': wickets,
  };
}

bool _isThird(int? v) => v != null && v >= 0 && v <= 2;

class KriketRules extends MgRules<KriketState, KriketAction, KriketResult> {
  KriketConfig? _cfg;

  KriketConfig get config => _cfg ?? (throw StateError('kriket: init first'));

  @override
  String get id => 'kriket';

  @override
  int get specVersion => 1;

  @override
  KriketState init(Map<String, Object?> config, int seed) => start(KriketConfig.fromJson(config), seed);

  KriketState start(KriketConfig config, int seed) {
    _cfg = config;
    return KriketState(
      phase: 'bowl',
      balls: 0,
      wickets: 0,
      runs: 0,
      fours: 0,
      fresh: true,
      ball: KriketBall.none,
      last: '',
      rng: Prng(seed).state,
    );
  }

  @override
  List<KriketAction> legalActions(KriketState s) => s.phase != 'bat'
      ? const []
      : const [KriketAction.leave(), KriketAction.shot(0, 0), KriketAction.shot(1, 0), KriketAction.shot(2, 0)];

  @override
  KriketState apply(KriketState s, KriketAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(phase: 'over');
    final c = config;
    if (a.by == 'ai') {
      final fl = a.flightMs;
      if (s.phase != 'bowl' || a.op != 'bowl' || !_isThird(a.line) || fl == null || fl < 1) {
        throw IllegalAction(id, a);
      }
      return s.copyWith(ball: KriketBall(a.line!, fl), phase: 'bat', last: '');
    }
    if (a.by != 'player' || s.phase != 'bat') throw IllegalAction(id, a);
    if (a.op == 'leave') return s.ball.line == 1 ? _out(s, 'bowled') : _done(s, 'leave', 0, false);
    if (a.op != 'shot' || !_isThird(a.dir) || a.errMs == null) throw IllegalAction(id, a);
    var g = c.grade(a.errMs!);
    if (g >= 0) g -= (a.dir! - s.ball.line).abs();
    if (g == 3) return _done(s.copyWith(fours: s.fours + 1), 'four', 4, false);
    if (g == 2) return _done(s, 'two', 2, false);
    if (g == 1) {
      final r = withRng(s.rng, (p) => p.nextInt(100));
      final s1 = s.copyWith(rng: r.rng);
      return r.value < c.catchPct[c.level - 1] ? _out(s1, 'caught') : _done(s1, 'one', 1, false);
    }
    if (g == 0) {
      if (!c.tipRun) return _done(s, 'edge', 0, false);
      final r = withRng(s.rng, (p) => p.nextInt(100));
      final s1 = s.copyWith(rng: r.rng);
      return r.value < c.runoutPct[c.level - 1] ? _out(s1, 'runout') : _done(s1, 'tip', 1, false);
    }
    return s.ball.line == 1 ? _out(s, 'bowled') : _done(s, 'miss', 0, false);
  }

  /// An out, unless it is a new batter's first ball and that is safe.
  KriketState _out(KriketState s, String last) =>
      config.firstBallSafe && s.fresh ? _done(s, 'reprieve', 0, false) : _done(s, last, 0, true);

  KriketState _done(KriketState s, String last, int runs, bool wicket) {
    final c = config;
    final balls = s.balls + 1, wickets = s.wickets + (wicket ? 1 : 0);
    return s.copyWith(
      runs: s.runs + runs,
      wickets: wickets,
      balls: balls,
      fresh: wicket,
      last: last,
      phase: balls == c.maxBalls || wickets == c.maxWickets ? 'over' : 'bowl',
    );
  }

  @override
  KriketAction aiAction(KriketState s, int level, Prng ai) {
    if (s.phase != 'bowl') throw StateError('kriket: not bowling');
    final c = config;
    final onBin = ai.nextInt(100) < c.binPct[level - 1];
    final side = ai.nextInt(2);
    final flightMs = c.flightMin[level - 1] + ai.nextInt(c.flightVar[level - 1] + 1);
    return KriketAction.bowl(onBin ? 1 : 2 * side, flightMs);
  }

  @override
  KriketResult? result(KriketState s) {
    if (!s.over) return null;
    final r = config.starRuns;
    final stars = s.runs >= r[0]
        ? 3
        : s.runs >= r[1]
        ? 2
        : s.runs >= r[2]
        ? 1
        : 0;
    return KriketResult(
      winner: stars >= 1 ? 'player' : 'ai',
      stars: stars,
      score: s.runs,
      fours: s.fours,
      wickets: s.wickets,
    );
  }

  @override
  KriketAction actionFromJson(Map<String, Object?> j) {
    if (j['by'] == 'timeout') return const KriketAction.timeout();
    final l = j['line'], f = j['flightMs'], d = j['dir'], e = j['errMs'];
    return KriketAction.raw(
      j['by'] as String? ?? '',
      j['op'] as String? ?? '',
      line: l is int ? l : null,
      flightMs: f is int ? f : null,
      dir: d is int ? d : null,
      errMs: e is int ? e : null,
    );
  }

  @override
  Map<String, Object?> stateToJson(KriketState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(KriketResult r) => r.toJson();
}

import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/domino.md, version 1. Pure Dart: no Flutter imports here.
class DominoConfig {
  const DominoConfig({
    required this.hand,
    required this.target,
    required this.maxDeals,
    required this.aiErrorPct,
    required this.partnerErrorPct,
    required this.starMargins,
  });

  factory DominoConfig.fromTuning(TuningMinigamesDomino t) => DominoConfig(
    hand: t.hand,
    target: t.target,
    maxDeals: t.maxDeals,
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    partnerErrorPct: t.partnerErrorPct,
    starMargins: List.unmodifiable(t.starMargins),
  );

  factory DominoConfig.fromJson(Map<String, Object?> j) => DominoConfig(
    hand: j['hand'] as int,
    target: j['target'] as int,
    maxDeals: j['maxDeals'] as int,
    aiErrorPct: List.unmodifiable((j['aiErrorPct'] as List).cast<int>()),
    partnerErrorPct: j['partnerErrorPct'] as int,
    starMargins: List.unmodifiable((j['starMargins'] as List).cast<int>()),
  );

  final int hand, target, maxDeals, partnerErrorPct;
  final List<int> aiErrorPct, starMargins;
}

/// The double-nine set: tile id → [low, high], ordered 0-0, 0-1 … 0-9, 1-1 … 9-9.
final List<List<int>> dominoTiles = List.unmodifiable([
  for (var a = 0; a < 10; a++)
    for (var b = a; b < 10; b++) List<int>.unmodifiable([a, b]),
]);

int pipsOf(int t) => dominoTiles[t][0] + dominoTiles[t][1];
bool isDouble(int t) => dominoTiles[t][0] == dominoTiles[t][1];
bool hasNumber(int t, int n) => dominoTiles[t][0] == n || dominoTiles[t][1] == n;

/// The other half of a tile that holds [n].
int _other(int t, int n) => dominoTiles[t][0] == n ? dominoTiles[t][1] : dominoTiles[t][0];
int handPips(List<int> h) => h.fold(0, (a, t) => a + pipsOf(t));

/// How the last deal ended; [pips] = what each seat still held, [team] −1 = nobody scored.
class DominoLast {
  const DominoLast({
    required this.how,
    required this.seat,
    required this.team,
    required this.points,
    required this.pips,
  });

  final String how;
  final int seat, team, points;
  final List<int> pips;

  Map<String, Object?> toJson() => {
    'how': how,
    'seat': seat,
    'team': team,
    'points': points,
    'pips': [...pips],
  };
}

class DominoState {
  const DominoState({
    required this.hands,
    required this.line,
    required this.first,
    required this.turn,
    required this.starter,
    required this.deal,
    required this.passed,
    required this.voids,
    required this.scores,
    required this.phase,
    required this.last,
    required this.over,
    required this.rng,
  });

  /// Seats 0 you, 1 left, 2 partner, 3 right; ascending tile ids.
  final List<List<int>> hands;

  /// The played tiles from left to right, each turned as it lies: [left half, right half].
  final List<List<int>> line;

  /// Index in [line] of the first tile of the deal.
  final int first;
  final int turn, starter, deal;

  /// Seats whose last turn was a pass.
  final List<bool> passed;

  /// Numbers a seat is known not to hold (it passed on them), ascending.
  final List<List<int>> voids;
  final List<int> scores;
  final String phase;
  final DominoLast last;
  final bool over;
  final int rng;

  DominoState copyWith({
    List<List<int>>? hands,
    List<List<int>>? line,
    int? first,
    int? turn,
    int? starter,
    int? deal,
    List<bool>? passed,
    List<List<int>>? voids,
    List<int>? scores,
    String? phase,
    DominoLast? last,
    bool? over,
    int? rng,
  }) => DominoState(
    hands: hands ?? this.hands,
    line: line ?? this.line,
    first: first ?? this.first,
    turn: turn ?? this.turn,
    starter: starter ?? this.starter,
    deal: deal ?? this.deal,
    passed: passed ?? this.passed,
    voids: voids ?? this.voids,
    scores: scores ?? this.scores,
    phase: phase ?? this.phase,
    last: last ?? this.last,
    over: over ?? this.over,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'hands': [
      for (final h in hands) [...h],
    ],
    'line': [
      for (final t in line) [...t],
    ],
    'first': first,
    'turn': turn,
    'starter': starter,
    'deal': deal,
    'passed': [...passed],
    'voids': [
      for (final v in voids) [...v],
    ],
    'scores': [...scores],
    'phase': phase,
    'last': last.toJson(),
    'over': over,
    'rng': rng,
  };
}

/// {by, op: play, tile, side}, {by, op: pass}, {by: player, op: next} or {by: timeout}.
class DominoAction {
  const DominoAction.play(this.by, this.tile, this.side) : op = 'play';
  const DominoAction.pass(this.by) : op = 'pass', tile = -1, side = '';
  const DominoAction.next() : by = 'player', op = 'next', tile = -1, side = '';
  const DominoAction.timeout() : by = 'timeout', op = '', tile = -1, side = '';

  factory DominoAction.fromJson(Map<String, Object?> j) => j['by'] == 'timeout'
      ? const DominoAction.timeout()
      : switch (j['op']) {
          'play' => DominoAction.play(j['by'] as String, j['tile'] as int, j['side'] as String),
          'pass' => DominoAction.pass(j['by'] as String),
          'next' => const DominoAction.next(),
          _ => throw IllegalAction('domino', j),
        };

  final String by, op, side;
  final int tile;

  Map<String, Object?> toJson() => {
    'by': by,
    if (op != '') 'op': op,
    if (op == 'play') 'tile': tile,
    if (op == 'play') 'side': side,
  };

  @override
  bool operator ==(Object other) =>
      other is DominoAction && other.by == by && other.op == op && other.tile == tile && other.side == side;

  @override
  int get hashCode => Object.hash(by, op, tile, side);

  @override
  String toString() => toJson().toString();
}

class DominoResult {
  const DominoResult({required this.winner, required this.stars, required this.score, required this.scores});

  final String winner;
  final int stars, score;
  final List<int> scores;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'scores': [...scores],
  };
}

String _byOf(int seat) => seat == 0 ? 'player' : 'ai';

class DominoRules extends MgRules<DominoState, DominoAction, DominoResult> {
  DominoConfig? _cfg;

  DominoConfig get _c => _cfg ?? (throw StateError('domino: init first'));

  @override
  String get id => 'domino';

  @override
  int get specVersion => 1;

  @override
  DominoState init(Map<String, Object?> config, int seed) => start(DominoConfig.fromJson(config), seed);

  DominoState start(DominoConfig config, int seed) {
    _cfg = config;
    final r = Prng(seed);
    final starter = r.nextInt(4);
    return _newDeal(
      DominoState(
        hands: const [],
        line: const [],
        first: 0,
        turn: 0,
        starter: starter,
        deal: 1,
        passed: const [],
        voids: const [],
        scores: const [0, 0],
        phase: 'play',
        last: const DominoLast(how: '', seat: -1, team: -1, points: 0, pips: [0, 0, 0, 0]),
        over: false,
        rng: r.state,
      ),
    );
  }

  DominoState _newDeal(DominoState s) {
    final r = withRng(s.rng, (p) => p.shuffle([for (var i = 0; i < dominoTiles.length; i++) i]));
    final n = _c.hand;
    return s.copyWith(
      hands: [for (var i = 0; i < 4; i++) r.value.sublist(i * n, (i + 1) * n)..sort()],
      line: const [],
      first: 0,
      turn: s.starter,
      passed: const [false, false, false, false],
      voids: const [[], [], [], []],
      phase: 'play',
      rng: r.rng,
    );
  }

  /// The two open numbers [left, right], or [] on an empty table.
  List<int> ends(DominoState s) => s.line.isEmpty ? const [] : [s.line.first[0], s.line.last[1]];

  /// Who decides now: the seat on turn; the score sheet waits for the player.
  int actor(DominoState s) => s.phase == 'score' ? 0 : s.turn;

  @override
  List<DominoAction> legalActions(DominoState s) {
    if (s.over) return const [];
    if (s.phase == 'score') return const [DominoAction.next()];
    final by = _byOf(s.turn);
    final e = ends(s);
    final out = <DominoAction>[];
    for (final tile in s.hands[s.turn]) {
      if (e.isEmpty) {
        out.add(DominoAction.play(by, tile, 'r'));
      } else {
        if (hasNumber(tile, e[0])) out.add(DominoAction.play(by, tile, 'l'));
        if (e[1] != e[0] && hasNumber(tile, e[1])) out.add(DominoAction.play(by, tile, 'r'));
      }
    }
    return out.isEmpty ? [DominoAction.pass(by)] : out;
  }

  @override
  DominoState apply(DominoState s, DominoAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    if (!legalActions(s).contains(a)) throw IllegalAction(id, a);
    if (a.op == 'next') {
      if (s.scores.reduce(math.max) >= _c.target || s.deal >= _c.maxDeals) return s.copyWith(over: true);
      return _newDeal(s.copyWith(deal: s.deal + 1));
    }
    final seat = s.turn;
    final e = ends(s);
    if (a.op == 'pass') {
      return s.copyWith(
        turn: (seat + 1) % 4,
        passed: [for (var i = 0; i < 4; i++) i == seat || s.passed[i]],
        voids: [
          for (var i = 0; i < 4; i++) i == seat ? ({...s.voids[i], ...e}.toList()..sort()) : s.voids[i],
        ],
      );
    }
    final line = e.isEmpty
        ? [dominoTiles[a.tile]]
        : a.side == 'l'
        ? [
            [_other(a.tile, e[0]), e[0]],
            ...s.line,
          ]
        : [
            ...s.line,
            [e[1], _other(a.tile, e[1])],
          ];
    final n = s.copyWith(
      line: line,
      first: s.first + (a.side == 'l' ? 1 : 0),
      hands: [
        for (var i = 0; i < 4; i++)
          i == seat
              ? [
                  for (final t in s.hands[i])
                    if (t != a.tile) t,
                ]
              : s.hands[i],
      ],
      passed: [for (var i = 0; i < 4; i++) i != seat && s.passed[i]],
    );
    if (n.hands[seat].isEmpty) return _endDeal(n, 'out', seat);
    final o = ends(n);
    if (!n.hands.any((h) => h.any((t) => hasNumber(t, o[0]) || hasNumber(t, o[1])))) return _endDeal(n, 'block', -1);
    return n.copyWith(turn: (seat + 1) % 4);
  }

  /// Going out wins; a blocked game goes to the pair of the lightest single hand.
  DominoState _endDeal(DominoState s, String how, int out) {
    final pips = [for (final h in s.hands) handPips(h)];
    var seat = out;
    if (how == 'block') {
      final low = pips.reduce(math.min);
      final seats = [
        for (var i = 0; i < 4; i++)
          if (pips[i] == low) i,
      ];
      seat = seats.every((i) => i % 2 == seats[0] % 2) ? seats[0] : -1;
    }
    final team = seat < 0 ? -1 : seat % 2;
    final points = team < 0 ? 0 : pips[1 - team] + pips[3 - team];
    return s.copyWith(
      scores: [for (var i = 0; i < 2; i++) s.scores[i] + (i == team ? points : 0)],
      phase: 'score',
      starter: seat < 0 ? s.starter : seat,
      last: DominoLast(how: how, seat: seat, team: team, points: points, pips: pips),
    );
  }

  int _value(DominoState s, DominoAction a, bool smart) {
    final pips = pipsOf(a.tile);
    if (!smart) return pips;
    final seat = s.turn;
    final rest = [
      for (final t in s.hands[seat])
        if (t != a.tile) t,
    ];
    if (rest.isEmpty) return 10000;
    final e = ends(s);
    final open = e.isEmpty
        ? dominoTiles[a.tile]
        : a.side == 'l'
        ? [_other(a.tile, e[0]), e[1]]
        : [e[0], _other(a.tile, e[1])];
    var v =
        pips +
        (isDouble(a.tile) ? 10 : 0) +
        6 * rest.where((t) => hasNumber(t, open[0]) || hasNumber(t, open[1])).length;
    for (final n in {...open}) {
      if (s.voids[(seat + 1) % 4].contains(n)) v += 14;
      if (s.voids[(seat + 3) % 4].contains(n)) v += 7;
      if (s.voids[(seat + 2) % 4].contains(n)) v -= 14;
    }
    return v;
  }

  /// The move of the seat on turn: random with the seat's error chance, else the best valued one.
  DominoAction choose(DominoState s, int level, Prng ai) {
    final legal = legalActions(s);
    final partner = s.turn == 2;
    final err = partner ? _c.partnerErrorPct : _c.aiErrorPct[level - 1];
    if (ai.nextInt(100) < err) return legal[ai.nextInt(legal.length)];
    var best = legal[0];
    if (best.op != 'play') return best;
    var bv = _value(s, best, partner || level >= 3);
    for (final a in legal.skip(1)) {
      final v = _value(s, a, partner || level >= 3);
      if (v > bv) {
        best = a;
        bv = v;
      }
    }
    return best;
  }

  @override
  DominoAction aiAction(DominoState s, int level, Prng ai) {
    if (s.over || actor(s) == 0) throw IllegalAction(id, 'ai');
    return choose(s, level, ai);
  }

  @override
  DominoResult? result(DominoState s) {
    if (!s.over) return null;
    final d = s.scores[0] - s.scores[1];
    final m = _c.starMargins;
    return DominoResult(
      winner: d > 0
          ? 'player'
          : d == 0
          ? 'draw'
          : 'ai',
      stars: d <= 0
          ? 0
          : d >= m[0]
          ? 3
          : d >= m[1]
          ? 2
          : 1,
      score: s.scores[0],
      scores: [...s.scores],
    );
  }

  @override
  DominoAction actionFromJson(Map<String, Object?> json) => DominoAction.fromJson(json);

  @override
  Map<String, Object?> stateToJson(DominoState state) => state.toJson();

  @override
  Map<String, Object?> resultToJson(DominoResult result) => result.toJson();
}

import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/loteria.md, version 1. Pure Dart: no Flutter imports here.
class LoteriaConfig {
  const LoteriaConfig({required this.rivals, required this.rounds, required this.aiMissPct, required this.starWins});

  factory LoteriaConfig.fromTuning(TuningMinigamesLoteria t) => LoteriaConfig(
    rivals: t.rivals,
    rounds: t.rounds,
    aiMissPct: List.unmodifiable(t.aiMissPct),
    starWins: t.starWins,
  );

  factory LoteriaConfig.fromJson(Map<String, Object?> j) => LoteriaConfig(
    rivals: j['rivals'] as int,
    rounds: j['rounds'] as int,
    aiMissPct: List.unmodifiable((j['aiMissPct'] as List).cast<int>()),
    starWins: j['starWins'] as int,
  );

  Map<String, Object?> toJson() => {
    'rivals': rivals,
    'rounds': rounds,
    'aiMissPct': [...aiMissPct],
    'starWins': starWins,
  };

  final int rivals, rounds, starWins;
  final List<int> aiMissPct;
}

const loteriaCards = 54;
const loteriaCells = 16;

int _mask(List<int> cells) => cells.fold(0, (m, c) => m | (1 << c));

/// The 16 winning shapes in spec order: rows, columns, diagonals, corners, middle, corner squares.
final List<int> loteriaShapes = List.unmodifiable([
  _mask([0, 1, 2, 3]),
  _mask([4, 5, 6, 7]),
  _mask([8, 9, 10, 11]),
  _mask([12, 13, 14, 15]),
  _mask([0, 4, 8, 12]),
  _mask([1, 5, 9, 13]),
  _mask([2, 6, 10, 14]),
  _mask([3, 7, 11, 15]),
  _mask([0, 5, 10, 15]),
  _mask([3, 6, 9, 12]),
  _mask([0, 3, 12, 15]),
  _mask([5, 6, 9, 10]),
  _mask([0, 1, 4, 5]),
  _mask([2, 3, 6, 7]),
  _mask([8, 9, 12, 13]),
  _mask([10, 11, 14, 15]),
]);

/// First complete shape of a bean mask, or −1.
int shapeOf(int marks) => loteriaShapes.indexWhere((m) => marks & m == m);

class LoteriaState {
  const LoteriaState({
    required this.boards,
    required this.marks,
    required this.deck,
    required this.called,
    required this.round,
    required this.phase,
    required this.wins,
    required this.winner,
    required this.shape,
    required this.beans,
    required this.misses,
    required this.fouls,
    required this.over,
    required this.rng,
  });

  /// 16 cards per seat (0 the player, 1.. the NPCs), cell i = row i div 4, column i mod 4.
  final List<List<int>> boards;

  /// Beans per seat as a bit mask of the cells.
  final List<int> marks;

  /// The 54 cards in calling order; the caller's card is deck[called − 1].
  final List<int> deck;
  final int called, round;
  final String phase;
  final List<int> wins;

  /// Seat that won the round (−1 while it runs or when nobody did) and the index of its shape.
  final int winner, shape;
  final int beans, misses, fouls;
  final bool over;
  final int rng;

  /// The card lying with the caller.
  int get current => deck[called - 1];

  bool marked(int seat, int cell) => marks[seat] & (1 << cell) != 0;

  LoteriaState copyWith({
    List<List<int>>? boards,
    List<int>? marks,
    List<int>? deck,
    int? called,
    int? round,
    String? phase,
    List<int>? wins,
    int? winner,
    int? shape,
    int? beans,
    int? misses,
    int? fouls,
    bool? over,
    int? rng,
  }) => LoteriaState(
    boards: boards ?? this.boards,
    marks: marks ?? this.marks,
    deck: deck ?? this.deck,
    called: called ?? this.called,
    round: round ?? this.round,
    phase: phase ?? this.phase,
    wins: wins ?? this.wins,
    winner: winner ?? this.winner,
    shape: shape ?? this.shape,
    beans: beans ?? this.beans,
    misses: misses ?? this.misses,
    fouls: fouls ?? this.fouls,
    over: over ?? this.over,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'boards': [
      for (final b in boards) [...b],
    ],
    'marks': [...marks],
    'deck': [...deck],
    'called': called,
    'round': round,
    'phase': phase,
    'wins': [...wins],
    'winner': winner,
    'shape': shape,
    'beans': beans,
    'misses': misses,
    'fouls': fouls,
    'over': over,
    'rng': rng,
  };
}

/// {by: player, op: mark, cell}, {by: player, op: loteria}, {by: ai, op: call, marks},
/// {by: player, op: next} or {by: timeout}.
class LoteriaAction {
  const LoteriaAction.mark(this.cell) : by = 'player', op = 'mark', marks = const [];
  const LoteriaAction.loteria() : by = 'player', op = 'loteria', cell = -1, marks = const [];
  const LoteriaAction.call(this.marks) : by = 'ai', op = 'call', cell = -1;
  const LoteriaAction.next() : by = 'player', op = 'next', cell = -1, marks = const [];
  const LoteriaAction.timeout() : by = 'timeout', op = '', cell = -1, marks = const [];

  factory LoteriaAction.fromJson(Map<String, Object?> j) => switch ((j['by'], j['op'])) {
    ('timeout', _) => const LoteriaAction.timeout(),
    (_, 'mark') => LoteriaAction.mark(j['cell'] as int),
    (_, 'loteria') => const LoteriaAction.loteria(),
    (_, 'call') => LoteriaAction.call(List.unmodifiable((j['marks'] as List).cast<bool>())),
    (_, 'next') => const LoteriaAction.next(),
    _ => throw IllegalAction('loteria', j),
  };

  final String by, op;
  final int cell;
  final List<bool> marks;

  Map<String, Object?> toJson() => {
    'by': by,
    if (op != '') 'op': op,
    if (op == 'mark') 'cell': cell,
    if (op == 'call') 'marks': [...marks],
  };

  @override
  bool operator ==(Object other) =>
      other is LoteriaAction &&
      other.by == by &&
      other.op == op &&
      other.cell == cell &&
      other.marks.length == marks.length &&
      Iterable.generate(marks.length).every((i) => other.marks[i] == marks[i]);

  @override
  int get hashCode => Object.hash(by, op, cell, Object.hashAll(marks));

  @override
  String toString() => toJson().toString();
}

class LoteriaResult {
  const LoteriaResult({required this.winner, required this.stars, required this.score, required this.wins});

  final String winner;
  final int stars, score;
  final List<int> wins;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'wins': [...wins],
  };
}

/// What a tap on a cell would do now.
enum LoteriaTap { bean, late, foul }

class LoteriaRules extends MgRules<LoteriaState, LoteriaAction, LoteriaResult> {
  LoteriaConfig? _cfg;

  LoteriaConfig get _c => _cfg ?? (throw StateError('loteria: init first'));

  @override
  String get id => 'loteria';

  @override
  int get specVersion => 1;

  @override
  LoteriaState init(Map<String, Object?> config, int seed) => start(LoteriaConfig.fromJson(config), seed);

  LoteriaState start(LoteriaConfig config, int seed) {
    _cfg = config;
    final r = Prng(seed);
    final seats = config.rivals + 1;
    return _newRound(
      LoteriaState(
        boards: const [],
        marks: const [],
        deck: const [],
        called: 0,
        round: 1,
        phase: 'play',
        wins: List.filled(seats, 0),
        winner: -1,
        shape: -1,
        beans: 0,
        misses: 0,
        fouls: 0,
        over: false,
        rng: r.state,
      ),
    );
  }

  LoteriaState _newRound(LoteriaState s) {
    final r = Prng(s.rng);
    List<int> all() => List.generate(loteriaCards, (i) => i);
    final boards = [for (var i = 0; i <= _c.rivals; i++) r.shuffle(all()).sublist(0, loteriaCells)];
    final deck = r.shuffle(all());
    return s.copyWith(
      boards: boards,
      marks: List.filled(boards.length, 0),
      deck: deck,
      called: 1,
      phase: 'play',
      winner: -1,
      shape: -1,
      rng: r.state,
    );
  }

  @override
  List<LoteriaAction> legalActions(LoteriaState s) {
    if (s.over) return const [];
    if (s.phase == 'score') return const [LoteriaAction.next()];
    return [
      for (var i = 0; i < loteriaCells; i++)
        if (!s.marked(0, i)) LoteriaAction.mark(i),
      const LoteriaAction.loteria(),
    ];
  }

  LoteriaState _win(LoteriaState s, int seat, int shape) {
    final wins = [...s.wins];
    wins[seat] += 1;
    return s.copyWith(wins: wins, winner: seat, shape: shape, phase: 'score');
  }

  bool _calledBefore(LoteriaState s, int card) => s.deck.sublist(0, s.called - 1).contains(card);

  /// What a tap on [cell] would do now: a bean, too late, or a mistake.
  LoteriaTap tapKind(LoteriaState s, int cell) {
    final card = s.boards[0][cell];
    if (card == s.current) return LoteriaTap.bean;
    return _calledBefore(s, card) ? LoteriaTap.late : LoteriaTap.foul;
  }

  @override
  LoteriaState apply(LoteriaState s, LoteriaAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    if (s.phase == 'score') {
      if (a.by != 'player' || a.op != 'next') throw IllegalAction(id, a);
      return s.round >= _c.rounds ? s.copyWith(over: true) : _newRound(s.copyWith(round: s.round + 1));
    }
    if (a.by == 'ai') {
      if (a.op != 'call' || a.marks.length != _c.rivals) throw IllegalAction(id, a);
      final card = s.current;
      final marks = [...s.marks];
      for (var seat = 1; seat <= _c.rivals; seat++) {
        final cell = s.boards[seat].indexOf(card);
        if (a.marks[seat - 1] && cell >= 0) marks[seat] |= 1 << cell;
      }
      final mine = s.boards[0].indexOf(card);
      final t = s.copyWith(marks: marks, misses: s.misses + (mine >= 0 && marks[0] & (1 << mine) == 0 ? 1 : 0));
      for (var seat = 1; seat <= _c.rivals; seat++) {
        final shape = shapeOf(marks[seat]);
        if (shape >= 0) return _win(t, seat, shape);
      }
      if (s.called >= loteriaCards) return t.copyWith(phase: 'score', winner: -1, shape: -1);
      return t.copyWith(called: s.called + 1);
    }
    switch (a.op) {
      case 'mark':
        final i = a.cell;
        if (i < 0 || i >= loteriaCells || s.marked(0, i)) throw IllegalAction(id, a);
        switch (tapKind(s, i)) {
          case LoteriaTap.bean:
            final marks = [...s.marks];
            marks[0] |= 1 << i;
            return s.copyWith(marks: marks, beans: s.beans + 1);
          case LoteriaTap.late:
            return s;
          case LoteriaTap.foul:
            return s.copyWith(fouls: s.fouls + 1);
        }
      case 'loteria':
        final shape = shapeOf(s.marks[0]);
        return shape >= 0 ? _win(s, 0, shape) : s.copyWith(fouls: s.fouls + 1);
    }
    throw IllegalAction(id, a);
  }

  @override
  LoteriaAction aiAction(LoteriaState s, int level, Prng ai) {
    if (s.over || s.phase != 'play') throw IllegalAction(id, 'ai');
    final card = s.current;
    final miss = _c.aiMissPct[level - 1];
    return LoteriaAction.call(
      List.unmodifiable([
        for (var seat = 1; seat <= _c.rivals; seat++)
          if (s.boards[seat].indexOf(card) case final cell when cell >= 0 && !s.marked(seat, cell))
            ai.nextInt(100) >= miss
          else
            false,
      ]),
    );
  }

  @override
  LoteriaResult? result(LoteriaState s) {
    if (!s.over) return null;
    final mine = s.wins[0];
    final d = mine - s.wins.skip(1).reduce(math.max);
    return LoteriaResult(
      winner: d > 0
          ? 'player'
          : d == 0
          ? 'draw'
          : 'ai',
      stars: d > 0
          ? (mine >= _c.starWins ? 3 : 2)
          : d == 0 && mine > 0
          ? 1
          : 0,
      score: math.max(0, 10 * mine + s.beans - s.fouls),
      wins: [...s.wins],
    );
  }

  @override
  LoteriaAction actionFromJson(Map<String, Object?> json) => LoteriaAction.fromJson(json);

  @override
  Map<String, Object?> stateToJson(LoteriaState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(LoteriaResult r) => r.toJson();
}

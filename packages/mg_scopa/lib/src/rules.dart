import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/scopa.md, version 1. Pure Dart: no Flutter imports here.
class ScopaConfig {
  const ScopaConfig({
    required this.target,
    required this.maxDeals,
    required this.aiErrorPct,
    required this.aiSamples,
    required this.aiDepth,
    required this.aiWeights,
    required this.starMargins,
  });

  factory ScopaConfig.fromTuning(TuningMinigamesScopa t) => ScopaConfig(
    target: t.target,
    maxDeals: t.maxDeals,
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    aiSamples: List.unmodifiable(t.aiSamples),
    aiDepth: List.unmodifiable(t.aiDepth),
    aiWeights: List.unmodifiable(t.aiWeights),
    starMargins: List.unmodifiable(t.starMargins),
  );

  factory ScopaConfig.fromJson(Map<String, Object?> j) {
    List<int> ints(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return ScopaConfig(
      target: j['target'] as int,
      maxDeals: j['maxDeals'] as int,
      aiErrorPct: ints('aiErrorPct'),
      aiSamples: ints('aiSamples'),
      aiDepth: ints('aiDepth'),
      aiWeights: ints('aiWeights'),
      starMargins: ints('starMargins'),
    );
  }

  final int target, maxDeals;
  final List<int> aiErrorPct, aiSamples, aiDepth;

  /// Worth of a captured card, a coin, the settebello, one step of primiera, a scopa.
  final List<int> aiWeights;
  final List<int> starMargins;
}

/// Card 0–39: suit = c div 10 (swords, clubs, coins, cups), value = c mod 10 + 1 (8 knave, 9 knight, 10 king).
int suitOf(int c) => c ~/ 10;
int valueOf(int c) => c % 10 + 1;
const scopaCoins = 2;

/// The seven of coins.
const settebello = 26;

/// Primiera points by card value 1–10.
const _prime = [16, 12, 13, 14, 15, 18, 21, 10, 10, 10];
int primeOf(int c) => _prime[c % 10];

/// The primiera of a pile: the best card of every suit added up, 0 without all four suits.
int primiera(List<int> cards) {
  final best = [0, 0, 0, 0];
  for (final c in cards) {
    best[suitOf(c)] = math.max(best[suitOf(c)], primeOf(c));
  }
  return best.contains(0) ? 0 : best.reduce((a, b) => a + b);
}

/// What [card] may take from the table: single cards of its value when there are any, else every
/// set of cards adding up to it, in table order. Empty when it takes nothing.
List<List<int>> captures(List<int> table, int card) {
  final v = valueOf(card);
  final same = [
    for (final c in table)
      if (valueOf(c) == v) [c],
  ];
  if (same.isNotEmpty) return same;
  final out = <List<int>>[];
  final pick = <int>[];
  void go(int i, int left) {
    if (left == 0) {
      out.add([...pick]);
      return;
    }
    for (var j = i; j < table.length; j++) {
      final x = valueOf(table[j]);
      if (x > left) continue;
      pick.add(table[j]);
      go(j + 1, left - x);
      pick.removeLast();
    }
  }

  go(0, v);
  return out;
}

String _byOf(int side) => side == 0 ? 'player' : 'ai';

List<int> _without(List<int> cards, List<int> gone) => [
  for (final c in cards)
    if (!gone.contains(c)) c,
];

List<List<int>> _copy(List<List<int>> l) => [
  for (final x in l) [...x],
];

/// The last card played: who, which, what it took, and whether it swept the table.
class ScopaMove {
  const ScopaMove({required this.by, required this.card, required this.take, required this.scopa});

  static const none = ScopaMove(by: -1, card: -1, take: [], scopa: false);

  final int by, card;
  final List<int> take;
  final bool scopa;

  Map<String, Object?> toJson() => {
    'by': by,
    'card': card,
    'take': [...take],
    'scopa': scopa,
  };
}

/// The last scoring: what both sides took (pairs), who has the settebello (−1 before the first one).
class ScopaLast {
  const ScopaLast({
    required this.cards,
    required this.coins,
    required this.settebello,
    required this.prime,
    required this.scope,
    required this.gain,
  });

  static const none = ScopaLast(
    cards: [0, 0],
    coins: [0, 0],
    settebello: -1,
    prime: [0, 0],
    scope: [0, 0],
    gain: [0, 0],
  );

  final List<int> cards, coins, prime, scope, gain;
  final int settebello;

  Map<String, Object?> toJson() => {
    'cards': [...cards],
    'coins': [...coins],
    'settebello': settebello,
    'prime': [...prime],
    'scope': [...scope],
    'gain': [...gain],
  };
}

class ScopaState {
  const ScopaState({
    required this.hands,
    required this.table,
    required this.deck,
    required this.taken,
    required this.scope,
    required this.taker,
    required this.first,
    required this.turn,
    required this.move,
    required this.phase,
    required this.scores,
    required this.deal,
    required this.last,
    required this.over,
    required this.rng,
  });

  final List<List<int>> hands, taken;
  final List<int> table, deck, scope, scores;

  /// Who captured last in the deal (takes the rest of the table), −1 nobody yet.
  final int taker;
  final int first, turn, deal, rng;
  final ScopaMove move;
  final String phase;
  final ScopaLast last;
  final bool over;

  ScopaState copyWith({
    List<List<int>>? hands,
    List<int>? table,
    List<int>? deck,
    List<List<int>>? taken,
    List<int>? scope,
    int? taker,
    int? first,
    int? turn,
    ScopaMove? move,
    String? phase,
    List<int>? scores,
    int? deal,
    ScopaLast? last,
    bool? over,
    int? rng,
  }) => ScopaState(
    hands: hands ?? this.hands,
    table: table ?? this.table,
    deck: deck ?? this.deck,
    taken: taken ?? this.taken,
    scope: scope ?? this.scope,
    taker: taker ?? this.taker,
    first: first ?? this.first,
    turn: turn ?? this.turn,
    move: move ?? this.move,
    phase: phase ?? this.phase,
    scores: scores ?? this.scores,
    deal: deal ?? this.deal,
    last: last ?? this.last,
    over: over ?? this.over,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'hands': _copy(hands),
    'table': [...table],
    'deck': [...deck],
    'taken': _copy(taken),
    'scope': [...scope],
    'taker': taker,
    'first': first,
    'turn': turn,
    'move': move.toJson(),
    'phase': phase,
    'scores': [...scores],
    'deal': deal,
    'last': last.toJson(),
    'over': over,
    'rng': rng,
  };
}

/// {by, op: play, card, take}, {by: player, op: next} or {by: timeout}.
class ScopaAction {
  const ScopaAction.play(this.by, this.card, this.take) : op = 'play';
  const ScopaAction.next() : by = 'player', op = 'next', card = -1, take = const [];
  const ScopaAction.timeout() : by = 'timeout', op = '', card = -1, take = const [];

  factory ScopaAction.fromJson(Map<String, Object?> j) => j['by'] == 'timeout'
      ? const ScopaAction.timeout()
      : j['op'] == 'next'
      ? const ScopaAction.next()
      : ScopaAction.play(j['by'] as String, j['card'] as int, List.unmodifiable((j['take'] as List).cast<int>()));

  final String by, op;
  final int card;
  final List<int> take;

  Map<String, Object?> toJson() => {
    'by': by,
    if (op != '') 'op': op,
    if (op == 'play') ...{
      'card': card,
      'take': [...take],
    },
  };

  @override
  bool operator ==(Object other) =>
      other is ScopaAction &&
      other.by == by &&
      other.op == op &&
      other.card == card &&
      other.take.length == take.length &&
      [for (var i = 0; i < take.length; i++) take[i] == other.take[i]].every((x) => x);

  @override
  int get hashCode => Object.hash(by, op, card, Object.hashAll(take));

  @override
  String toString() => toJson().toString();
}

class ScopaResult {
  const ScopaResult({required this.winner, required this.stars, required this.score, required this.scores});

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

class ScopaRules extends MgRules<ScopaState, ScopaAction, ScopaResult> {
  ScopaConfig? _cfg;

  ScopaConfig get _c => _cfg ?? (throw StateError('scopa: init first'));

  @override
  String get id => 'scopa';

  @override
  int get specVersion => 1;

  @override
  ScopaState init(Map<String, Object?> config, int seed) => start(ScopaConfig.fromJson(config), seed);

  ScopaState start(ScopaConfig config, int seed) {
    _cfg = config;
    final r = Prng(seed);
    final first = r.nextInt(2);
    return _newDeal(
      ScopaState(
        hands: const [],
        table: const [],
        deck: const [],
        taken: const [],
        scope: const [0, 0],
        taker: -1,
        first: first,
        turn: first,
        move: ScopaMove.none,
        phase: 'play',
        scores: const [0, 0],
        deal: 1,
        last: ScopaLast.none,
        over: false,
        rng: r.state,
      ),
    );
  }

  ScopaState _newDeal(ScopaState s) {
    final r = Prng(s.rng);
    List<int> deck;
    // Three or four kings on the table would make a scopa impossible: deal again.
    do {
      deck = r.shuffle([for (var i = 0; i < 40; i++) i]);
    } while (deck.take(4).where((c) => valueOf(c) == 10).length > 2);
    return s.copyWith(
      table: deck.sublist(0, 4),
      hands: [deck.sublist(4, 7)..sort(), deck.sublist(7, 10)..sort()],
      deck: deck.sublist(10),
      taken: const [[], []],
      scope: const [0, 0],
      taker: -1,
      turn: s.first,
      move: ScopaMove.none,
      phase: 'play',
      rng: r.state,
    );
  }

  /// Who decides now: the side on turn; the score sheet waits for the player.
  int actor(ScopaState s) => s.phase == 'score' ? 0 : s.turn;

  @override
  List<ScopaAction> legalActions(ScopaState s) {
    if (s.over) return const [];
    if (s.phase == 'score') return const [ScopaAction.next()];
    final by = _byOf(s.turn);
    return [
      for (final card in s.hands[s.turn])
        for (final take in _options(s.table, card)) ScopaAction.play(by, card, take),
    ];
  }

  static List<List<int>> _options(List<int> table, int card) {
    final sets = captures(table, card);
    return sets.isEmpty ? const [[]] : sets;
  }

  /// True when the points decide the game (checked at the end of a deal).
  bool decided(ScopaState s) =>
      (math.max(s.scores[0], s.scores[1]) >= _c.target && s.scores[0] != s.scores[1]) || s.deal >= _c.maxDeals;

  @override
  ScopaState apply(ScopaState s, ScopaAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    if (!legalActions(s).contains(a)) throw IllegalAction(id, a);
    if (a.op == 'next') {
      if (decided(s)) return s.copyWith(over: true);
      return _newDeal(s.copyWith(deal: s.deal + 1, first: 1 - s.first));
    }
    final me = s.turn;
    final took = a.take.isNotEmpty;
    final hands = [
      for (var i = 0; i < 2; i++) i == me ? _without(s.hands[i], [a.card]) : s.hands[i],
    ];
    final empty = hands[0].isEmpty && hands[1].isEmpty;
    final end = empty && s.deck.isEmpty;
    final table = took ? _without(s.table, a.take) : [...s.table, a.card];
    final scopa = took && table.isEmpty && !end;
    final n = s.copyWith(
      hands: hands,
      table: table,
      taken: [
        for (var i = 0; i < 2; i++) i == me && took ? [...s.taken[i], a.card, ...a.take] : s.taken[i],
      ],
      scope: [for (var i = 0; i < 2; i++) s.scope[i] + (i == me && scopa ? 1 : 0)],
      taker: took ? me : s.taker,
      move: ScopaMove(by: me, card: a.card, take: a.take, scopa: scopa),
      turn: 1 - me,
    );
    if (end) return _score(n);
    if (!empty) return n;
    return n.copyWith(hands: [n.deck.sublist(0, 3)..sort(), n.deck.sublist(3, 6)..sort()], deck: n.deck.sublist(6));
  }

  ScopaState _score(ScopaState s) {
    final taken = [
      for (var i = 0; i < 2; i++) i == s.taker ? [...s.taken[i], ...s.table] : s.taken[i],
    ];
    final cards = [for (final t in taken) t.length];
    final coins = [for (final t in taken) t.where((c) => suitOf(c) == scopaCoins).length];
    final prime = [for (final t in taken) primiera(t)];
    final seven = taken.indexWhere((t) => t.contains(settebello));
    int more(List<int> p, int i) => p[i] > p[1 - i] ? 1 : 0;
    final gain = [
      for (var i = 0; i < 2; i++) more(cards, i) + more(coins, i) + (seven == i ? 1 : 0) + more(prime, i) + s.scope[i],
    ];
    return s.copyWith(
      table: const [],
      taken: taken,
      phase: 'score',
      scores: [for (var i = 0; i < 2; i++) s.scores[i] + gain[i]],
      last: ScopaLast(cards: cards, coins: coins, settebello: seven, prime: prime, scope: s.scope, gain: gain),
    );
  }

  /// What a pile grows by when [cards] are captured, in the weights of the AI.
  int _worth(List<int> cards) {
    final w = _c.aiWeights;
    var v = 0;
    for (final c in cards) {
      v +=
          w[0] +
          (suitOf(c) == scopaCoins ? w[1] : 0) +
          (c == settebello ? w[2] : 0) +
          math.max(0, primeOf(c) - 14) * w[3];
    }
    return v;
  }

  /// Gain of playing [card] for [take]: the captured worth and the scopa, or minus the worth of a card
  /// given away.
  int _gain(List<int> table, int card, List<int> take, bool lastCard) {
    if (take.isEmpty) return -(_worth([card]) ~/ 2);
    return _worth([card]) + _worth(take) + (take.length == table.length && !lastCard ? _c.aiWeights[4] : 0);
  }

  /// The greedy card of [hand]: the best gain, ties → the first in order.
  ({int card, List<int> take, int gain}) _greedy(List<int> table, List<int> hand, bool lastCard) {
    ({int card, List<int> take, int gain})? best;
    for (final card in hand) {
      for (final take in _options(table, card)) {
        final gain = _gain(table, card, take, lastCard);
        if (best == null || gain > best.gain) best = (card: card, take: take, gain: gain);
      }
    }
    return best!;
  }

  /// The decision of the side on turn: every play followed by a few greedy plies against sampled hands.
  ScopaAction choose(ScopaState s, int level, Prng ai) {
    final me = s.turn;
    final legal = legalActions(s);
    if (ai.nextInt(100) < _c.aiErrorPct[level - 1]) return legal[ai.nextInt(legal.length)];
    if (legal.length == 1) return legal[0];
    final known = {...s.hands[me], ...s.table, ...s.taken[0], ...s.taken[1]};
    final unseen = [
      for (var c = 0; c < 40; c++)
        if (!known.contains(c)) c,
    ];
    final k = s.hands[1 - me].length;
    final open = s.deck.isEmpty;
    final samples = open ? 1 : _c.aiSamples[level - 1];
    final depth = _c.aiDepth[level - 1];
    final sum = List.filled(legal.length, 0);
    for (var n = 0; n < samples; n++) {
      for (var i = 0; i < k && !open; i++) {
        final j = i + ai.nextInt(unseen.length - i);
        final x = unseen[i];
        unseen[i] = unseen[j];
        unseen[j] = x;
      }
      for (var i = 0; i < legal.length; i++) {
        final a = legal[i];
        final hands = [
          for (var p = 0; p < 2; p++) p == me ? _without(s.hands[me], [a.card]) : unseen.sublist(0, k),
        ];
        var v = _gain(s.table, a.card, a.take, open && hands[0].isEmpty && hands[1].isEmpty);
        var table = a.take.isEmpty ? [...s.table, a.card] : _without(s.table, a.take);
        var side = 1 - me;
        for (var d = 1; d < depth && hands[side].isNotEmpty; d++) {
          final g = _greedy(table, hands[side], open && hands[side].length == 1 && hands[1 - side].isEmpty);
          v += side == me ? g.gain : -g.gain;
          hands[side] = _without(hands[side], [g.card]);
          table = g.take.isEmpty ? [...table, g.card] : _without(table, g.take);
          side = 1 - side;
        }
        sum[i] += v;
      }
    }
    var b = 0;
    for (var i = 1; i < legal.length; i++) {
      if (sum[i] > sum[b]) b = i;
    }
    return legal[b];
  }

  @override
  ScopaAction aiAction(ScopaState s, int level, Prng ai) {
    if (s.over || actor(s) == 0) throw IllegalAction(id, 'ai');
    return choose(s, level, ai);
  }

  @override
  ScopaResult? result(ScopaState s) {
    if (!s.over) return null;
    final d = s.scores[0] - s.scores[1];
    final m = _c.starMargins;
    return ScopaResult(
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
  ScopaAction actionFromJson(Map<String, Object?> json) => ScopaAction.fromJson(json);

  @override
  Map<String, Object?> stateToJson(ScopaState state) => state.toJson();

  @override
  Map<String, Object?> resultToJson(ScopaResult result) => result.toJson();
}

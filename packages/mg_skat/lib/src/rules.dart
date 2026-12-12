import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/skat.md, version 1. Pure Dart: no Flutter imports here.
class SkatConfig {
  const SkatConfig({
    required this.deals,
    required this.base,
    required this.bidSuit,
    required this.bidGrand,
    required this.aiErrorPct,
    required this.starMargins,
  });

  factory SkatConfig.fromTuning(TuningMinigamesSkat t) => SkatConfig(
    deals: t.deals,
    base: List.unmodifiable(t.base),
    bidSuit: List.unmodifiable(t.bidSuit),
    bidGrand: List.unmodifiable(t.bidGrand),
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    starMargins: List.unmodifiable(t.starMargins),
  );

  factory SkatConfig.fromJson(Map<String, Object?> j) {
    List<int> ints(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return SkatConfig(
      deals: j['deals'] as int,
      base: ints('base'),
      bidSuit: ints('bidSuit'),
      bidGrand: ints('bidGrand'),
      aiErrorPct: ints('aiErrorPct'),
      starMargins: ints('starMargins'),
    );
  }

  final int deals;
  final List<int> base, bidSuit, bidGrand, aiErrorPct, starMargins;
}

/// Card 0–31: suit = c div 8 (♦ ♥ ♠ ♣), rank = c mod 8 (7 8 9 Q K 10 A, jack last).
int rankOf(int c) => c % 8;
int suitOf(int c) => c ~/ 8;
const skatJack = 7;
const skatAce = 6;
const skatTen = 5;
const skatGrand = 4;
const _points = [0, 0, 0, 3, 4, 10, 11, 2];
int pointsOf(int c) => _points[rankOf(c)];
bool isTrump(int c, int trump) => rankOf(c) == skatJack || suitOf(c) == trump;

/// The suit a card follows: its own, or 9 for every trump.
int _followOf(int c, int trump) => isTrump(c, trump) ? 9 : suitOf(c);
int powerOf(int c, int trump) => rankOf(c) == skatJack
    ? 100 + suitOf(c)
    : suitOf(c) == trump
    ? 50 + rankOf(c)
    : rankOf(c);

/// [b] played after [a] takes the trick from it.
bool beats(int b, int a, int trump) {
  final fa = _followOf(a, trump), fb = _followOf(b, trump);
  return fa == fb ? powerOf(b, trump) > powerOf(a, trump) : fb == 9;
}

/// Index of the winning card of a (partial) trick.
int bestOfTrick(List<int> trick, int trump) {
  var w = 0;
  for (var i = 1; i < trick.length; i++) {
    if (beats(trick[i], trick[w], trump)) w = i;
  }
  return w;
}

int _sum(List<int> cs) => cs.fold(0, (a, c) => a + pointsOf(c));
String _byOf(int seat) => seat == 0 ? 'player' : 'ai';

/// A finished trick: cards in play order, who led it and who took it.
class SkatTrick {
  const SkatTrick({required this.cards, required this.leader, required this.winner});

  static const empty = SkatTrick(cards: [], leader: -1, winner: -1);

  final List<int> cards;
  final int leader, winner;

  Map<String, Object?> toJson() => {
    'cards': [...cards],
    'leader': leader,
    'winner': winner,
  };
}

/// The last finished deal (score sheet): [value] = what the soloist got (negative when lost).
class SkatLast {
  const SkatLast({
    required this.solo,
    required this.trump,
    required this.points,
    required this.won,
    required this.schneider,
    required this.value,
  });

  final int solo, trump, points, value;
  final bool won, schneider;

  Map<String, Object?> toJson() => {
    'solo': solo,
    'trump': trump,
    'points': points,
    'won': won,
    'schneider': schneider,
    'value': value,
  };
}

class SkatState {
  const SkatState({
    required this.hands,
    required this.skat,
    required this.phase,
    required this.forehand,
    required this.turn,
    required this.bids,
    required this.solo,
    required this.forced,
    required this.trump,
    required this.trick,
    required this.leader,
    required this.lastTrick,
    required this.played,
    required this.points,
    required this.tricks,
    required this.deal,
    required this.scores,
    required this.last,
    required this.over,
    required this.rng,
  });

  /// Seats 0 you, 1 left, 2 right; ascending cards.
  final List<List<int>> hands;

  /// The two face-down cards; after the discard the soloist's two cards.
  final List<int> skat;
  final String phase;
  final int forehand, turn;

  /// Bid of each seat: −1 not yet, 0 pass, 1 suit game, 2 grand.
  final List<int> bids;
  final int solo;
  final bool forced;

  /// 0 ♦, 1 ♥, 2 ♠, 3 ♣, 4 grand, −1 not chosen yet.
  final int trump;
  final List<int> trick;
  final int leader;
  final SkatTrick lastTrick;

  /// Cards of the finished tricks of the deal, in play order.
  final List<int> played;

  /// Card points [soloist, defenders].
  final List<int> points;
  final int tricks, deal;
  final List<int> scores;
  final SkatLast last;
  final bool over;
  final int rng;

  SkatState copyWith({
    List<List<int>>? hands,
    List<int>? skat,
    String? phase,
    int? forehand,
    int? turn,
    List<int>? bids,
    int? solo,
    bool? forced,
    int? trump,
    List<int>? trick,
    int? leader,
    SkatTrick? lastTrick,
    List<int>? played,
    List<int>? points,
    int? tricks,
    int? deal,
    List<int>? scores,
    SkatLast? last,
    bool? over,
    int? rng,
  }) => SkatState(
    hands: hands ?? this.hands,
    skat: skat ?? this.skat,
    phase: phase ?? this.phase,
    forehand: forehand ?? this.forehand,
    turn: turn ?? this.turn,
    bids: bids ?? this.bids,
    solo: solo ?? this.solo,
    forced: forced ?? this.forced,
    trump: trump ?? this.trump,
    trick: trick ?? this.trick,
    leader: leader ?? this.leader,
    lastTrick: lastTrick ?? this.lastTrick,
    played: played ?? this.played,
    points: points ?? this.points,
    tricks: tricks ?? this.tricks,
    deal: deal ?? this.deal,
    scores: scores ?? this.scores,
    last: last ?? this.last,
    over: over ?? this.over,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'hands': [
      for (final h in hands) [...h],
    ],
    'skat': [...skat],
    'phase': phase,
    'forehand': forehand,
    'turn': turn,
    'bids': [...bids],
    'solo': solo,
    'forced': forced,
    'trump': trump,
    'trick': [...trick],
    'leader': leader,
    'lastTrick': lastTrick.toJson(),
    'played': [...played],
    'points': [...points],
    'tricks': tricks,
    'deal': deal,
    'scores': [...scores],
    'last': last.toJson(),
    'over': over,
    'rng': rng,
  };
}

/// {by, op: bid, bid}, {by, op: trump, trump}, {by, op: discard, cards}, {by, op: play, card},
/// {by: player, op: next} or {by: timeout}. [value] is the bid, the trump or the card.
class SkatAction {
  const SkatAction.bid(this.by, this.value) : op = 'bid', cards = const [];
  const SkatAction.trump(this.by, this.value) : op = 'trump', cards = const [];
  const SkatAction.play(this.by, this.value) : op = 'play', cards = const [];
  const SkatAction.discard(this.by, this.cards) : op = 'discard', value = -1;
  const SkatAction.next() : by = 'player', op = 'next', value = -1, cards = const [];
  const SkatAction.timeout() : by = 'timeout', op = '', value = -1, cards = const [];

  factory SkatAction.fromJson(Map<String, Object?> j) {
    if (j['by'] == 'timeout') return const SkatAction.timeout();
    final by = j['by'] as String;
    return switch (j['op']) {
      'bid' => SkatAction.bid(by, j['bid'] as int),
      'trump' => SkatAction.trump(by, j['trump'] as int),
      'play' => SkatAction.play(by, j['card'] as int),
      'discard' => SkatAction.discard(by, (j['cards'] as List).cast<int>()),
      'next' => const SkatAction.next(),
      _ => throw IllegalAction('skat', j),
    };
  }

  final String by, op;
  final int value;
  final List<int> cards;

  Map<String, Object?> toJson() => {
    'by': by,
    if (op != '') 'op': op,
    if (op == 'bid') 'bid': value,
    if (op == 'trump') 'trump': value,
    if (op == 'play') 'card': value,
    if (op == 'discard') 'cards': [...cards],
  };

  @override
  bool operator ==(Object other) =>
      other is SkatAction &&
      other.by == by &&
      other.op == op &&
      other.value == value &&
      other.cards.length == cards.length &&
      [for (var i = 0; i < cards.length; i++) cards[i] == other.cards[i]].every((x) => x);

  @override
  int get hashCode => Object.hash(by, op, value, Object.hashAll(cards));

  @override
  String toString() => toJson().toString();
}

class SkatResult {
  const SkatResult({required this.winner, required this.stars, required this.score, required this.scores});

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

class SkatRules extends MgRules<SkatState, SkatAction, SkatResult> {
  SkatConfig? _cfg;

  SkatConfig get _c => _cfg ?? (throw StateError('skat: init first'));

  @override
  String get id => 'skat';

  @override
  int get specVersion => 1;

  @override
  SkatState init(Map<String, Object?> config, int seed) => start(SkatConfig.fromJson(config), seed);

  SkatState start(SkatConfig config, int seed) {
    _cfg = config;
    return _newDeal(
      SkatState(
        hands: const [],
        skat: const [],
        phase: 'bid',
        forehand: 0,
        turn: 0,
        bids: const [],
        solo: -1,
        forced: false,
        trump: -1,
        trick: const [],
        leader: 0,
        lastTrick: SkatTrick.empty,
        played: const [],
        points: const [0, 0],
        tricks: 0,
        deal: 1,
        scores: const [0, 0, 0],
        last: const SkatLast(solo: -1, trump: -1, points: 0, won: false, schneider: false, value: 0),
        over: false,
        rng: Prng(seed).state,
      ),
    );
  }

  SkatState _newDeal(SkatState s) {
    final r = withRng(s.rng, (p) => p.shuffle([for (var i = 0; i < 32; i++) i]));
    final forehand = (s.deal - 1) % 3;
    return s.copyWith(
      hands: [for (var i = 0; i < 3; i++) r.value.sublist(i * 10, i * 10 + 10)..sort()],
      skat: r.value.sublist(30)..sort(),
      phase: 'bid',
      forehand: forehand,
      turn: forehand,
      bids: const [-1, -1, -1],
      solo: -1,
      forced: false,
      trump: -1,
      trick: const [],
      leader: forehand,
      lastTrick: SkatTrick.empty,
      played: const [],
      points: const [0, 0],
      tricks: 0,
      rng: r.rng,
    );
  }

  /// Who decides now: the seat on turn; the score sheet waits for the player.
  int actor(SkatState s) => s.phase == 'score' ? 0 : s.turn;

  List<int> legalCards(SkatState s) {
    if (s.over || s.phase != 'play') return const [];
    final hand = s.hands[s.turn];
    if (s.trick.isEmpty) return [...hand];
    final led = _followOf(s.trick.first, s.trump);
    final follow = [
      for (final c in hand)
        if (_followOf(c, s.trump) == led) c,
    ];
    return follow.isNotEmpty ? follow : [...hand];
  }

  @override
  List<SkatAction> legalActions(SkatState s) {
    if (s.over) return const [];
    final by = _byOf(s.turn);
    switch (s.phase) {
      case 'bid':
        final top = s.bids.fold(0, math.max);
        return [
          for (var b = 0; b < 3; b++)
            if (b == 0 || b > top) SkatAction.bid(by, b),
        ];
      case 'trump':
        return [for (var t = 0; t <= skatGrand; t++) SkatAction.trump(by, t)];
      case 'discard':
        final hand = s.hands[s.turn];
        return [
          for (var i = 0; i < hand.length; i++)
            for (var j = i + 1; j < hand.length; j++) SkatAction.discard(by, [hand[i], hand[j]]),
        ];
      case 'score':
        return const [SkatAction.next()];
    }
    return [for (final c in legalCards(s)) SkatAction.play(by, c)];
  }

  @override
  SkatState apply(SkatState s, SkatAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    if (!legalActions(s).contains(a)) throw IllegalAction(id, a);
    switch (a.op) {
      case 'bid':
        return _bid(s, a.value);
      case 'trump':
        return s.copyWith(trump: a.value, phase: 'discard');
      case 'discard':
        return s.copyWith(
          hands: [
            for (var i = 0; i < 3; i++)
              i == s.solo
                  ? [
                      for (final c in s.hands[i])
                        if (!a.cards.contains(c)) c,
                    ]
                  : s.hands[i],
          ],
          skat: [...a.cards],
          points: [_sum(a.cards), 0],
          phase: 'play',
          turn: s.forehand,
          leader: s.forehand,
        );
      case 'next':
        return s.deal >= _c.deals ? s.copyWith(over: true) : _newDeal(s.copyWith(deal: s.deal + 1));
    }
    return _play(s, a.value);
  }

  SkatState _bid(SkatState s, int bid) {
    final bids = [for (var i = 0; i < 3; i++) i == s.turn ? bid : s.bids[i]];
    final next = (s.turn + 1) % 3;
    if (bid < 2 && bids[next] == -1) return s.copyWith(bids: bids, turn: next);
    final top = bids.reduce(math.max);
    final solo = top == 0 ? s.forehand : bids.indexOf(top);
    return s.copyWith(
      bids: bids,
      solo: solo,
      forced: top == 0,
      turn: solo,
      trump: top == 2 ? skatGrand : -1,
      phase: top == 2 ? 'discard' : 'trump',
      hands: [
        for (var i = 0; i < 3; i++) i == solo ? ([...s.hands[i], ...s.skat]..sort()) : s.hands[i],
      ],
      skat: const [],
    );
  }

  SkatState _play(SkatState s, int card) {
    final trick = [...s.trick, card];
    final n = s.copyWith(
      trick: trick,
      hands: [
        for (var i = 0; i < 3; i++)
          i == s.turn
              ? [
                  for (final c in s.hands[i])
                    if (c != card) c,
                ]
              : s.hands[i],
      ],
    );
    if (trick.length < 3) return n.copyWith(turn: (s.turn + 1) % 3);
    final winner = (s.leader + bestOfTrick(trick, s.trump)) % 3;
    final side = winner == s.solo ? 0 : 1;
    final d = n.copyWith(
      trick: const [],
      played: [...s.played, ...trick],
      tricks: s.tricks + 1,
      leader: winner,
      turn: winner,
      points: [for (var i = 0; i < 2; i++) s.points[i] + (i == side ? _sum(trick) : 0)],
      lastTrick: SkatTrick(cards: trick, leader: s.leader, winner: winner),
    );
    if (d.tricks < 10) return d;
    final points = d.points[0];
    final won = points >= 61;
    final schneider = won ? points >= 90 : points <= 30;
    final base = _c.base[s.trump] * (schneider ? 2 : 1);
    final value = won
        ? base
        : s.forced
        ? -base
        : -2 * base;
    return d.copyWith(
      phase: 'score',
      scores: [for (var i = 0; i < 3; i++) s.scores[i] + (i == s.solo ? value : 0)],
      last: SkatLast(solo: s.solo, trump: s.trump, points: points, won: won, schneider: schneider, value: value),
    );
  }

  /// Hand strength for a trump (bidding and the choice of trump).
  int strength(List<int> hand, int trump) {
    var v = 0;
    for (var suit = 0; suit < 4; suit++) {
      final side = [
        for (final c in hand)
          if (suitOf(c) == suit && rankOf(c) != skatJack) c,
      ];
      if (suit == trump) {
        for (final c in side) {
          v += rankOf(c) == skatAce
              ? 9
              : rankOf(c) == skatTen
              ? 8
              : 6;
        }
        continue;
      }
      final ace = side.any((c) => rankOf(c) == skatAce);
      final ten = side.any((c) => rankOf(c) == skatTen);
      if (ace) v += trump == skatGrand ? 12 : 8;
      if (ten) {
        v += ace
            ? (trump == skatGrand ? 9 : 6)
            : side.length > 1
            ? 2
            : 0;
      }
      if (trump != skatGrand) {
        v += side.isEmpty
            ? 5
            : side.length == 1
            ? 2
            : 0;
      } else if (ace && side.length >= 4) {
        v += 5;
      }
    }
    for (final c in hand) {
      if (rankOf(c) == skatJack) v += (trump == skatGrand ? 13 : 8) + suitOf(c);
    }
    return v;
  }

  int _bestSuit(List<int> hand) {
    var t = 0;
    for (var i = 1; i < 4; i++) {
      if (strength(hand, i) > strength(hand, t)) t = i;
    }
    return t;
  }

  /// The bid of a level 5 NPC with this hand, without its rivals' bids (UI hint).
  ({int bid, int suit}) advice(List<int> hand) {
    final suit = _bestSuit(hand);
    final bid = strength(hand, skatGrand) >= _c.bidGrand[4]
        ? 2
        : strength(hand, suit) >= _c.bidSuit[4]
        ? 1
        : 0;
    return (bid: bid, suit: suit);
  }

  /// Cards the seat on turn has not seen yet (other hands, and the discard for the defenders).
  List<int> _unseen(SkatState s) {
    final known = {...s.hands[s.turn], ...s.played, ...s.trick, if (s.turn == s.solo) ...s.skat};
    return [
      for (var c = 0; c < 32; c++)
        if (!known.contains(c)) c,
    ];
  }

  /// No unseen card takes a trick from [c] (side suits also need enough cards left to be followed).
  bool _holds(int c, int trump, List<int> unseen) {
    if (isTrump(c, trump)) return !unseen.any((u) => beats(u, c, trump));
    final suit = [
      for (final u in unseen)
        if (_followOf(u, trump) == suitOf(c)) u,
    ];
    if (suit.any((u) => rankOf(u) > rankOf(c))) return false;
    return suit.length >= 3 || !unseen.any((u) => isTrump(u, trump));
  }

  int _cardValue(SkatState s, int c, int level) {
    final trump = s.trump;
    final pts = pointsOf(c);
    final power = powerOf(c, trump);
    final tr = isTrump(c, trump);
    final smart = level >= 3;
    final solo = s.turn == s.solo;
    final unseen = _unseen(s);
    final hand = s.hands[s.turn];
    if (s.trick.isEmpty) {
      if (!smart) return solo ? power : -pts;
      final holds = _holds(c, trump, unseen);
      if (solo) {
        if (tr) {
          final outside = unseen.where((u) => isTrump(u, trump)).length;
          if (outside == 0) return -40;
          if (holds) return 200 + power;
          return hand.where((x) => isTrump(x, trump)).length >= outside ? 60 - pts * 4 + rankOf(c) : -30 - pts * 4;
        }
        return holds ? 100 + pts * 4 : -pts * 4;
      }
      if (tr) return -60 - pts;
      return holds ? 100 + pts * 4 : -pts * 4 + hand.where((x) => !isTrump(x, trump) && suitOf(x) == suitOf(c)).length;
    }
    final w = bestOfTrick(s.trick, trump);
    final top = s.trick[w];
    final win = beats(c, top, trump);
    final cost = tr ? (rankOf(c) == skatJack ? 14 + 2 * suitOf(c) : 8) : 0;
    final tp = _sum(s.trick);
    if (!smart) return win ? 100 + tp * 2 - power : -pts * 2 - cost;
    final friend = !solo && (s.leader + w) % 3 != s.solo;
    final lastSeat = s.trick.length == 2;
    if (friend) {
      final safe = lastSeat || _holds(top, trump, unseen);
      return (safe ? 4 : -4) * pts - cost - (win ? 6 : 0) - rankOf(c);
    }
    if (win) return (tp + pts) * (lastSeat || _holds(c, trump, unseen) ? 4 : 1) - cost - rankOf(c);
    return -(tp + pts) * (lastSeat || solo ? 4 : 2) - cost - rankOf(c);
  }

  /// The decision of the seat on turn.
  SkatAction choose(SkatState s, int level, Prng ai) {
    final by = _byOf(s.turn);
    final hand = s.hands[s.turn];
    final err = ai.nextInt(100) < _c.aiErrorPct[level - 1];
    switch (s.phase) {
      case 'bid':
        final top = s.bids.fold(0, math.max);
        var bid = 0;
        if (strength(hand, _bestSuit(hand)) >= _c.bidSuit[level - 1]) bid = 1;
        if (strength(hand, skatGrand) >= _c.bidGrand[level - 1]) bid = 2;
        return SkatAction.bid(by, bid > top ? bid : 0);
      case 'trump':
        return SkatAction.trump(
          by,
          strength(hand, skatGrand) >= _c.bidGrand[level - 1] + 12 ? skatGrand : _bestSuit(hand),
        );
      case 'discard':
        return SkatAction.discard(by, _discard(hand, s.trump));
    }
    final legal = legalCards(s);
    if (err) return SkatAction.play(by, legal[ai.nextInt(legal.length)]);
    var card = legal[0];
    var bv = _cardValue(s, card, level);
    for (final c in legal.skip(1)) {
      final v = _cardValue(s, c, level);
      if (v > bv) {
        card = c;
        bv = v;
      }
    }
    return SkatAction.play(by, card);
  }

  /// Two cards away, one after the other: points and short suits first, never trumps or aces if it can.
  List<int> _discard(List<int> hand, int trump) {
    final out = <int>[];
    var rest = [...hand];
    for (var k = 0; k < 2; k++) {
      int value(int c) {
        if (isTrump(c, trump)) return -200 - powerOf(c, trump);
        if (rankOf(c) == skatAce) return -100;
        final n = rest.where((x) => !isTrump(x, trump) && suitOf(x) == suitOf(c)).length;
        final ace = rest.any((x) => suitOf(x) == suitOf(c) && rankOf(x) == skatAce);
        return pointsOf(c) * 2 + (n <= 2 - k && !ace ? 15 : 0) - n * 2 - (ace && rankOf(c) == skatTen ? 30 : 0);
      }

      var pick = rest[0];
      for (final c in rest.skip(1)) {
        if (value(c) > value(pick)) pick = c;
      }
      out.add(pick);
      rest = [
        for (final c in rest)
          if (c != pick) c,
      ];
    }
    return out..sort();
  }

  @override
  SkatAction aiAction(SkatState s, int level, Prng ai) {
    if (s.over || actor(s) == 0) throw IllegalAction(id, 'ai');
    return choose(s, level, ai);
  }

  @override
  SkatResult? result(SkatState s) {
    if (!s.over) return null;
    final d = s.scores[0] - math.max(s.scores[1], s.scores[2]);
    final m = _c.starMargins;
    return SkatResult(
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
      score: math.max(0, s.scores[0]),
      scores: [...s.scores],
    );
  }

  @override
  SkatAction actionFromJson(Map<String, Object?> json) => SkatAction.fromJson(json);

  @override
  Map<String, Object?> stateToJson(SkatState state) => state.toJson();

  @override
  Map<String, Object?> resultToJson(SkatResult result) => result.toJson();
}

import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/truco.md, version 1. Pure Dart: no Flutter imports here.
class TrucoConfig {
  const TrucoConfig({
    required this.target,
    required this.aiErrorPct,
    required this.aiSamples,
    required this.aiBluffPct,
    required this.callPct,
    required this.acceptPct,
    required this.raisePct,
    required this.envidoCall,
    required this.envidoAccept,
    required this.starMargins,
  });

  factory TrucoConfig.fromTuning(TuningMinigamesTruco t) => TrucoConfig(
    target: t.target,
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    aiSamples: List.unmodifiable(t.aiSamples),
    aiBluffPct: List.unmodifiable(t.aiBluffPct),
    callPct: t.callPct,
    acceptPct: t.acceptPct,
    raisePct: t.raisePct,
    envidoCall: List.unmodifiable(t.envidoCall),
    envidoAccept: List.unmodifiable(t.envidoAccept),
    starMargins: List.unmodifiable(t.starMargins),
  );

  factory TrucoConfig.fromJson(Map<String, Object?> j) {
    List<int> ints(String k) => List.unmodifiable((j[k] as List).cast<int>());
    return TrucoConfig(
      target: j['target'] as int,
      aiErrorPct: ints('aiErrorPct'),
      aiSamples: ints('aiSamples'),
      aiBluffPct: ints('aiBluffPct'),
      callPct: j['callPct'] as int,
      acceptPct: j['acceptPct'] as int,
      raisePct: j['raisePct'] as int,
      envidoCall: ints('envidoCall'),
      envidoAccept: ints('envidoAccept'),
      starMargins: ints('starMargins'),
    );
  }

  final int target, callPct, acceptPct, raisePct;
  final List<int> aiErrorPct, aiSamples, aiBluffPct, envidoCall, envidoAccept, starMargins;
}

/// Card 0–39: suit = c div 10 (swords, clubs, coins, cups), number = 1–7, 10, 11, 12.
int suitOf(int c) => c ~/ 10;
int numberOf(int c) => c % 10 < 7 ? c % 10 + 1 : c % 10 + 3;
const trucoSwords = 0;
const trucoClubs = 1;
const trucoCoins = 2;
const trucoCups = 3;
const _plain = {3: 10, 2: 9, 1: 8, 12: 7, 11: 6, 10: 5, 7: 4, 6: 3, 5: 2, 4: 1};

/// Truco strength 1–14: the ace of swords, the ace of clubs, the 7 of swords, the 7 of coins,
/// then 3, 2, 1, 12 … 4.
int strengthOf(int c) => switch ((numberOf(c), suitOf(c))) {
  (1, trucoSwords) => 14,
  (1, trucoClubs) => 13,
  (7, trucoSwords) => 12,
  (7, trucoCoins) => 11,
  (final n, _) => _plain[n]!,
};

int _envidoValue(int c) => numberOf(c) >= 10 ? 0 : numberOf(c);

/// Envido count of three cards: 20 + the two best of one suit, else the best single card.
int envidoOf(List<int> cards) {
  var v = 0;
  for (var i = 0; i < cards.length; i++) {
    v = math.max(v, _envidoValue(cards[i]));
    for (var j = i + 1; j < cards.length; j++) {
      if (suitOf(cards[i]) == suitOf(cards[j])) v = math.max(v, 20 + _envidoValue(cards[i]) + _envidoValue(cards[j]));
    }
  }
  return v;
}

const _calls = ['envido', 'real', 'falta'];
String _byOf(int side) => side == 0 ? 'player' : 'ai';

/// Winner of the hand from its tricks (−1 = tie), or −2 while it goes on.
int handWinner(List<int> tricks, int mano) {
  if (tricks.length < 2) return -2;
  final a = tricks[0], b = tricks[1];
  final c = tricks.length > 2 ? tricks[2] : null;
  if (a == -1) {
    if (b != -1) return b;
    return c == null
        ? -2
        : c == -1
        ? mano
        : c;
  }
  if (b == a || b == -1) return a;
  return c == null
      ? -2
      : c == -1
      ? a
      : c;
}

/// The truco stake: [value] in play, [owner] who may raise (−1 both), [ask] an unanswered raise (0 none).
class TrucoBet {
  const TrucoBet({required this.value, required this.owner, required this.ask, required this.by});

  static const none = TrucoBet(value: 1, owner: -1, ask: 0, by: -1);

  final int value, owner, ask, by;

  Map<String, Object?> toJson() => {'value': value, 'owner': owner, 'ask': ask, 'by': by};
}

/// The envido of the hand: the calls so far, who called last, and how it ended.
class TrucoEnvido {
  const TrucoEnvido({
    required this.calls,
    required this.by,
    required this.ask,
    required this.winner,
    required this.points,
    required this.counts,
  });

  static const none = TrucoEnvido(calls: [], by: -1, ask: false, winner: -1, points: 0, counts: [-1, -1]);

  final List<String> calls;
  final int by, winner, points;
  final bool ask;

  /// Both envido counts once they were compared, else [−1, −1].
  final List<int> counts;

  Map<String, Object?> toJson() => {
    'calls': [...calls],
    'by': by,
    'ask': ask,
    'winner': winner,
    'points': points,
    'counts': [...counts],
  };
}

class TrucoLast {
  const TrucoLast({required this.how, required this.winner, required this.points});

  final String how;
  final int winner, points;

  Map<String, Object?> toJson() => {'how': how, 'winner': winner, 'points': points};
}

class TrucoState {
  const TrucoState({
    required this.hands,
    required this.table,
    required this.mano,
    required this.lead,
    required this.turn,
    required this.tricks,
    required this.truco,
    required this.envido,
    required this.said,
    required this.phase,
    required this.scores,
    required this.deal,
    required this.last,
    required this.over,
    required this.rng,
  });

  final List<List<int>> hands, table;
  final int mano, lead, turn;

  /// Winner of each finished trick: 0, 1, or −1 for a tie (parda).
  final List<int> tricks;
  final TrucoBet truco;
  final TrucoEnvido envido;

  /// Last words of each side (UI bubbles): a call, "quiero", "no", or "".
  final List<String> said;
  final String phase;
  final List<int> scores;
  final int deal;
  final TrucoLast last;
  final bool over;
  final int rng;

  TrucoState copyWith({
    List<List<int>>? hands,
    List<List<int>>? table,
    int? mano,
    int? lead,
    int? turn,
    List<int>? tricks,
    TrucoBet? truco,
    TrucoEnvido? envido,
    List<String>? said,
    String? phase,
    List<int>? scores,
    int? deal,
    TrucoLast? last,
    bool? over,
    int? rng,
  }) => TrucoState(
    hands: hands ?? this.hands,
    table: table ?? this.table,
    mano: mano ?? this.mano,
    lead: lead ?? this.lead,
    turn: turn ?? this.turn,
    tricks: tricks ?? this.tricks,
    truco: truco ?? this.truco,
    envido: envido ?? this.envido,
    said: said ?? this.said,
    phase: phase ?? this.phase,
    scores: scores ?? this.scores,
    deal: deal ?? this.deal,
    last: last ?? this.last,
    over: over ?? this.over,
    rng: rng ?? this.rng,
  );

  Map<String, Object?> toJson() => {
    'hands': [
      for (final h in hands) [...h],
    ],
    'table': [
      for (final t in table) [...t],
    ],
    'mano': mano,
    'lead': lead,
    'turn': turn,
    'tricks': [...tricks],
    'truco': truco.toJson(),
    'envido': envido.toJson(),
    'said': [...said],
    'phase': phase,
    'scores': [...scores],
    'deal': deal,
    'last': last.toJson(),
    'over': over,
    'rng': rng,
  };
}

/// {by, op: play, card}, {by, op: truco|envido|real|falta|accept|decline}, {by: player, op: next}
/// or {by: timeout}.
class TrucoAction {
  const TrucoAction(this.by, this.op) : card = -1;
  const TrucoAction.play(this.by, this.card) : op = 'play';
  const TrucoAction.next() : by = 'player', op = 'next', card = -1;
  const TrucoAction.timeout() : by = 'timeout', op = '', card = -1;

  factory TrucoAction.fromJson(Map<String, Object?> j) => j['by'] == 'timeout'
      ? const TrucoAction.timeout()
      : j['op'] == 'play'
      ? TrucoAction.play(j['by'] as String, j['card'] as int)
      : TrucoAction(j['by'] as String, j['op'] as String);

  final String by, op;
  final int card;

  Map<String, Object?> toJson() => {'by': by, if (op != '') 'op': op, if (op == 'play') 'card': card};

  @override
  bool operator ==(Object other) => other is TrucoAction && other.by == by && other.op == op && other.card == card;

  @override
  int get hashCode => Object.hash(by, op, card);

  @override
  String toString() => toJson().toString();
}

class TrucoResult {
  const TrucoResult({required this.winner, required this.stars, required this.score, required this.scores});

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

class TrucoRules extends MgRules<TrucoState, TrucoAction, TrucoResult> {
  TrucoConfig? _cfg;

  TrucoConfig get _c => _cfg ?? (throw StateError('truco: init first'));

  @override
  String get id => 'truco';

  @override
  int get specVersion => 1;

  @override
  TrucoState init(Map<String, Object?> config, int seed) => start(TrucoConfig.fromJson(config), seed);

  TrucoState start(TrucoConfig config, int seed) {
    _cfg = config;
    final r = Prng(seed);
    final mano = r.nextInt(2);
    return _newDeal(
      TrucoState(
        hands: const [],
        table: const [],
        mano: mano,
        lead: mano,
        turn: mano,
        tricks: const [],
        truco: TrucoBet.none,
        envido: TrucoEnvido.none,
        said: const ['', ''],
        phase: 'play',
        scores: const [0, 0],
        deal: 1,
        last: const TrucoLast(how: '', winner: -1, points: 0),
        over: false,
        rng: r.state,
      ),
    );
  }

  TrucoState _newDeal(TrucoState s) {
    final r = withRng(s.rng, (p) => p.shuffle([for (var i = 0; i < 40; i++) i]));
    return s.copyWith(
      hands: [r.value.sublist(0, 3)..sort(), r.value.sublist(3, 6)..sort()],
      table: const [[], []],
      lead: s.mano,
      turn: s.mano,
      tricks: const [],
      truco: TrucoBet.none,
      envido: TrucoEnvido.none,
      said: const ['', ''],
      phase: 'play',
      rng: r.rng,
    );
  }

  /// Who decides now: the side on turn; the score sheet waits for the player.
  int actor(TrucoState s) => s.phase == 'score' ? 0 : s.turn;

  /// Whose card comes next (bets aside).
  int _cardTurn(TrucoState s) {
    final a = s.table[0].length, b = s.table[1].length;
    return a == b
        ? s.lead
        : a < b
        ? 0
        : 1;
  }

  bool _envidoOpen(TrucoState s, int side) =>
      s.envido.calls.isEmpty && s.tricks.isEmpty && s.table[side].isEmpty && s.truco.value == 1;

  bool _mayRaise(TrucoState s, int me) => s.truco.value < 4 && (s.truco.owner == -1 || s.truco.owner == me);

  @override
  List<TrucoAction> legalActions(TrucoState s) {
    if (s.over) return const [];
    if (s.phase == 'score') return const [TrucoAction.next()];
    final me = s.turn;
    final by = _byOf(me);
    if (s.envido.ask) {
      final top = _calls.indexOf(s.envido.calls.last);
      return [
        TrucoAction(by, 'accept'),
        TrucoAction(by, 'decline'),
        for (final op in _calls.skip(top + 1)) TrucoAction(by, op),
      ];
    }
    final calls = [
      if (_envidoOpen(s, me))
        for (final op in _calls) TrucoAction(by, op),
    ];
    if (s.truco.ask > 0) {
      return [
        TrucoAction(by, 'accept'),
        TrucoAction(by, 'decline'),
        if (s.truco.ask < 4) TrucoAction(by, 'truco'),
        ...calls,
      ];
    }
    return [
      for (final c in s.hands[me]) TrucoAction.play(by, c),
      if (_mayRaise(s, me)) TrucoAction(by, 'truco'),
      ...calls,
    ];
  }

  /// Points of the envido calls when accepted; `falta` is what the leader still needs.
  int envidoPoints(TrucoState s, List<String> calls) => calls.contains('falta')
      ? _c.target - math.max(s.scores[0], s.scores[1])
      : calls.fold(0, (a, c) => a + (c == 'envido' ? 2 : 3));

  /// What the last caller takes when the envido is refused: the calls before the last one, at least 1.
  int refusedPoints(TrucoState s) {
    final calls = s.envido.calls;
    return calls.length > 1 ? envidoPoints(s, calls.sublist(0, calls.length - 1)) : 1;
  }

  @override
  TrucoState apply(TrucoState s, TrucoAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true);
    if (!legalActions(s).contains(a)) throw IllegalAction(id, a);
    if (a.op == 'next') {
      if (math.max(s.scores[0], s.scores[1]) >= _c.target) return s.copyWith(over: true);
      return _newDeal(s.copyWith(deal: s.deal + 1, mano: 1 - s.mano));
    }
    if (a.op == 'play') return _play(s, a.card);
    final me = s.turn;
    final foe = 1 - me;
    List<String> say(String w) => [for (var i = 0; i < 2; i++) i == me ? w : s.said[i]];
    switch (a.op) {
      case 'envido' || 'real' || 'falta':
        return s.copyWith(
          envido: TrucoEnvido(
            calls: [...s.envido.calls, a.op],
            by: me,
            ask: true,
            winner: s.envido.winner,
            points: s.envido.points,
            counts: s.envido.counts,
          ),
          said: say(a.op),
          turn: foe,
        );
      case 'truco':
        final value = s.truco.ask > 0 ? s.truco.ask : s.truco.value;
        return s.copyWith(
          truco: TrucoBet(value: value, owner: me, ask: value + 1, by: me),
          said: say('truco${value + 1}'),
          turn: foe,
        );
    }
    final yes = a.op == 'accept';
    final said = say(yes ? 'quiero' : 'no');
    if (s.envido.ask) {
      final calls = s.envido.calls;
      final counts = yes
          ? [
              for (var i = 0; i < 2; i++) envidoOf([...s.hands[i], ...s.table[i]]),
            ]
          : const [-1, -1];
      final winner = !yes
          ? foe
          : counts[0] == counts[1]
          ? s.mano
          : counts[0] > counts[1]
          ? 0
          : 1;
      final points = yes ? envidoPoints(s, calls) : refusedPoints(s);
      final n = s.copyWith(
        said: said,
        envido: TrucoEnvido(calls: calls, by: s.envido.by, ask: false, winner: winner, points: points, counts: counts),
        scores: [for (var i = 0; i < 2; i++) s.scores[i] + (i == winner ? points : 0)],
      );
      if (n.scores[winner] >= _c.target) {
        return n.copyWith(
          phase: 'score',
          last: TrucoLast(how: 'envido', winner: winner, points: points),
        );
      }
      return n.copyWith(turn: s.truco.ask > 0 ? 1 - s.truco.by : _cardTurn(n));
    }
    if (!yes) {
      return _endHand(
        s.copyWith(
          said: said,
          truco: TrucoBet(value: s.truco.value, owner: s.truco.owner, ask: 0, by: s.truco.by),
        ),
        foe,
        'declined',
      );
    }
    final n = s.copyWith(
      said: said,
      truco: TrucoBet(value: s.truco.ask, owner: me, ask: 0, by: s.truco.by),
    );
    return n.copyWith(turn: _cardTurn(n));
  }

  TrucoState _play(TrucoState s, int card) {
    final me = s.turn;
    final n = s.copyWith(
      hands: [
        for (var i = 0; i < 2; i++)
          i == me
              ? [
                  for (final c in s.hands[i])
                    if (c != card) c,
                ]
              : s.hands[i],
      ],
      table: [
        for (var i = 0; i < 2; i++) i == me ? [...s.table[i], card] : s.table[i],
      ],
      said: [for (var i = 0; i < 2; i++) i == me ? '' : s.said[i]],
    );
    final k = n.tricks.length;
    if (n.table[0].length == k || n.table[1].length == k) return n.copyWith(turn: 1 - me);
    final w = _trickWinner(n.table[0][k], n.table[1][k]);
    final lead = w < 0 ? s.mano : w;
    final t = n.copyWith(tricks: [...s.tricks, w], lead: lead, turn: lead);
    final winner = handWinner(t.tricks, t.mano);
    return winner == -2 ? t : _endHand(t, winner, 'tricks');
  }

  static int _trickWinner(int a, int b) {
    final d = strengthOf(a) - strengthOf(b);
    return d > 0
        ? 0
        : d < 0
        ? 1
        : -1;
  }

  TrucoState _endHand(TrucoState s, int winner, String how) {
    final points = s.truco.value;
    return s.copyWith(
      phase: 'score',
      scores: [for (var i = 0; i < 2; i++) s.scores[i] + (i == winner ? points : 0)],
      last: TrucoLast(how: how, winner: winner, points: points),
    );
  }

  /// Plays the hand out with open cards: answer with the cheapest winning card, else the lowest;
  /// lead the highest.
  int _playout(List<List<int>> hands, TrucoState s, int turn, int first) {
    final h = [
      for (final x in hands) [...x],
    ];
    final t = [
      for (final x in s.table) [...x],
    ];
    final tr = [...s.tricks];
    var side = turn;
    var card = first;
    while (true) {
      if (card < 0) {
        final foe = t[1 - side];
        final own = h[side];
        card = own[0];
        if (foe.length > tr.length) {
          final x = strengthOf(foe.last);
          int key(int c) {
            final v = strengthOf(c);
            return (v > x
                    ? 0
                    : v == x
                    ? 20
                    : 40) +
                v;
          }

          for (final c in own) {
            if (key(c) < key(card)) card = c;
          }
        } else {
          for (final c in own) {
            if (strengthOf(c) > strengthOf(card)) card = c;
          }
        }
      }
      h[side].remove(card);
      t[side].add(card);
      card = -1;
      final k = tr.length;
      if (t[0].length == k || t[1].length == k) {
        side = 1 - side;
        continue;
      }
      final w = _trickWinner(t[0][k], t[1][k]);
      tr.add(w);
      final won = handWinner(tr, s.mano);
      if (won != -2) return won;
      side = w < 0 ? s.mano : w;
    }
  }

  /// Win chance of the hand in % and the best card, from sampled opponent hands (it never looks at
  /// the real one).
  ({int pct, int card}) chance(TrucoState s, int me, int level, Prng ai) {
    final foe = 1 - me;
    final known = {...s.hands[me], ...s.table[0], ...s.table[1]};
    final unseen = [
      for (var c = 0; c < 40; c++)
        if (!known.contains(c)) c,
    ];
    final k = s.hands[foe].length;
    final samples = k == 0 ? 1 : _c.aiSamples[level - 1];
    final turn = _cardTurn(s);
    final cards = turn == me ? s.hands[me] : const [-1];
    final wins = List.filled(cards.length, 0);
    for (var n = 0; n < samples; n++) {
      for (var i = 0; i < k; i++) {
        final j = i + ai.nextInt(unseen.length - i);
        final x = unseen[i];
        unseen[i] = unseen[j];
        unseen[j] = x;
      }
      final hands = [for (var i = 0; i < 2; i++) i == me ? s.hands[me] : unseen.sublist(0, k)];
      for (var i = 0; i < cards.length; i++) {
        if (_playout(hands, s, turn, cards[i]) == me) wins[i]++;
      }
    }
    var b = 0;
    for (var i = 1; i < cards.length; i++) {
      if (wins[i] > wins[b] || (wins[i] == wins[b] && strengthOf(cards[i]) < strengthOf(cards[b]))) b = i;
    }
    return (pct: wins[b] * 100 ~/ samples, card: cards[b]);
  }

  /// The decision of the side on turn.
  TrucoAction choose(TrucoState s, int level, Prng ai) {
    final me = s.turn;
    final by = _byOf(me);
    final foe = 1 - me;
    final err = ai.nextInt(100) < _c.aiErrorPct[level - 1];
    final bluff = ai.nextInt(100) < _c.aiBluffPct[level - 1];
    final count = envidoOf([...s.hands[me], ...s.table[me]]) + (me == s.mano ? 1 : 0);
    final call = _c.envidoCall;
    TrucoAction answer(bool yes) => TrucoAction(by, yes ? 'accept' : 'decline');
    if (s.envido.ask) {
      if (err) return answer(ai.nextInt(2) == 0);
      final top = _calls.indexOf(s.envido.calls.last);
      if (top < 1 && count >= call[1]) return TrucoAction(by, 'real');
      if (top < 2 && count >= call[2]) return TrucoAction(by, 'falta');
      return answer(count >= _c.envidoAccept[top] || s.scores[foe] + refusedPoints(s) >= _c.target);
    }
    if (!err && _envidoOpen(s, me)) {
      if (count >= call[1]) return TrucoAction(by, 'real');
      if (count >= call[0] || bluff) return TrucoAction(by, 'envido');
    }
    final (:pct, :card) = chance(s, me, level, ai);
    if (s.truco.ask > 0) {
      if (err) return answer(ai.nextInt(2) == 0);
      if (s.truco.ask < 4 && pct >= _c.raisePct && s.scores[me] + s.truco.ask < _c.target) {
        return TrucoAction(by, 'truco');
      }
      return answer(pct >= _c.acceptPct || s.scores[foe] + s.truco.value >= _c.target);
    }
    if (err) return TrucoAction.play(by, s.hands[me][ai.nextInt(s.hands[me].length)]);
    final first = s.truco.value == 1;
    if (_mayRaise(s, me) &&
        s.scores[me] + s.truco.value < _c.target &&
        (pct >= (first ? _c.callPct : _c.raisePct) || (bluff && first && s.tricks.isNotEmpty))) {
      return TrucoAction(by, 'truco');
    }
    return TrucoAction.play(by, card);
  }

  @override
  TrucoAction aiAction(TrucoState s, int level, Prng ai) {
    if (s.over || actor(s) == 0) throw IllegalAction(id, 'ai');
    return choose(s, level, ai);
  }

  @override
  TrucoResult? result(TrucoState s) {
    if (!s.over) return null;
    final d = s.scores[0] - s.scores[1];
    final m = _c.starMargins;
    return TrucoResult(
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
  TrucoAction actionFromJson(Map<String, Object?> json) => TrucoAction.fromJson(json);

  @override
  Map<String, Object?> stateToJson(TrucoState state) => state.toJson();

  @override
  Map<String, Object?> resultToJson(TrucoResult result) => result.toJson();
}

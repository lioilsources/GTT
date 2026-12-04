import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/okey.md, version 1: Okey, 106 tiles, the player against three NPCs.
/// Pure Dart: no Flutter imports here.
class OkeyConfig {
  const OkeyConfig({required this.aiErrorPct, required this.aiPlan, required this.takeGain, required this.level});

  factory OkeyConfig.fromTuning(TuningMinigamesOkey t, int level) => OkeyConfig(
    aiErrorPct: List.unmodifiable(t.aiErrorPct),
    aiPlan: List.unmodifiable(t.aiPlan),
    takeGain: t.takeGain,
    level: level,
  );

  factory OkeyConfig.fromJson(Map<String, Object?> j) => OkeyConfig(
    aiErrorPct: List.unmodifiable((j['aiErrorPct'] as List).cast<int>()),
    aiPlan: List.unmodifiable((j['aiPlan'] as List).cast<int>()),
    takeGain: j['takeGain'] as int,
    level: j['level'] as int,
  );

  final List<int> aiErrorPct, aiPlan;
  final int takeGain, level;
}

class OkeyState {
  const OkeyState({
    required this.racks,
    required this.stock,
    required this.piles,
    required this.indicator,
    required this.okey,
    required this.turn,
    required this.phase,
    required this.over,
    required this.winner,
    required this.how,
    required this.rng,
  });

  final List<List<int>> racks;
  final List<int> stock;
  final List<List<int>> piles;
  final int indicator, okey, turn;

  /// "draw" or "discard".
  final String phase;
  final bool over;
  final int winner;

  /// "" while the game runs, then "set", "pairs", "stock" or "timeout".
  final String how;
  final int rng;

  OkeyState copyWith({
    List<List<int>>? racks,
    List<int>? stock,
    List<List<int>>? piles,
    int? okey,
    int? turn,
    String? phase,
    bool? over,
    int? winner,
    String? how,
  }) => OkeyState(
    racks: racks ?? this.racks,
    stock: stock ?? this.stock,
    piles: piles ?? this.piles,
    indicator: indicator,
    okey: okey ?? this.okey,
    turn: turn ?? this.turn,
    phase: phase ?? this.phase,
    over: over ?? this.over,
    winner: winner ?? this.winner,
    how: how ?? this.how,
    rng: rng,
  );

  Map<String, Object?> toJson() => {
    'racks': racks,
    'stock': stock,
    'piles': piles,
    'indicator': indicator,
    'okey': okey,
    'turn': turn,
    'phase': phase,
    'over': over,
    'winner': winner,
    'how': how,
    'rng': rng,
  };
}

/// {by, op: draw|take}, {by, op: discard|finish, tile} or {by: timeout}.
class OkeyAction {
  const OkeyAction(this.by, this.op, [this.tile = -1]);
  const OkeyAction.timeout() : by = 'timeout', op = '', tile = -1;

  final String by, op;
  final int tile;

  bool get hasTile => op == 'discard' || op == 'finish';

  Map<String, Object?> toJson() => by == 'timeout'
      ? {'by': by}
      : hasTile
      ? {'by': by, 'op': op, 'tile': tile}
      : {'by': by, 'op': op};

  @override
  bool operator ==(Object other) => other is OkeyAction && other.by == by && other.op == op && other.tile == tile;

  @override
  int get hashCode => Object.hash(by, op, tile);

  @override
  String toString() => toJson().toString();
}

class OkeyResult {
  const OkeyResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.seat,
    required this.how,
    required this.cover,
  });

  final String winner;
  final int stars, score, seat;
  final String how;
  final int cover;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'seat': seat,
    'how': how,
    'cover': cover,
  };
}

const okeySeats = 4;

/// Tiles 0–103 are kind t mod 52 (two copies each), 104 and 105 the false jokers (kind 52).
const okeyFake = 52;
int okeyKind(int t) => t < 104 ? t % 52 : okeyFake;

/// Colour 0–3 (red, blue, black, yellow) and number 1–13 of a kind 0–51.
int okeyColor(int k) => k ~/ 13;
int okeyNumber(int k) => k % 13 + 1;

/// The okey kind for an indicator tile: the same colour, number + 1, 13 → 1.
int okeyOf(int indicator) {
  final k = okeyKind(indicator);
  return okeyColor(k) * 13 + (k % 13 + 1) % 13;
}

bool okeyIsWild(int t, int okey) => okeyKind(t) == okey;

/// The kind a tile counts as: a false joker is the okey kind, an okey tile is wild (−1).
int okeyEffKind(int t, int okey) {
  final k = okeyKind(t);
  if (k == okeyFake) return okey;
  return k == okey ? -1 : k;
}

/// Kind counts (52) and the number of wild tiles of a set of tiles.
({List<int> cnt, int w}) okeyCounts(List<int> tiles, int okey) {
  final cnt = List<int>.filled(52, 0);
  var w = 0;
  for (final t in tiles) {
    final e = okeyEffKind(t, okey);
    if (e < 0) {
      w++;
    } else {
      cnt[e]++;
    }
  }
  return (cnt: cnt, w: w);
}

/// Most tiles that fit into runs and groups at once (exact search, see the spec).
int okeyCover(List<int> tiles, int okey) {
  final c = okeyCounts(tiles, okey);
  return _search(c.cnt, c.w, tiles.length);
}

int _search(List<int> cnt, int w, int left) {
  var k = 0;
  while (k < 52 && cnt[k] == 0) {
    k++;
  }
  if (k == 52) return 0;
  var best = 0;
  var done = false;
  bool take(int size, int used) {
    final v = size + _search(cnt, w - used, left - size);
    if (v > best) best = v;
    return best == left;
  }

  final c = okeyColor(k), n = k % 13;
  cnt[k]--;
  // Groups: k with other colours of the same number (each colour once) and wilds, 3–4 tiles.
  final others = [
    for (var o = c + 1; o < 4; o++)
      if (cnt[o * 13 + n] > 0) o * 13 + n,
  ];
  for (var mask = 0; mask < 1 << others.length && !done; mask++) {
    final used = [
      for (var i = 0; i < others.length; i++)
        if (mask & (1 << i) != 0) others[i],
    ];
    for (var u = 0; u <= math.min(w, 3 - used.length) && !done; u++) {
      final size = 1 + used.length + u;
      if (size < 3) continue;
      for (final x in used) {
        cnt[x]--;
      }
      done = take(size, u);
      for (final x in used) {
        cnt[x]++;
      }
    }
  }
  // Runs of colour c through k: p wilds below k, then upwards real tiles or wilds, no 13 → 1.
  void ext(int pos, int len, int used) {
    if (done) return;
    if (len >= 3 && take(len, used)) {
      done = true;
      return;
    }
    if (pos > 12) return;
    final kk = c * 13 + pos;
    if (cnt[kk] > 0) {
      cnt[kk]--;
      ext(pos + 1, len + 1, used);
      cnt[kk]++;
    }
    if (used < w) ext(pos + 1, len + 1, used + 1);
  }

  for (var p = 0; p <= math.min(w, n) && !done; p++) {
    ext(n + 1, p + 1, p);
  }
  cnt[k]++;
  if (done) return best;
  // Or k stays outside every meld.
  cnt[k]--;
  final v = _search(cnt, w, left - 1);
  cnt[k]++;
  return math.max(best, v);
}

/// Seven pairs: equal kinds, a wild pairs with anything.
bool okeyPairs(List<int> tiles, int okey) {
  if (tiles.length != 14) return false;
  final c = okeyCounts(tiles, okey);
  final singles = c.cnt.where((x) => x == 1).length;
  return singles <= c.w && (c.w - singles) % 2 == 0;
}

/// How 14 tiles win: "set" (all in melds), "pairs", or "" (they do not).
String okeyWins(List<int> tiles, int okey) {
  if (tiles.length != 14) return '';
  if (okeyCover(tiles, okey) == 14) return 'set';
  return okeyPairs(tiles, okey) ? 'pairs' : '';
}

/// Neighbour links: for each kind held, the held kinds of its colour at ±1, ±2 and of its number.
int okeyLinks(List<int> tiles, int okey) {
  final cnt = okeyCounts(tiles, okey).cnt;
  var sum = 0;
  for (var k = 0; k < 52; k++) {
    if (cnt[k] == 0) continue;
    final c = okeyColor(k), n = k % 13;
    for (final d in const [-2, -1, 1, 2]) {
      if (n + d >= 0 && n + d <= 12 && cnt[c * 13 + n + d] > 0) sum++;
    }
    for (var o = 0; o < 4; o++) {
      if (o != c && cnt[o * 13 + n] > 0) sum++;
    }
  }
  return sum;
}

/// The NPC's value of a rack: 64 per wild, links, and with [plan] 16 per tile in melds.
int okeyRackValue(List<int> tiles, int okey, bool plan) {
  final w = tiles.where((t) => okeyIsWild(t, okey)).length;
  return 64 * w + okeyLinks(tiles, okey) + (plan ? 16 * okeyCover(tiles, okey) : 0);
}

String _byOf(int seat) => seat == 0 ? 'player' : 'ai';
List<int> _without(List<int> tiles, int t) => [
  for (final x in tiles)
    if (x != t) x,
];

class OkeyRules extends MgRules<OkeyState, OkeyAction, OkeyResult> {
  OkeyConfig? _cfg;
  OkeyConfig get _c => _cfg ?? (throw StateError('okey: init first'));

  @override
  String get id => 'okey';

  @override
  int get specVersion => 1;

  @override
  OkeyState init(Map<String, Object?> config, int seed) => start(OkeyConfig.fromJson(config), seed);

  OkeyState start(OkeyConfig config, int seed) {
    _cfg = config;
    final r = Prng(seed);
    final deck = r.shuffle([for (var i = 0; i < 106; i++) i]);
    final starter = r.nextInt(okeySeats);
    var at = deck.length - 1;
    while (okeyKind(deck[at]) == okeyFake) {
      at--;
    }
    final indicator = deck.removeAt(at);
    final racks = [for (var i = 0; i < okeySeats; i++) <int>[]];
    for (var k = 0; k < 57; k++) {
      racks[(starter + k) % okeySeats].add(deck[k]);
    }
    for (final rk in racks) {
      rk.sort();
    }
    return OkeyState(
      racks: racks,
      stock: deck.sublist(57),
      piles: [for (var i = 0; i < okeySeats; i++) const <int>[]],
      indicator: indicator,
      okey: okeyOf(indicator),
      turn: starter,
      phase: 'discard',
      over: false,
      winner: -1,
      how: '',
      rng: r.state,
    );
  }

  /// The seat whose discards the seat to move may take: the previous one.
  int left(OkeyState s) => (s.turn + okeySeats - 1) % okeySeats;

  @override
  List<OkeyAction> legalActions(OkeyState s) {
    if (s.over) return const [];
    final by = _byOf(s.turn);
    if (s.phase == 'draw') {
      return [OkeyAction(by, 'draw'), if (s.piles[left(s)].isNotEmpty) OkeyAction(by, 'take')];
    }
    final rack = s.racks[s.turn];
    return [
      for (final t in rack)
        if (okeyWins(_without(rack, t), s.okey).isNotEmpty) OkeyAction(by, 'finish', t),
      for (final t in rack) OkeyAction(by, 'discard', t),
    ];
  }

  @override
  OkeyState apply(OkeyState s, OkeyAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true, how: 'timeout');
    if (a.by != _byOf(s.turn)) throw IllegalAction(id, a);
    final racks = [for (final rk in s.racks) List<int>.of(rk)];
    final piles = [for (final p in s.piles) List<int>.of(p)];
    final rack = racks[s.turn];
    if (a.op == 'draw' || a.op == 'take') {
      if (s.phase != 'draw') throw IllegalAction(id, a);
      var stock = s.stock;
      if (a.op == 'draw') {
        rack.add(stock.first);
        stock = stock.sublist(1);
      } else {
        final pile = piles[left(s)];
        if (pile.isEmpty) throw IllegalAction(id, a);
        rack.add(pile.removeLast());
      }
      rack.sort();
      return s.copyWith(racks: racks, piles: piles, stock: stock, phase: 'discard');
    }
    if (!a.hasTile || s.phase != 'discard' || !rack.contains(a.tile)) throw IllegalAction(id, a);
    final rest = _without(rack, a.tile);
    racks[s.turn] = rest;
    piles[s.turn].add(a.tile);
    if (a.op == 'finish') {
      final how = okeyWins(rest, s.okey);
      if (how.isEmpty) throw IllegalAction(id, a);
      return s.copyWith(racks: racks, piles: piles, over: true, winner: s.turn, how: how);
    }
    if (s.stock.isEmpty) return s.copyWith(racks: racks, piles: piles, over: true, how: 'stock');
    return s.copyWith(racks: racks, piles: piles, turn: (s.turn + 1) % okeySeats, phase: 'draw');
  }

  @override
  OkeyAction aiAction(OkeyState s, int level, Prng ai) {
    if (s.over) throw IllegalAction(id, {'by': 'ai'});
    final legal = legalActions(s);
    final lv = level.clamp(1, 5);
    if (ai.nextInt(100) < _c.aiErrorPct[lv - 1]) return legal[ai.nextInt(legal.length)];
    final plan = _c.aiPlan[lv - 1] == 1;
    final by = _byOf(s.turn);
    final rack = s.racks[s.turn];
    if (s.phase == 'draw') {
      final pile = s.piles[left(s)];
      if (pile.isEmpty) return OkeyAction(by, 'draw');
      final more = [...rack, pile.last];
      if (more.any((x) => okeyWins(_without(more, x), s.okey).isNotEmpty)) return OkeyAction(by, 'take');
      final base = okeyRackValue(rack, s.okey, plan);
      var best = -1;
      for (final x in rack) {
        best = math.max(best, okeyRackValue(_without(more, x), s.okey, plan));
      }
      return best - base >= _c.takeGain ? OkeyAction(by, 'take') : OkeyAction(by, 'draw');
    }
    for (final l in legal) {
      if (l.op == 'finish') return l;
    }
    var pick = rack.first, best = -1;
    for (final x in rack) {
      final v = okeyRackValue(_without(rack, x), s.okey, plan);
      if (v > best) {
        best = v;
        pick = x;
      }
    }
    return OkeyAction(by, 'discard', pick);
  }

  @override
  OkeyResult? result(OkeyState s) {
    if (!s.over) return null;
    final covers = [for (final rk in s.racks) okeyCover(rk, s.okey)];
    final mine = covers[0];
    final npc = math.max(covers[1], math.max(covers[2], covers[3]));
    String winner;
    int stars;
    if (s.how == 'timeout') {
      winner = mine > npc ? 'player' : 'ai';
      stars = mine > npc ? 1 : 0;
    } else if (s.how == 'stock') {
      winner = 'draw';
      stars = mine >= npc ? 2 : 1;
    } else if (s.winner == 0) {
      winner = 'player';
      stars = 3;
    } else {
      winner = 'ai';
      stars = 0;
    }
    return OkeyResult(winner: winner, stars: stars, score: stars * 100, seat: s.winner, how: s.how, cover: mine);
  }

  @override
  OkeyAction actionFromJson(Map<String, Object?> j) {
    if (j['by'] == 'timeout') return const OkeyAction.timeout();
    final op = j['op'] as String;
    return OkeyAction(j['by'] as String, op, op == 'discard' || op == 'finish' ? j['tile'] as int : -1);
  }

  @override
  Map<String, Object?> stateToJson(OkeyState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(OkeyResult r) => r.toJson();
}

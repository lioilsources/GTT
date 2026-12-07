import 'dart:math' as math;

import 'package:rules_core/rules_core.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/minigames/mahjong.md, version 1: simplified Hong Kong mahjong, 136 tiles, the player against
/// three NPCs. Pure Dart: no Flutter imports here.
class MahjongConfig {
  const MahjongConfig({required this.aiErrorPct, required this.claimGain, required this.bigFan});

  factory MahjongConfig.fromTuning(TuningMinigamesMahjong t) =>
      MahjongConfig(aiErrorPct: List.unmodifiable(t.aiErrorPct), claimGain: t.claimGain, bigFan: t.bigFan);

  factory MahjongConfig.fromJson(Map<String, Object?> j) => MahjongConfig(
    aiErrorPct: List.unmodifiable((j['aiErrorPct'] as List).cast<int>()),
    claimGain: j['claimGain'] as int,
    bigFan: j['bigFan'] as int,
  );

  final List<int> aiErrorPct;
  final int claimGain, bigFan;

  Map<String, Object?> toJson() => {'aiErrorPct': aiErrorPct, 'claimGain': claimGain, 'bigFan': bigFan};
}

/// An exposed (or concealed) set: [type] "chow", "pung", "kong" or "ckong", [tiles] ascending.
class MahjongMeld {
  const MahjongMeld(this.type, this.tiles);

  final String type;
  final List<int> tiles;

  Map<String, Object?> toJson() => {'type': type, 'tiles': tiles};

  @override
  bool operator ==(Object other) =>
      other is MahjongMeld &&
      other.type == type &&
      other.tiles.length == tiles.length &&
      [for (var i = 0; i < tiles.length; i++) other.tiles[i] == tiles[i]].every((x) => x);

  @override
  int get hashCode => Object.hash(type, Object.hashAll(tiles));

  @override
  String toString() => toJson().toString();
}

class MahjongState {
  const MahjongState({
    required this.hands,
    required this.melds,
    required this.wall,
    required this.discards,
    required this.dealer,
    required this.turn,
    required this.phase,
    required this.fresh,
    required this.last,
    required this.from,
    required this.asked,
    required this.over,
    required this.winner,
    required this.how,
    required this.fan,
    required this.rng,
  });

  final List<List<int>> hands;
  final List<List<MahjongMeld>> melds;
  final List<int> wall;
  final List<List<int>> discards;
  final int dealer, turn;

  /// "discard" or "claim".
  final String phase;

  /// The last tile of the seat to move came from the wall (only then may it win self-drawn).
  final bool fresh;

  /// The discard being claimed and its seat, or −1.
  final int last, from;

  /// Seats still deciding on the discard, in asking order.
  final List<int> asked;
  final bool over;
  final int winner;

  /// "" while the game runs, then "self", "discard", "wall" or "timeout".
  final String how;
  final int fan;
  final int rng;

  MahjongState copyWith({
    List<List<int>>? hands,
    List<List<MahjongMeld>>? melds,
    List<int>? wall,
    List<List<int>>? discards,
    int? dealer,
    int? turn,
    String? phase,
    bool? fresh,
    int? last,
    int? from,
    List<int>? asked,
    bool? over,
    int? winner,
    String? how,
    int? fan,
  }) => MahjongState(
    hands: hands ?? this.hands,
    melds: melds ?? this.melds,
    wall: wall ?? this.wall,
    discards: discards ?? this.discards,
    dealer: dealer ?? this.dealer,
    turn: turn ?? this.turn,
    phase: phase ?? this.phase,
    fresh: fresh ?? this.fresh,
    last: last ?? this.last,
    from: from ?? this.from,
    asked: asked ?? this.asked,
    over: over ?? this.over,
    winner: winner ?? this.winner,
    how: how ?? this.how,
    fan: fan ?? this.fan,
    rng: rng,
  );

  Map<String, Object?> toJson() => {
    'hands': hands,
    'melds': [
      for (final m in melds) [for (final x in m) x.toJson()],
    ],
    'wall': wall,
    'discards': discards,
    'dealer': dealer,
    'turn': turn,
    'phase': phase,
    'fresh': fresh,
    'last': last,
    'from': from,
    'asked': asked,
    'over': over,
    'winner': winner,
    'how': how,
    'fan': fan,
    'rng': rng,
  };
}

/// {by, op: win|pung|pass}, {by, op: kong[, tile]}, {by, op: discard, tile}, {by, op: chow, low}
/// or {by: timeout}. A claim-phase kong has no tile (−1).
class MahjongAction {
  const MahjongAction(this.by, this.op, {this.tile = -1, this.low = -1});
  const MahjongAction.timeout() : by = 'timeout', op = '', tile = -1, low = -1;

  final String by, op;
  final int tile, low;

  Map<String, Object?> toJson() => by == 'timeout'
      ? {'by': by}
      : op == 'chow'
      ? {'by': by, 'op': op, 'low': low}
      : tile >= 0
      ? {'by': by, 'op': op, 'tile': tile}
      : {'by': by, 'op': op};

  @override
  bool operator ==(Object other) =>
      other is MahjongAction && other.by == by && other.op == op && other.tile == tile && other.low == low;

  @override
  int get hashCode => Object.hash(by, op, tile, low);

  @override
  String toString() => toJson().toString();
}

class MahjongResult {
  const MahjongResult({
    required this.winner,
    required this.stars,
    required this.score,
    required this.seat,
    required this.how,
    required this.fan,
    required this.shape,
  });

  final String winner;
  final int stars, score, seat;
  final String how;
  final int fan, shape;

  Map<String, Object?> toJson() => {
    'winner': winner,
    'stars': stars,
    'score': score,
    'seat': seat,
    'how': how,
    'fan': fan,
    'shape': shape,
  };
}

const mahjongSeats = 4;
const mahjongKinds = 34;
const mahjongEast = 27;
const mahjongDragons = [31, 32, 33];

/// Kind 0–33 of a tile 0–135 (four copies each).
int mahjongKind(int t) => t ~/ 4;

/// Suit 0–2 (dots, bamboo, characters) of a kind below 27, −1 for honours.
int mahjongSuit(int k) => k < 27 ? k ~/ 9 : -1;

/// Number 1–9 of a suited kind.
int mahjongNumber(int k) => k % 9 + 1;

List<int> mahjongCounts(List<int> tiles) {
  final cnt = List<int>.filled(mahjongKinds, 0);
  for (final t in tiles) {
    cnt[mahjongKind(t)]++;
  }
  return cnt;
}

/// Most tiles that fit into pungs, chows and at most one pair at once (exact search).
int mahjongShape(List<int> tiles) => _shapeSearch(mahjongCounts(tiles), false);

int _shapeSearch(List<int> cnt, bool pair) {
  var k = 0;
  while (k < mahjongKinds && cnt[k] == 0) {
    k++;
  }
  if (k == mahjongKinds) return 0;
  var best = 0;
  if (cnt[k] >= 3) {
    cnt[k] -= 3;
    best = math.max(best, 3 + _shapeSearch(cnt, pair));
    cnt[k] += 3;
  }
  if (k < 27 && k % 9 <= 6 && cnt[k + 1] > 0 && cnt[k + 2] > 0) {
    cnt[k]--;
    cnt[k + 1]--;
    cnt[k + 2]--;
    best = math.max(best, 3 + _shapeSearch(cnt, pair));
    cnt[k]++;
    cnt[k + 1]++;
    cnt[k + 2]++;
  }
  if (!pair && cnt[k] >= 2) {
    cnt[k] -= 2;
    best = math.max(best, 2 + _shapeSearch(cnt, true));
    cnt[k] += 2;
  }
  cnt[k]--;
  best = math.max(best, _shapeSearch(cnt, pair));
  cnt[k]++;
  return best;
}

bool _sevenPairs(List<int> h, int m) {
  if (m != 0 || h.length != 14) return false;
  return mahjongCounts(h).where((x) => x == 2).length == 7;
}

/// True when concealed tiles [h] with [m] melds make four sets and a pair, or seven pairs.
bool mahjongWins(List<int> h, int m) {
  if (h.length != 3 * (4 - m) + 2) return false;
  return mahjongShape(h) == h.length || _sevenPairs(h, m);
}

/// Fan of a winning hand (see the spec table).
int mahjongFan(List<int> h, List<MahjongMeld> melds, int seat, int dealer, bool self) {
  final cnt = mahjongCounts([...h, for (final x in melds) ...x.tiles]);
  var fan = 1;
  if (self) fan++;
  if (melds.every((x) => x.type == 'ckong')) fan++;
  final seven = _sevenPairs(h, melds.length);
  if (seven) {
    fan += 4;
  } else {
    final hc = mahjongCounts(h);
    final allPungs =
        melds.every((x) => x.type != 'chow') &&
        hc.every((x) => x == 0 || x == 2 || x == 3) &&
        hc.where((x) => x == 2).length == 1;
    if (allPungs) fan += 3;
  }
  final suits = <int>{};
  var honours = false;
  for (var k = 0; k < mahjongKinds; k++) {
    if (cnt[k] == 0) continue;
    if (k >= 27) {
      honours = true;
    } else {
      suits.add(mahjongSuit(k));
    }
  }
  if (suits.length == 1) fan += honours ? 3 : 6;
  if (!seven) {
    final seatWind = mahjongEast + (seat - dealer + mahjongSeats) % mahjongSeats;
    for (final k in mahjongDragons) {
      if (cnt[k] >= 3) fan++;
    }
    if (cnt[seatWind] >= 3) fan++;
    if (cnt[mahjongEast] >= 3) fan++;
  }
  return fan;
}

/// Neighbour links: suited kinds at ±1, ±2 of the same suit, +2 for each kind held twice or more.
int mahjongLinks(List<int> h) {
  final cnt = mahjongCounts(h);
  var sum = 0;
  for (var k = 0; k < mahjongKinds; k++) {
    if (cnt[k] == 0) continue;
    if (k < 27) {
      final n = k % 9;
      for (final d in const [-2, -1, 1, 2]) {
        if (n + d >= 0 && n + d <= 8 && cnt[k + d] > 0) sum++;
      }
    }
    if (cnt[k] >= 2) sum += 2;
  }
  return sum;
}

/// The NPC's value of a hand: 16 per tile in sets (melds count 3) plus links.
int mahjongHandValue(List<int> h, int m) => 16 * (mahjongShape(h) + 3 * m) + mahjongLinks(h);

String _byOf(int seat) => seat == 0 ? 'player' : 'ai';

/// [tiles] without the first copy of [t].
List<int> _without(List<int> tiles, int t) {
  final out = List<int>.of(tiles);
  out.remove(t);
  return out;
}

List<int> _sorted(List<int> tiles) => tiles..sort();

/// The [n] lowest tiles of kind [k] in hand [h] (h sorted ascending).
List<int> _lowestOf(List<int> h, int k, int n) => h.where((t) => mahjongKind(t) == k).take(n).toList();

/// Claim options of a seat on a discard, in legal order.
class MahjongOptions {
  MahjongOptions({required this.win});

  final bool win;
  bool kong = false, pung = false;
  final List<int> chows = [];

  int get tier => win
      ? 3
      : kong || pung
      ? 2
      : chows.isNotEmpty
      ? 1
      : 0;
}

class MahjongRules extends MgRules<MahjongState, MahjongAction, MahjongResult> {
  MahjongConfig? _cfg;
  MahjongConfig get _c => _cfg ?? (throw StateError('mahjong: init first'));

  @override
  String get id => 'mahjong';

  @override
  int get specVersion => 1;

  @override
  MahjongState init(Map<String, Object?> config, int seed) => start(MahjongConfig.fromJson(config), seed);

  MahjongState start(MahjongConfig config, int seed) {
    _cfg = config;
    final r = Prng(seed);
    final deck = r.shuffle([for (var i = 0; i < 136; i++) i]);
    final dealer = r.nextInt(mahjongSeats);
    final hands = [for (var i = 0; i < mahjongSeats; i++) <int>[]];
    for (var j = 0; j < 53; j++) {
      hands[(dealer + j) % mahjongSeats].add(deck[j]);
    }
    for (final h in hands) {
      h.sort();
    }
    return MahjongState(
      hands: hands,
      melds: [for (var i = 0; i < mahjongSeats; i++) const <MahjongMeld>[]],
      wall: deck.sublist(53),
      discards: [for (var i = 0; i < mahjongSeats; i++) const <int>[]],
      dealer: dealer,
      turn: dealer,
      phase: 'discard',
      fresh: true,
      last: -1,
      from: -1,
      asked: const [],
      over: false,
      winner: -1,
      how: '',
      fan: 0,
      rng: r.state,
    );
  }

  /// The seat that decides now: `turn` while discarding, `asked[0]` while claiming.
  int actor(MahjongState s) => s.phase == 'claim' ? s.asked.first : s.turn;

  /// Seat wind of [seat] (0 east … 3 north).
  int wind(MahjongState s, int seat) => (seat - s.dealer + mahjongSeats) % mahjongSeats;

  /// Claim options of [seat] on discard [d] from seat [from].
  MahjongOptions options(MahjongState s, int seat, int d, int from) {
    final h = s.hands[seat];
    final k = mahjongKind(d);
    final n = h.where((t) => mahjongKind(t) == k).length;
    final o = MahjongOptions(win: mahjongWins(_sorted([...h, d]), s.melds[seat].length));
    if (s.wall.isEmpty) return o;
    o.kong = n >= 3;
    o.pung = n >= 2;
    if (seat == (from + 1) % mahjongSeats && k < 27) {
      final cnt = mahjongCounts(h);
      for (var low = k - 2; low <= k; low++) {
        if (low < 0 || mahjongSuit(low) != mahjongSuit(k) || low % 9 > 6) continue;
        var ok = true;
        for (var x = low; x < low + 3; x++) {
          if (x != k && cnt[x] == 0) ok = false;
        }
        if (ok) o.chows.add(low);
      }
    }
    return o;
  }

  /// Kong tiles of the seat to move: the lowest tile of a kind held four times, or of a kind with an
  /// exposed pung.
  List<int> _kongTiles(MahjongState s) {
    if (s.wall.isEmpty) return const [];
    final h = s.hands[s.turn];
    final cnt = mahjongCounts(h);
    final out = <int>[];
    for (var k = 0; k < mahjongKinds; k++) {
      final pung = s.melds[s.turn].any((m) => m.type == 'pung' && mahjongKind(m.tiles.first) == k);
      if (cnt[k] == 4 || (pung && cnt[k] >= 1)) out.add(_lowestOf(h, k, 1).first);
    }
    return out..sort();
  }

  @override
  List<MahjongAction> legalActions(MahjongState s) {
    if (s.over) return const [];
    if (s.phase == 'discard') {
      final by = _byOf(s.turn);
      final h = s.hands[s.turn];
      return [
        if (s.fresh && mahjongWins(h, s.melds[s.turn].length)) MahjongAction(by, 'win'),
        for (final tile in _kongTiles(s)) MahjongAction(by, 'kong', tile: tile),
        for (final tile in h) MahjongAction(by, 'discard', tile: tile),
      ];
    }
    final seat = s.asked.first;
    final by = _byOf(seat);
    final o = options(s, seat, s.last, s.from);
    return [
      if (o.win) MahjongAction(by, 'win'),
      if (o.kong) MahjongAction(by, 'kong'),
      if (o.pung) MahjongAction(by, 'pung'),
      for (final low in o.chows) MahjongAction(by, 'chow', low: low),
      MahjongAction(by, 'pass'),
    ];
  }

  /// Draw for the seat after `from`, or end the game when the wall is empty.
  MahjongState _drawNext(MahjongState s) {
    if (s.wall.isEmpty) return s.copyWith(over: true, how: 'wall', asked: const []);
    final turn = (s.from + 1) % mahjongSeats;
    final hands = [for (final h in s.hands) List<int>.of(h)];
    hands[turn] = _sorted([...hands[turn], s.wall.first]);
    return s.copyWith(
      hands: hands,
      wall: s.wall.sublist(1),
      turn: turn,
      phase: 'discard',
      fresh: true,
      last: -1,
      from: -1,
      asked: const [],
    );
  }

  @override
  MahjongState apply(MahjongState s, MahjongAction a) {
    if (s.over) throw IllegalAction(id, a);
    if (a.by == 'timeout') return s.copyWith(over: true, how: 'timeout');
    if (!legalActions(s).contains(a)) throw IllegalAction(id, a);
    final hands = [for (final h in s.hands) List<int>.of(h)];
    final melds = [for (final m in s.melds) List<MahjongMeld>.of(m)];
    final discards = [for (final p in s.discards) List<int>.of(p)];
    if (s.phase == 'discard') {
      final seat = s.turn;
      final h = hands[seat];
      if (a.op == 'win') {
        return s.copyWith(over: true, winner: seat, how: 'self', fan: mahjongFan(h, melds[seat], seat, s.dealer, true));
      }
      final tile = a.tile;
      if (a.op == 'kong') {
        final k = mahjongKind(tile);
        final i = melds[seat].indexWhere((m) => m.type == 'pung' && mahjongKind(m.tiles.first) == k);
        if (i >= 0) {
          melds[seat][i] = MahjongMeld('kong', _sorted([...melds[seat][i].tiles, tile]));
          hands[seat] = _without(h, tile);
        } else {
          melds[seat].add(
            MahjongMeld('ckong', [
              for (final t in h)
                if (mahjongKind(t) == k) t,
            ]),
          );
          hands[seat] = [
            for (final t in h)
              if (mahjongKind(t) != k) t,
          ];
        }
        hands[seat] = _sorted([...hands[seat], s.wall.first]);
        return s.copyWith(hands: hands, melds: melds, wall: s.wall.sublist(1), fresh: true);
      }
      hands[seat] = _without(h, tile);
      discards[seat].add(tile);
      final n = s.copyWith(
        hands: hands,
        discards: discards,
        last: tile,
        from: seat,
        fresh: false,
        phase: 'claim',
        asked: const [],
      );
      final ask = <(int, int, int)>[];
      for (var dist = 1; dist < mahjongSeats; dist++) {
        final p = (seat + dist) % mahjongSeats;
        final tier = options(n, p, tile, seat).tier;
        if (tier > 0) ask.add((tier, dist, p));
      }
      ask.sort((x, y) => x.$1 != y.$1 ? y.$1 - x.$1 : x.$2 - y.$2);
      final asked = [for (final x in ask) x.$3];
      return asked.isNotEmpty ? n.copyWith(asked: asked) : _drawNext(n);
    }
    // Claim phase.
    final seat = s.asked.first;
    final d = s.last;
    final k = mahjongKind(d);
    final h = hands[seat];
    if (a.op == 'pass') {
      final n = s.copyWith(asked: s.asked.sublist(1));
      return n.asked.isNotEmpty ? n : _drawNext(n);
    }
    if (a.op == 'win') {
      final full = _sorted([...h, d]);
      hands[seat] = full;
      return s.copyWith(
        hands: hands,
        asked: const [],
        over: true,
        winner: seat,
        how: 'discard',
        fan: mahjongFan(full, melds[seat], seat, s.dealer, false),
      );
    }
    discards[s.from].removeLast();
    List<int> used;
    String type;
    if (a.op == 'kong') {
      used = _lowestOf(h, k, 3);
      type = 'kong';
    } else if (a.op == 'pung') {
      used = _lowestOf(h, k, 2);
      type = 'pung';
    } else {
      used = [
        for (var x = a.low; x < a.low + 3; x++)
          if (x != k) _lowestOf(h, x, 1).first,
      ];
      type = 'chow';
    }
    var rest = h;
    for (final t in used) {
      rest = _without(rest, t);
    }
    melds[seat].add(MahjongMeld(type, _sorted([...used, d])));
    var wall = s.wall;
    var fresh = false;
    if (type == 'kong') {
      rest = _sorted([...rest, wall.first]);
      wall = wall.sublist(1);
      fresh = true;
    }
    hands[seat] = rest;
    return s.copyWith(
      hands: hands,
      melds: melds,
      discards: discards,
      wall: wall,
      turn: seat,
      phase: 'discard',
      fresh: fresh,
      last: -1,
      from: -1,
      asked: const [],
    );
  }

  /// The best hand value after discarding one tile of [hand].
  int _bestDiscard(List<int> hand, int m) {
    var best = -1;
    for (final x in hand) {
      best = math.max(best, mahjongHandValue(_without(hand, x), m));
    }
    return best;
  }

  @override
  MahjongAction aiAction(MahjongState s, int level, Prng ai) {
    if (s.over) throw IllegalAction(id, {'by': 'ai'});
    final c = _c;
    final legal = legalActions(s);
    final lv = level.clamp(1, 5);
    if (ai.nextInt(100) < c.aiErrorPct[lv - 1]) return legal[ai.nextInt(legal.length)];
    for (final x in legal) {
      if (x.op == 'win') return x;
    }
    final seat = actor(s);
    final by = _byOf(seat);
    final h = s.hands[seat];
    final m = s.melds[seat].length;
    if (s.phase == 'discard') {
      for (final x in legal) {
        if (x.op == 'kong') return x;
      }
      var pick = h.first, best = -1;
      for (final x in h) {
        final v = mahjongHandValue(_without(h, x), m);
        if (v > best) {
          best = v;
          pick = x;
        }
      }
      return MahjongAction(by, 'discard', tile: pick);
    }
    final k = mahjongKind(s.last);
    final base = mahjongHandValue(h, m);
    MahjongAction? choice;
    var gain = -1;
    for (final x in legal) {
      if (x.op == 'pass') continue;
      int v;
      if (x.op == 'kong') {
        v = mahjongHandValue([
          for (final t in h)
            if (mahjongKind(t) != k) t,
        ], m + 1);
      } else if (x.op == 'pung') {
        var rest = h;
        for (final t in _lowestOf(h, k, 2)) {
          rest = _without(rest, t);
        }
        v = _bestDiscard(rest, m + 1);
      } else {
        var rest = h;
        for (var y = x.low; y < x.low + 3; y++) {
          if (y != k) rest = _without(rest, _lowestOf(h, y, 1).first);
        }
        v = _bestDiscard(rest, m + 1);
      }
      if (v > gain) {
        gain = v;
        choice = x;
      }
    }
    if (choice != null && gain - base >= c.claimGain) return choice;
    return MahjongAction(by, 'pass');
  }

  @override
  MahjongResult? result(MahjongState s) {
    if (!s.over) return null;
    final shapes = [for (var i = 0; i < mahjongSeats; i++) mahjongShape(s.hands[i]) + 3 * s.melds[i].length];
    final mine = shapes[0];
    final npc = math.max(shapes[1], math.max(shapes[2], shapes[3]));
    String winner;
    int stars;
    if (s.how == 'timeout') {
      winner = mine > npc ? 'player' : 'ai';
      stars = mine > npc ? 1 : 0;
    } else if (s.how == 'wall') {
      winner = 'draw';
      stars = mine >= npc ? 1 : 0;
    } else if (s.winner == 0) {
      winner = 'player';
      stars = s.fan >= _c.bigFan ? 3 : 2;
    } else {
      winner = 'ai';
      stars = 0;
    }
    final won = s.winner == 0 && (s.how == 'self' || s.how == 'discard');
    return MahjongResult(
      winner: winner,
      stars: stars,
      score: stars * 100 + (won ? s.fan * 10 : 0),
      seat: s.winner,
      how: s.how,
      fan: s.fan,
      shape: mine,
    );
  }

  @override
  MahjongAction actionFromJson(Map<String, Object?> j) {
    if (j['by'] == 'timeout') return const MahjongAction.timeout();
    return MahjongAction(
      j['by'] as String,
      j['op'] as String,
      tile: (j['tile'] as int?) ?? -1,
      low: (j['low'] as int?) ?? -1,
    );
  }

  @override
  Map<String, Object?> stateToJson(MahjongState s) => s.toJson();

  @override
  Map<String, Object?> resultToJson(MahjongResult r) => r.toJson();
}

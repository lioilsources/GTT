/// Race trophies (specs/racecups.md v1): the pure summary over the race parts of every city save
/// (P0, vectors/racecups.json, recorded by W), new trophies, podium photo cards and the
/// record-of-the-day hook. Port of web/src/race/trophies.ts.
library;

const racecupsSpecVersion = 1;

const _counters = ['starts', 'finishes', 'wins', 'podiums', 'fastest', 'held', 'takedowns', 'clean', 'pts'];

int _count(Object? v) => v is int && v > 0 ? v : 0;

/// One city of the summary input: its track ids (races.yaml order) and its save part (or null).
typedef CupsCity = ({String city, List<String> tracks, Map<String, Object?>? race});

class CupsCityRow {
  const CupsCityRow(this.city, this.cups, this.master, this.finishes);
  final String city;

  /// Cup per track in order: 0 none, 1 gold, 2 silver, 3 bronze.
  final List<int> cups;
  final bool master;
  final int finishes;

  Map<String, Object?> toJson() => {'city': city, 'cups': cups, 'master': master, 'finishes': finishes};
}

class CupsSummary {
  const CupsSummary({
    required this.counters,
    required this.gold,
    required this.silver,
    required this.bronze,
    required this.tracks,
    required this.masters,
    required this.tourDone,
    required this.tourOf,
    required this.cities,
    required this.got,
  });

  /// starts, finishes, wins, podiums, fastest, held, takedowns, clean, pts.
  final Map<String, int> counters;
  final int gold, silver, bronze, tracks, masters, tourDone, tourOf;
  final List<CupsCityRow> cities;
  final List<String> got;

  int get starts => counters['starts']!;
  int get wins => counters['wins']!;
  int get podiums => counters['podiums']!;
  int get fastest => counters['fastest']!;
  int get held => counters['held']!;
  int get takedowns => counters['takedowns']!;
  int get clean => counters['clean']!;
  bool get tourGot => tourOf > 0 && tourDone == tourOf;

  Map<String, Object?> toJson() => {
    ...counters,
    'gold': gold,
    'silver': silver,
    'bronze': bronze,
    'tracks': tracks,
    'masters': masters,
    'tour': {'done': tourDone, 'of': tourOf, 'got': tourGot},
    'cities': [for (final c in cities) c.toJson()],
    'got': got,
  };
}

/// The summary query (spec "summary").
CupsSummary cupsSummary(Iterable<String> owned, Iterable<CupsCity> cities) {
  final sum = {for (final k in _counters) k: 0};
  var gold = 0, silver = 0, bronze = 0, tracks = 0, masters = 0, tourOf = 0, tourDone = 0;
  final rows = <CupsCityRow>[];
  final seen = <String>{};
  final cupKeys = <String>[], masterKeys = <String>[];
  final ownedSet = owned.toSet();
  for (final c in cities) {
    if (!seen.add(c.city)) continue;
    final r = c.race ?? const <String, Object?>{};
    for (final k in _counters) {
      sum[k] = sum[k]! + _count(r[k]);
    }
    if (c.tracks.isEmpty) continue;
    final cupMap = r['cups'] is Map ? r['cups'] as Map : const {};
    final cups = [
      for (final t in c.tracks)
        switch (cupMap[t]) {
          final int v when v >= 1 && v <= 3 => v,
          _ => 0,
        },
    ];
    for (var i = 0; i < c.tracks.length; i++) {
      final v = cups[i];
      if (v == 1) gold++;
      if (v == 2) silver++;
      if (v == 3) bronze++;
      if (v > 0) cupKeys.add('cup:${c.tracks[i]}:$v');
    }
    tracks += c.tracks.length;
    final master = cups.every((v) => v == 1);
    if (master) {
      masters++;
      masterKeys.add('master:${c.city}');
    }
    final finishes = _count(r['finishes']);
    if (ownedSet.contains(c.city)) {
      tourOf++;
      if (finishes > 0) tourDone++;
    }
    rows.add(CupsCityRow(c.city, cups, master, finishes));
  }
  final got = [...cupKeys, ...masterKeys];
  if (tourOf > 0 && tourDone == tourOf) got.add('tour');
  if (sum['fastest']! > 0) got.add('fastest');
  if (sum['held']! > 0) got.add('holder');
  if (sum['takedowns']! > 0) got.add('demolition');
  if (sum['clean']! > 0) got.add('clean');
  return CupsSummary(
    counters: sum,
    gold: gold,
    silver: silver,
    bronze: bronze,
    tracks: tracks,
    masters: masters,
    tourDone: tourDone,
    tourOf: tourOf,
    cities: rows,
    got: got,
  );
}

/// vectors/racecups.json replay: one answer per step.
List<Map<String, Object?>> racecupsReplay(Map<String, Object?> c) => [
  for (final s in (c['steps'] as List).cast<Map<String, Object?>>())
    () {
      final a = (s['action'] as Map).cast<String, Object?>();
      if (a['op'] != 'summary') throw ArgumentError('racecups: unknown op ${a['op']}');
      return cupsSummary((a['owned'] as List).cast<String>(), [
        for (final x in (a['cities'] as List).cast<Map<String, Object?>>())
          (
            city: x['city'] as String,
            tracks: (x['tracks'] as List).cast<String>(),
            race: (x['race'] as Map?)?.cast<String, Object?>(),
          ),
      ]).toJson();
    }(),
];

/// Keys of `after.got` that `before.got` lacks, in order (spec "Nové trofeje ve výsledcích").
List<String> newTrophies(CupsSummary before, CupsSummary after) {
  final had = before.got.toSet();
  return [for (final k in after.got) if (!had.contains(k)) k];
}

/// A podium photo (spec "Fotka z pódia"); `cars` are 0xAARRGGBB colours (JSON `#RRGGBB`).
class PodiumCard {
  const PodiumCard({required this.t, required this.city, required this.track, required this.place, required this.cars});
  final int t;
  final String city, track;
  final int place;
  final List<int> cars;

  Map<String, Object?> toJson() => {
    't': t,
    'city': city,
    'track': track,
    'place': place,
    'cars': [for (final c in cars) '#${(c & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}'],
  };

  static int? _color(Object? v) {
    if (v is! String || !v.startsWith('#')) return null;
    final hex = v.substring(1);
    final n = int.tryParse(hex.length >= 6 ? hex.substring(0, 6) : hex, radix: 16);
    return n == null ? null : 0xFF000000 | n;
  }

  static PodiumCard? fromJson(Object? v) {
    if (v is! Map) return null;
    final t = v['t'], city = v['city'], track = v['track'], place = v['place'];
    if (t is! num || city is! String || track is! String || place is! num) return null;
    final cars = v['cars'] is List ? [for (final c in v['cars'] as List) ?_color(c)] : <int>[];
    return PodiumCard(t: t.toInt(), city: city, track: track, place: place.toInt(), cars: cars);
  }
}

/// Cards from stored JSON: unreadable = []; bad entries dropped.
List<PodiumCard> readPodiumCards(Object? v) => v is List ? [for (final x in v) ?PodiumCard.fromJson(x)] : [];

/// The new card first, at most `max` kept.
List<PodiumCard> addPodiumCard(List<PodiumCard> cards, PodiumCard card, int max) =>
    [card, ...cards].take(max < 0 ? 0 : max).toList();

/// The record-of-the-day hook: a later UTC day than the last counted one counts once.
({bool count, int last}) raceHeldDay(int last, int day) => day > last ? (count: true, last: day) : (count: false, last: last);

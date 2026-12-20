import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:coop_core/coop_core.dart' show CoopClient, Name;
import 'package:drive_core/drive_core.dart';
import 'package:feed_hub/feed_hub.dart' show NavTarget;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext, Widget;
import 'package:game_loop/game_loop.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:shared_gen/coop_pb.dart' as cpb;
import 'package:shared_gen/shared_gen.dart';
import 'package:world_engine/world_engine.dart' show gunzip;

import '../cities/city_library.dart' show cityLibrary;
import '../coop/coop_controller.dart' show coopNameText;
import '../coop/coop_social.dart' show RaceInvite;
import '../game/game_settings.dart';
import '../game/metropole_game.dart';
import '../game/pause.dart';
import '../game/scene3d.dart' show Box3;
import '../loop/loop_controller.dart';
import '../phone/phone_controller.dart';
import '../ui/garage_sheet.dart' show shelfSections;
import '../ui/passport.dart' show passportSections;
import 'race_cups.dart';
import 'race_paint.dart';
import 'race_sound.dart';
import 'race_turns.dart';

/// Debug start of client F (the counterpart of W `?race=<id>&derby&racepilot`): a race on the grid
/// right after the city loads, optionally with collisions and the bench autopilot.
const raceDefine = String.fromEnvironment('RACE');
const raceDerbyDefine = bool.fromEnvironment('RACE_DERBY');
const racePilotDefine = bool.fromEnvironment('RACE_PILOT');

/// Debug (two-client checks against a local server): join the room's open race at once, stand on
/// grid slot 1 and print the result order (`RACE_RESULT [...]`).
const raceJoinDefine = bool.fromEnvironment('RACE_JOIN');

/// The offer card of another person's race (specs/raceworld.md v2 "Cizí závod").
typedef RaceOfferCard = ({int race, String title, String body});

/// One row of the results screen.
typedef RaceResultLine = ({String text, bool up});

/// What the results screen shows (spec "Výsledky a odměny").
class RaceResults {
  const RaceResults({
    required this.title,
    required this.rows,
    required this.me,
    required this.names,
    required this.collisions,
    required this.lines,
    required this.podium,
    required this.track,
  });
  final String title, me;
  final List<RaceRow> rows;

  /// Display names by row id.
  final Map<String, String> names;
  final bool collisions;
  final List<RaceResultLine> lines;

  /// Car colours of the first three rows.
  final List<int> podium;

  /// Track index for the rematch.
  final int track;
}

/// Races in client F (specs/raceworld.md v1, M28-R2): tracks from races.pb, announce (Races app,
/// start marker, debug panel, `--dart-define=RACE=<id>`), staging cut, grid, lights, the run with
/// [RaceSession], the computer drivers as ghosts (or derby bodies), HUD state, results, rewards and
/// the save. Alone against the computer through [LocalRaceHost]; with Spolu on protocol 6 through
/// [SpoluRaceHost] (specs/raceworld.md v2 "Závod Spolu"): offers, the pill, joining, derby between
/// people and the end from RaceEnd. Port of web/src/race/index.ts; [RaceHud] draws its state.
class RaceController extends ChangeNotifier {
  RaceController(
    this.game,
    this.phone,
    this.loop, {
    GameSettings? settings,
    List<RaceTrackDef>? tracks,
    this.coop,
  }) : settings = settings ?? gameSettings {
    if (tracks != null) this.tracks = tracks;
    _racePart = loop.savedRace;
    loop.race = () => _racePart;
    loop.worldBusy.add(_busyWorld);
    _prevUpdate = game.afterUpdate;
    _prevWorld = game.paintWorld;
    _prevScreen = game.paintScreen;
    _prevLayer = game.paintLayer;
    _prevBoxes = game.boxes3d;
    _prevInput = game.inputHook;
    _prevSunk = game.drive.onSunk;
    _prevRescue = game.drive.onRescue;
    game
      ..afterUpdate = _afterUpdate
      ..paintWorld = _paintWorld
      ..paintScreen = _paintScreen
      ..paintLayer = _paintLayer
      ..boxes3d = _boxes3d
      ..inputHook = _input;
    // A rescue or a water fall in a race goes back to the track without the tow fee.
    game.drive
      ..onSunk = _sunk
      ..onRescue = _rescued;
    phone.mapLines.add(_mapLines);
    phone.mapPoints.add(_mapPoints);
    phone.mapLabels.add(_mapLabels);
    phone.mapTaps.add(_mapTap);
    phone.homeActions.add(_homeAction);
    // Race trophies (specs/racecups.md): the Passport page after the stamps, cups on the shelf.
    passportSections.insert(0, _passportPage);
    shelfSections.add(_shelf);
    unawaited(_loadOthers());
  }

  Widget? _passportPage(BuildContext context) => racePassportSection(context, this);
  Widget? _shelf(BuildContext context) => raceShelfSection(context, this);

  final MetropoleGame game;
  final PhoneController phone;
  final LoopController loop;
  final GameSettings settings;

  /// Spolu (R4): the client when there is one (switched on); races go through it on protocol 6.
  final CoopClient? Function()? coop;

  /// Debug and two-client checks ([raceJoinDefine]): join the room's open race at once, stand on
  /// grid slot 1 (no staging) and log the result order.
  bool autoJoin = raceJoinDefine;

  /// Tracks of the city (races.pb; empty in an older pack or a city without races).
  List<RaceTrackDef> tracks = const [];

  Tuning get tuning => game.tuning;
  TuningRace get rt => tuning.race;

  /// UI language; the HUD keeps it current.
  String locale = 'en';
  String t(MessageKey k, [Map<String, Object> a = const {}]) => tr(locale, k, a);

  void Function(double)? _prevUpdate;
  void Function(ui.Canvas)? _prevWorld;
  void Function(ui.Canvas, ui.Size)? _prevScreen;
  void Function(ui.Canvas, int)? _prevLayer;
  List<Box3> Function()? _prevBoxes;
  void Function(ControlInput)? _prevInput;
  void Function(int)? _prevSunk;
  void Function(StuckKind)? _prevRescue;
  void Function(double)? _prevWall, _prevRail;

  // ---------- state
  RaceHost? _host;
  RaceSession? session;
  RaceTrackDef? def;

  /// Junctions of a track (specs/raceworld.md v5), found once when it is first raced.
  final Map<String, List<RaceTurn>> _turns = {};
  List<RaceTurn> turnsOf(RaceTrackDef d) => _turns[d.id] ??= raceTurns(d.geom, game.city.graph, rt);

  /// The arrow of the HUD; null = hidden (not in the run, finished, off the track).
  ({TurnDir dir, int? dist})? get turn {
    final s = session, d = def, p = s?.proj, me = s?.me;
    if (s == null || d == null || p == null || me == null || s.race.phase != 'run') return null;
    if (s.over || s.offTrack || s.missed || me.ms >= 0 || me.out != '') return null;
    final l = d.geom.length;
    return nextTurn(turnsOf(d), l, p.s, rt.turnShowM, trackLeft(s.race.laps, me.lap, s.next, p.s, l));
  }
  bool collisions = false;

  /// The Races app switch, remembered for the start marker and the rematch.
  bool lastCollisions = false;
  List<String> aiNames = const [];
  String _meId = 'me';
  Map<String, Object?> _racePart = emptySaveRace();
  int _othersPts = 0;
  bool _navOn = false;
  double clock = 0;
  final List<RaceAiPose> ais = [];
  RaceBodies? _bodies;
  bool _ownWall = false;

  /// The staging cut card is up (seconds left), or null.
  final cut = ValueNotifier<double?>(null);
  VoidCallback? _afterCut;

  /// The results screen, or null.
  final results = ValueNotifier<RaceResults?>(null);

  /// A short line (`say`) and the status line (wrong way, off track, missed checkpoint).
  final flash = ValueNotifier<String?>(null);
  double _flashS = 0;
  String? status;

  /// The Races app switch (spec "Aplikace Závody", default off, K13).
  void setCollisions(bool v) {
    lastCollisions = v;
    notifyListeners();
  }

  /// The track whose start the car is at (the announce context button), −1 none.
  int markerTrack = -1;

  /// A race is announced and not yet closed (the loop sees a world game).
  bool get active => _host != null;

  /// The race part of the city save (specs/save.md v5).
  Map<String, Object?> get racePart => _racePart;

  /// Licence points over all cities.
  int get licence => _othersPts + raceLicencePts([_racePart]);
  String tierName(int tier) => t(MessageKey.values.firstWhere((k) => k.key == 'raceTier${tier.clamp(0, 4)}'));

  bool _busyWorld() => active;

  String title(RaceTrackDef d) => trackTitle(d.id);

  /// `race_<id>_title`, or the id when there is no text.
  String trackTitle(String id) {
    final key = 'race_${id}_title';
    for (final k in MessageKey.values) {
      if (k.key == key) return t(k);
    }
    return id;
  }

  // ---------- trophies (specs/racecups.md)

  String get cityId => game.city.id;

  /// Race parts of the other cities (loaded saves).
  final Map<String, Map<String, Object?>> _othersRace = {};

  /// Starts in a city (this one from the live part).
  int startsIn(String city) =>
      ((city == cityId ? _racePart : _othersRace[city])?['starts'] as int?) ?? 0;

  String licenceLine() => t(MessageKey.raceLicense, {'tier': tierName(raceTier(rt.license, licence)), 'pts': licence});

  /// The summary over every city; owned = the playable cities (app and installed, specs/cities.md).
  CupsSummary trophySummary() => cupsSummary(
    [for (final c in cityLibrary.playableCities) c.id],
    [
      for (final c in CityId.values)
        (city: c.id, tracks: raceTrackIds[c.id] ?? const [], race: c.id == cityId ? _racePart : _othersRace[c.id]),
    ],
  );

  List<PodiumCard>? _cards;

  /// Podium photos, newest first.
  List<PodiumCard> get podiumCards => _cards ??= readPodiumCards(settings.raceCards);

  void _addPhoto(PodiumCard card) {
    _cards = addPodiumCard(podiumCards, card, rt.podiumPhotosMax);
    settings.raceCards = [for (final c in _cards!) c.toJson()];
  }

  String _trophyName(String k) {
    if (k.startsWith('master:')) {
      final c = k.substring(7);
      return '${t(MessageKey.raceCupMaster)} · ${CityId.byId(c)?.name ?? c}';
    }
    return t(switch (k) {
      'tour' => MessageKey.raceCupGrandTour,
      'fastest' => MessageKey.raceCupFastest,
      'holder' => MessageKey.raceCupHolder,
      'demolition' => MessageKey.raceCupDemolition,
      _ => MessageKey.raceCupClean,
    });
  }

  /// Result lines of the trophies won since `before` (spec "Nové trofeje ve výsledcích").
  List<RaceResultLine> trophyLines(CupsSummary before) => [
    for (final k in newTrophies(before, trophySummary()))
      if (k.startsWith('cup:'))
        (
          text: t(MessageKey.raceTrophyCup, {
            'cup': t(raceCupKey(int.parse(k.split(':')[2]))),
            'track': trackTitle(k.split(':')[1]),
          }),
          up: true,
        )
      else
        (text: t(MessageKey.raceTrophyNew, {'name': _trophyName(k)}), up: true),
  ];

  /// Spolu hook: the player holds the record of UTC `day`; race.held grows once a day.
  void noteDayRecord(int day) {
    final r = raceHeldDay(settings.raceHeld ?? -1, day);
    if (!r.count) return;
    settings.raceHeld = r.last;
    _racePart = {..._racePart, 'held': ((_racePart['held'] as int?) ?? 0) + 1};
    unawaited(loop.save());
  }

  String kindName(RaceTrackDef d) {
    final key = 'raceKind_${d.kind}';
    for (final k in MessageKey.values) {
      if (k.key == key) return t(k);
    }
    return d.kind;
  }

  String nameOf(String id, int ai) => ai < 0
      ? (id == _meId ? t(MessageKey.raceYou) : _humanNames[id] ?? id)
      : (ai < aiNames.length ? aiNames[ai] : id);

  /// Names of the people in a Spolu race (RaceField), by P0 id.
  final Map<String, String> _humanNames = {};

  void _setAiNames(int seed, List<int> ks) {
    final names = raceNames(seed, ks, _count('coopAdj_'), _count('coopNoun_'));
    aiNames = [
      for (final n in names)
        '${t(MessageKey.values.firstWhere((k) => k.key == 'coopAdj_${n.adj}'))} '
            '${t(MessageKey.values.firstWhere((k) => k.key == 'coopNoun_${n.noun}'))}',
    ];
  }

  /// Loads the tracks of the city (races.pb); a missing file = no tracks.
  static Future<List<RaceTrackDef>> loadTracks(MetropoleGame game) async {
    try {
      final races = pb.Races.fromBuffer(gunzip(await game.data.source.read('races.pb')));
      final rt = game.tuning.race;
      final g = game.city.graph;
      double? halfWidth(double x, double y) {
        final hits = g.near(x, y, rt.viaSearchM).where((h) => h.edge.kept).toList()
          ..sort((a, b) => a.dist.compareTo(b.dist));
        return hits.isEmpty ? null : hits.first.edge.width / 2;
      }

      return [
        for (final (i, r) in races.items.indexed)
          raceTrackDef(
            id: r.id,
            kind: r.kind,
            index: i,
            fp: r.fp,
            laps: r.laps,
            lengthDm: r.lengthDm,
            points: r.points,
            layers: r.layers,
            cpsDm: [for (final c in r.checkpoints) c.sDm],
            grid: [for (final s in r.grid) (x: s.x, y: s.y, heading: s.headingRad)],
            staging: r.hasStaging() ? (x: r.staging.x, y: r.staging.y, heading: r.staging.headingRad) : null,
            rt: rt,
            halfWidthAt: halfWidth,
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _loadOthers() async {
    var sum = 0;
    for (final id in CityId.values) {
      if (id.id == game.city.id) continue;
      try {
        final raw = await loop.store.read(id.id);
        if (raw == null) continue;
        final s = normalizeSave(SaveConfig.fromTuning(tuning, id.id, CarId.values.map((c) => c.id)), raw);
        final part = (s['race'] as Map?)?.cast<String, Object?>();
        if (part != null) _othersRace[id.id] = part;
        sum += raceLicencePts([part]);
      } catch (_) {}
    }
    _othersPts = sum;
  }

  /// A short line from a key (toast length), shown at once.
  void toast(MessageKey k) {
    say(t(k), tuning.nav.toastS);
    notifyListeners();
  }

  void say(String text, double s) {
    flash.value = text;
    _flashS = s;
  }

  // ---------- moves of the car

  void _place(RacePose p) {
    final d = game.drive;
    d.spawn(p.x, p.y, p.heading);
    game.police.clearRoadblock();
    game.camera.snap(d.car.x, d.car.y, d.car.heading, tuning);
  }

  NavTarget _startTarget(RaceTrackDef d) {
    final g0 = d.grid.first;
    final hits = game.city.graph.near(g0.x, g0.y, rt.viaSearchM).where((h) => h.edge.kept).toList()
      ..sort((a, b) => a.dist.compareTo(b.dist));
    return NavTarget(
      id: 'race:${d.id}',
      name: t(MessageKey.raceNavStart),
      edge: hits.isEmpty ? 0 : hits.first.edge.index,
      parkX: (g0.x * 10).round(),
      parkY: (g0.y * 10).round(),
    );
  }

  /// The staging cut (spec "Nájezd"): the card for travel.cut_s, the move under it (the race clock
  /// waits: the card pauses the game).
  void _cut(RacePose p, VoidCallback then) {
    game.pauseOverlays.register(GameOverlay.travel);
    cut.value = tuning.travel.cutS;
    _place(p);
    _afterCut = then;
  }

  void _endCut() {
    if (cut.value == null) return;
    cut.value = null;
    game.pauseOverlays.unregister(GameOverlay.travel);
    final f = _afterCut;
    _afterCut = null;
    f?.call();
  }

  // ---------- announce

  MessageKey? busyReason() {
    if (_host != null || _pending != null) return MessageKey.raceBusy;
    if (game.police.wantedLevel > 0) return MessageKey.raceWantedBlock;
    if (loop.busy || loop.inWorldGame) return MessageKey.raceBusy;
    return null;
  }

  /// Announces a race on track [index]; false when it cannot start now. [debug]: straight onto the
  /// front grid slot (no staging).
  bool announce(int index, bool coll, {bool debug = false}) {
    if (index < 0 || index >= tracks.length) return false;
    final d = tracks[index];
    final why = busyReason();
    if (why != null) {
      say(t(why), tuning.nav.toastS);
      notifyListeners();
      return false;
    }
    final room = roomRace();
    if (room != null) {
      // One race per room (spec v2): join the open one instead, or wait for it to end.
      if (room.phase == 'open') return join(room);
      say(t(MessageKey.raceBusy), tuning.nav.toastS);
      notifyListeners();
      return false;
    }
    raceSound.wake();
    closeResults();
    lastCollisions = coll;
    final seed = math.Random().nextInt(0x7FFFFFFF);
    final tier = raceTier(rt.license, licence);
    final c = _spoluClient();
    final RaceHost h = c != null ? _newSpolu(c, d) : LocalRaceHost(raceConfigOf(tuning, d.p0));
    h.announce(track: d.index, laps: d.laps, collisions: coll, fp: d.fp, tier: tier, seed: seed);
    if (h.race.last != 'ok') return false;
    _setAiNames(seed, [
      for (final e in h.race.entries)
        if (e.ai >= 0) e.ai,
    ]);
    _begin(d, h, coll, debug: debug);
    return true;
  }

  /// The race state starts (own announce, or the field of a joined Spolu race names the player).
  /// [slot]: the debug grid slot (no staging) or −1 for the staging and navigation.
  void _begin(RaceTrackDef d, RaceHost h, bool coll, {bool debug = false, int slot = 0}) {
    closeResults();
    offer.value = null;
    def = d;
    collisions = coll;
    _host = h;
    _meId = h.me;
    final rec = (_racePart['records'] as Map?)?[d.id];
    session = RaceSession(d, rt, h, record: rec is Map ? rec['ms'] as int? : null);
    clock = 0;
    game.trafficSwitch.suppressed = true;
    _prevWall = game.drive.onWall;
    _prevRail = game.drive.onRail;
    game.drive
      ..onWall = _wall
      ..onRail = _wall;
    _ownWall = true;
    if (coll) {
      final t2 = tuning.traffic;
      _bodies = RaceBodies(
        game.drive,
        halfLength: t2.carLengthM * tuning.carScale / 2,
        halfWidth: t2.carWidthM * tuning.carScale / 2,
      );
    }
    phone.close();
    phone.cancelNav();
    say(
      '${title(d)} · ${t(MessageKey.raceTrackInfo, {'km': (d.lengthM / 1000).toStringAsFixed(1), 'laps': d.laps})}',
      tuning.nav.toastS,
    );
    if (debug) {
      _place(d.grid[math.min(slot, d.grid.length - 1)]);
      if (racePilotDefine) _startPilot();
      notifyListeners();
      return;
    }
    final ok = phone.navigateTo(_startTarget(d), silent: true);
    final far = !ok || phone.nav.remaining > rt.stageFarM;
    if (far) {
      phone.cancelNav();
      _cut(d.staging, () {
        final s = session;
        if (s != null && !s.over) _navOn = phone.navigateTo(_startTarget(d), silent: true);
      });
    } else {
      _navOn = true;
    }
    notifyListeners();
  }

  static final Map<String, int> _counts = {};
  static int _count(String prefix) =>
      _counts[prefix] ??= MessageKey.values.where((k) => k.key.startsWith(prefix)).length;

  // ---------- Spolu (R4, spec v2 "Závod Spolu")

  /// Keys of the other people's derby bodies (racer index + this).
  static const _peerKey = 1000;
  double _lostAt = -1;
  final Set<int> _ownRaces = {};
  final Map<int, String> _peerIds = {};

  /// Ids of the last results in order (two-client checks: both clients of a Spolu race agree).
  List<String>? lastResult;
  Object? _lastBoard;
  double _boardAskedAt = double.negativeInfinity;

  /// A joined race waiting for the field that names the player.
  ({SpoluRaceHost h, RaceTrackDef d, bool coll})? _pending;
  final Set<int> _offered = {};

  /// The offer card of another person's race, or null; [offerLeft] = seconds it stays.
  final offer = ValueNotifier<RaceOfferCard?>(null);
  double _offerUntil = 0;

  /// The pill of the room's open race (`racePill`), or null.
  String? pill;

  double get _wallMs => DateTime.now().millisecondsSinceEpoch.toDouble();

  CoopClient? _spoluClient() {
    final c = coop?.call();
    return c != null && c.racesOn ? c : null;
  }

  SpoluRaceHost _newSpolu(CoopClient c, RaceTrackDef d) => SpoluRaceHost(
    raceConfigOf(tuning, d.p0),
    _CoopRaceLink(c),
    raceHexId(c.identityId()),
    rt.derby.dmgRateS * 1000,
    rt.derby.hitEchoMs,
  );

  static RaceOpenInfo _openInfo(cpb.RaceOpen v) => RaceOpenInfo(
    race: v.race,
    track: v.track,
    startMs: v.startMs.toInt(),
    from: v.from,
    laps: v.laps,
    collisions: v.collisions,
    fp: v.fp,
    phase: v.phase.value < racePhases.length ? racePhases[v.phase.value] : 'none',
    people: v.people,
  );

  /// The race of the room the player is not in (RaceOpen), or null.
  RaceOpenInfo? roomRace() {
    final c = _spoluClient();
    final v = c?.raceOpen;
    if (c == null || v == null) return null;
    final o = _openInfo(v);
    // Racers get no RaceOpen updates of their own race: a race the player was in is never offered,
    // and an open one past its entry time counts as running.
    if (o.phase == 'none' || o.phase == 'done' || _ownRaces.contains(o.race)) return null;
    if (o.phase == 'open' && c.serverNowMs() >= o.startMs - rt.gatherS * 1000) o.phase = 'gather';
    final h = _host;
    if (h is SpoluRaceHost && h.id == o.race) return null;
    if (_pending?.h.id == o.race) return null;
    return o;
  }

  static String _refuseKey(cpb.RaceRefuseReason r) => switch (r) {
    cpb.RaceRefuseReason.RACE_REFUSE_FULL => 'full',
    cpb.RaceRefuseReason.RACE_REFUSE_PACK => 'pack',
    cpb.RaceRefuseReason.RACE_REFUSE_CLOSED => 'closed',
    _ => 'busy',
  };

  void _refuseToast(String why) => say(
    t(switch (why) {
      'full' => MessageKey.raceFull,
      'pack' => MessageKey.raceUpdateCity,
      _ => MessageKey.raceBusy,
    }),
    tuning.nav.toastS,
  );

  /// Joins the open race of the room (raceGo, the pill, the Races app).
  bool join(RaceOpenInfo o) {
    final c = _spoluClient();
    if (c == null || o.phase != 'open') return false;
    final d = o.track < tracks.length ? tracks[o.track] : null;
    if (d == null || d.fp != o.fp) {
      say(t(MessageKey.raceUpdateCity), tuning.nav.toastS);
      notifyListeners();
      return false;
    }
    final why = busyReason();
    if (why != null) {
      say(t(why), tuning.nav.toastS);
      notifyListeners();
      return false;
    }
    raceSound.wake();
    offer.value = null;
    final h = _newSpolu(c, d);
    h.join(o, raceTier(rt.license, licence));
    _pending = (h: h, d: d, coll: o.collisions);
    notifyListeners();
    return true;
  }

  /// Joins the room's race from the pill or the offer card.
  bool joinRoom() {
    final o = roomRace();
    return o != null && join(o);
  }

  void _recordToast(RaceRecordInfo? r, SpoluRaceHost h) {
    RaceEntry? e;
    for (final x in h.race.entries) {
      if (x.id == h.me && x.ai < 0) e = x;
    }
    if (r == null || e == null || e.ms < 0) return;
    if (r.all case final a? when a.id == h.me && a.ms == e.ms) {
      say(t(MessageKey.raceRecordAll), tuning.nav.toastS * 2);
    } else if (r.day case final dd? when dd.id == h.me && dd.ms == e.ms) {
      say(t(MessageKey.raceRecordDay), tuning.nav.toastS * 2);
    }
  }

  static RaceName? _name(cpb.Name n) => (adj: n.adj, noun: n.noun, num: n.num);
  static RaceBestInfo? _best(cpb.RaceBest b) =>
      RaceBestInfo(id: raceHexId(b.id), name: b.hasName() ? _name(b.name) : null, ms: b.ms, lapMs: b.lapMs);

  void _onRaceMsg(cpb.ServerMsg m, CoopClient c) {
    final h0 = _host;
    final own = h0 is SpoluRaceHost ? h0 : null;
    final targets = [?own, ?_pending?.h];
    SpoluRaceHost? fit(int race) => targets.where((x) => x.id == race || x.id == 0).firstOrNull;
    switch (m.whichBody()) {
      case cpb.ServerMsg_Body.raceOpen:
        final o = _openInfo(m.raceOpen);
        final h = targets.where((x) => x.id == o.race).firstOrNull ?? (own != null && own.id == 0 && o.from == c.slot ? own : null);
        h?.onOpen(o);
        if (h == null && o.phase == 'none' && offer.value?.race == o.race) offer.value = null;
      case cpb.ServerMsg_Body.raceRefuse:
        final h = fit(m.raceRefuse.race);
        if (h == null) break;
        final why = _refuseKey(m.raceRefuse.reason);
        h.onRefuse(m.raceRefuse.race, why);
        _refuseToast(why);
        if (identical(_pending?.h, h)) _pending = null;
      case cpb.ServerMsg_Body.raceField:
        final v = m.raceField;
        final h = fit(v.race);
        if (h == null) break;
        h.onField(
          RaceFieldInfo(
            race: v.race,
            ai: v.ai,
            level: v.level,
            seed: v.seed,
            startMs: v.startMs.toInt(),
            laps: v.laps,
            racers: [
              for (final r in v.racers)
                RaceRacerInfo(
                  id: raceHexId(r.id),
                  slot: r.slot,
                  tier: r.tier,
                  grid: r.grid,
                  name: r.hasName() ? _name(r.name) : null,
                ),
            ],
          ),
        );
        for (final r in h.racers) {
          if (r.name case final n?) _humanNames[r.id] = coopNameText(locale, Name(n.adj, n.noun, n.num));
        }
        if (v.ai > 0) _setAiNames(v.seed, [for (var k = 0; k < v.ai; k++) k]);
        final p = _pending;
        if (p != null && identical(p.h, h) && h.racers.any((r) => r.id == h.me)) {
          _pending = null;
          _begin(p.d, p.h, p.coll, debug: autoJoin, slot: 1);
        }
      case cpb.ServerMsg_Body.raceState:
        if (own != null && own.id != 0 && own.id == m.raceState.race) {
          own.onState([
            for (final r in m.raceState.rows)
              RaceRowInfo(
                i: r.i,
                lap: r.lap,
                cp: r.cp,
                cpMs: r.cpMs,
                ms: r.ms,
                best: r.best,
                out: r.out.value < raceOuts.length ? raceOuts[r.out.value] : '',
                hp: r.hp,
                td: r.td,
                wCps: r.wCps,
                wMs: r.wMs,
              ),
          ]);
        }
      case cpb.ServerMsg_Body.raceHit:
        final x = m.raceHit;
        if (own != null && own.id == x.race) own.onHit(x.k, x.ms, x.dv, x.by);
      case cpb.ServerMsg_Body.raceEnd:
        final x = m.raceEnd;
        if (own == null || own.id != x.race) break;
        final rec = x.hasRecord() ? x.record : null;
        final info = rec == null
            ? null
            : RaceRecordInfo(
                track: rec.track,
                day: rec.hasDay() ? _best(rec.day) : null,
                all: rec.hasAll() ? _best(rec.all) : null,
              );
        own.onEnd(RaceEndInfo(race: x.race, order: [...x.order], record: info, endMs: x.endMs.toInt()));
        _recordToast(info, own);
      default:
        break;
    }
  }

  /// Spolu each frame: messages, lost link, the offer card and the pill.
  void _spoluFrame() {
    final c = coop?.call();
    if (c == null) {
      if (pill != null || offer.value != null) {
        pill = null;
        offer.value = null;
        notifyListeners();
      }
      return;
    }
    if (c.raceIn.isNotEmpty) {
      final ms = List.of(c.raceIn);
      c.raceIn.clear();
      for (final m in ms) {
        _onRaceMsg(m, c);
      }
    }
    final h = _host;
    if (h is SpoluRaceHost && !h.lost) {
      // Link gone for longer than the server's away limit: finish locally (spec "Výpadek spojení").
      if (c.racesOn) {
        _lostAt = -1;
      } else if (_lostAt < 0) {
        _lostAt = _wallMs;
      } else if (_wallMs - _lostAt > rt.awayS * 1000) {
        h.lost = true;
      }
    }
    if (!identical(c.board, _lastBoard)) {
      _lastBoard = c.board;
      notifyListeners();
    }
    final o = session != null || _pending != null ? null : roomRace();
    final left = o == null ? 0 : o.startMs - c.serverNowMs();
    final d = o != null && o.track < tracks.length ? tracks[o.track] : null;
    final p = o != null && o.phase == 'open'
        ? t(MessageKey.racePill, {
            'track': d != null ? title(d) : '${o.track}',
            'time': raceTime(math.max(0, left)).replaceAll(RegExp(r'\.\d$'), ''),
          })
        : null;
    if (p != pill) {
      pill = p;
      notifyListeners();
    }
    if (o != null && o.phase == 'open') {
      final calm = !loop.busy && !loop.inWorldGame && !phone.isOpen && !game.worldPaused;
      if (autoJoin && d != null && !_offered.contains(o.race) && busyReason() == null) {
        _offered.add(o.race);
        join(o);
        return;
      }
      // An invitation card to this track is up (v3): no offer card over it.
      final inv = _invitedTo;
      if (inv != null && inv.track == o.track && _wallMs - inv.at < tuning.coop.inviteShowS * 1000) _offered.add(o.race);
      if (settings.raceOffers && calm && d != null && !_offered.contains(o.race) && left > rt.gatherS * 1000) {
        _offered.add(o.race);
        _offerUntil = _wallMs + math.max(1000, left - rt.gatherS * 1000);
        offer.value = (
          race: o.race,
          title: '${t(MessageKey.raceOfferTitle, {'track': title(d)})}${o.collisions ? ' · ${t(MessageKey.raceCollisions)}' : ''}',
          body: t(MessageKey.raceOfferBody, {
            'km': (d.lengthM / 1000).toStringAsFixed(1),
            'laps': o.laps,
            'time': raceTime(left).replaceAll(RegExp(r'\.\d$'), ''),
          }),
        );
      }
      if (offer.value != null && _wallMs > _offerUntil) offer.value = null;
    } else if (offer.value != null) {
      offer.value = null;
    }
  }

  // ---------- invitations (v3, M28-R5)

  /// INVITE_RACE with a track for the signal wheel (specs/raceworld.md v3 "Pozvánka na závod").
  late final RaceInvite invite = _RaceInvite(this);
  ({int track, double at})? _invitedTo;

  /// The own race of the room while entries are open (announced or joined), its track; else −1.
  int _ownOpenTrack() {
    final p = _pending;
    if (p != null) return p.d.index;
    final h = _host, d = def;
    return h is SpoluRaceHost && h.race.phase == 'open' && d != null ? d.index : -1;
  }

  /// "Jedu" on the offer card.
  void offerGo() {
    offer.value = null;
    joinRoom();
  }

  /// "Teď ne" on the offer card.
  void offerNotNow() => offer.value = null;

  /// The Races app opened: ask for the track records (Board.races), at most every few seconds.
  void appOpened() {
    final c = coop?.call();
    if (c == null || _wallMs - _boardAskedAt < 5000) return;
    _boardAskedAt = _wallMs;
    c.boardGet();
  }

  /// The track record of all time from Board.races (Spolu), as a line, or null.
  String? trackRecord(int track) {
    final races = coop?.call()?.board?.races;
    if (races == null) return null;
    for (final r in races) {
      if (r.track != track || !r.hasAll()) continue;
      final a = r.all;
      return t(MessageKey.raceRecordLine, {
        'time': raceTime(a.ms),
        'name': a.hasName() ? coopNameText(locale, Name(a.name.adj, a.name.noun, a.name.num)) : '',
      });
    }
    return null;
  }

  /// The other racers of a derby as bodies at their last pose, extrapolated a little; a stale pose
  /// is a ghost (no teleport hits). Their own client counts their damage.
  void _peerBodies(RaceBodies b, SpoluRaceHost h, bool solid) {
    final cl = coop?.call();
    if (cl == null) return;
    final car = game.drive.car;
    final ids = {for (final (i, r) in h.racers.indexed) r.id: i};
    for (final p in cl.peers.values) {
      final id = p.idHex, i = ids[id], pose = p.track.latest;
      if (i == null || id == h.me || pose == null) continue;
      final key = _peerKey + i;
      _peerIds[key] = id;
      final age = cl.localMs - p.track.latestAt;
      final ex = age.clamp(0, rt.derby.extrapMs) / 1000;
      final cx = math.cos(pose.heading), cy = math.sin(pose.heading);
      b.set(
        key,
        pose.x + cx * pose.speed * ex,
        pose.y + cy * pose.speed * ex,
        pose.heading,
        cx * pose.speed,
        cy * pose.speed,
        solid: solid && age <= rt.derby.staleMs && pose.layer == car.layer,
      );
    }
  }

  void closeResults() {
    if (results.value == null) return;
    results.value = null;
    game.pauseOverlays.unregister(GameOverlay.result);
  }

  /// Debug (`RACE_PILOT`): the bench autopilot drives the race from the grid slot over all laps.
  void _startPilot() {
    final s = session, d = def;
    if (s == null || d == null) return;
    final g = d.geom, c = game.drive.car;
    final pts = <double>[c.x, c.y];
    for (var x = 0.0; x <= d.laps * g.length + 60; x += 4) {
      final p = g.at(x);
      pts.addAll([p.x, p.y]);
    }
    final pilot = Autopilot(RoutePath(Float64List.fromList(pts), 1), tuning);
    game.drive.beforeStep = (step) {
      final s2 = session;
      if (s2 == null || s2.over || (s2.me?.ms ?? -1) >= 0) {
        game.drive.beforeStep = null;
        return;
      }
      if (s2.hold) return;
      pilot.step(game.drive, game.drive.input, step);
      game.drive.input.boost = true;
    };
  }

  /// Ends the race state: the track opens, bodies go, the HUD hides.
  void _teardown() {
    if (racePilotDefine) game.drive.beforeStep = null;
    final h = _host;
    if (h is SpoluRaceHost && h.id > 0) _ownRaces.add(h.id);
    _host?.close();
    _host = null;
    session = null;
    game.trafficSwitch.suppressed = false;
    if (_ownWall) {
      game.drive
        ..onWall = _prevWall
        ..onRail = _prevRail;
      _ownWall = false;
    }
    game.drive.car.topScale = 1;
    _bodies?.dispose();
    _bodies = null;
    _peerIds.clear();
    ais.clear();
    status = null;
    if (_navOn) phone.cancelNav();
    _navOn = false;
  }

  // ---------- results, rewards, save (spec "Výsledky a odměny")

  void _finish(List<RaceRow> rows) {
    final s = session, d = def;
    if (s == null || d == null) {
      _teardown();
      notifyListeners();
      return;
    }
    // Refused or gone before the field (the toast said why): no results.
    final sh = s.host;
    if (sh is SpoluRaceHost && rows.isEmpty && (sh.refused != null || sh.end == null)) {
      _teardown();
      notifyListeners();
      return;
    }
    final me = s.host.me;
    final lines = <RaceResultLine>[];
    final podium = [for (final r in rows.take(3)) r.id == me ? Tokens.colorRaceMe : Tokens.colorRaceAi];
    if (rows.isNotEmpty) {
      final o = raceOutcome(rows, me, d.id, collisions);
      final trophiesBefore = trophySummary();
      final before = licence;
      final aw = raceAward(rt.points, rt.license, o.place, o.finished, before);
      final r = raceApplyOutcome(_racePart, o, aw.points, rt.derby.cleanMax);
      _racePart = r.race;
      lines.add((text: t(MessageKey.racePoints, {'points': aw.points}), up: false));
      lines.add((text: t(MessageKey.raceLicense, {'tier': tierName(aw.tier), 'pts': aw.pts}), up: false));
      if (aw.up) {
        lines.add((
          text: '${t(MessageKey.raceLicenseUp, {'tier': tierName(aw.tier)})} · ${t(MessageKey.raceLicenseUpBody)}',
          up: true,
        ));
      }
      // Money (economy v6 op race), the day state in the settings file.
      final b = loop.book;
      b.eco = EconomyState(
        cash: b.eco.cash,
        earned: b.eco.earned,
        paid: b.eco.paid,
        last: b.eco.last,
        coop: b.eco.coop,
        race: EconomyRace.read(settings.raceEco),
      );
      final last = b.pay(
        EconomyAction.race(
          place: o.place,
          finished: o.finished,
          solo: !s.host.shared,
          takedowns: o.takedowns,
          day: raceUtcDay(DateTime.now().toUtc().millisecondsSinceEpoch),
        ),
      );
      settings.raceEco = b.eco.race.toJson();
      if (last.amount > 0) lines.add((text: t(MessageKey.raceReward, {'cash': last.amount}), up: false));
      if (r.record) lines.add((text: t(MessageKey.racePersonalBest), up: true));
      // Trophies (specs/racecups.md): new ones and the podium photo.
      lines.addAll(trophyLines(trophiesBefore));
      if (o.finished && o.place <= 3) {
        _addPhoto(
          PodiumCard(
            t: DateTime.now().millisecondsSinceEpoch ~/ 1000,
            city: cityId,
            track: d.id,
            place: o.place,
            cars: podium,
          ),
        );
        lines.add((text: t(MessageKey.racePodiumPhoto), up: false));
      }
      unawaited(loop.save());
    }
    final names = {for (final r in rows) r.id: nameOf(r.id, r.ai)};
    lastResult = [for (final r in rows) r.id];
    if (autoJoin || racePilotDefine) debugPrint('RACE_RESULT ${lastResult!.join(',')}');
    _teardown();
    game.pauseOverlays.register(GameOverlay.result);
    results.value = RaceResults(
      title: title(d),
      rows: rows,
      me: me,
      names: names,
      collisions: collisions,
      lines: lines,
      podium: podium,
      track: d.index,
    );
    notifyListeners();
  }

  /// The results "Odveta" button: the same track with the same collisions.
  void rematch() {
    final r = results.value;
    if (r == null) return;
    closeResults();
    announce(r.track, r.collisions);
  }

  // ---------- events of the session

  void _onEvent(RaceEvent e) {
    final s = session!;
    switch (e) {
      case RacePlace(:final pose, :final why):
        _place(pose);
        if (why == 'cut') say(t(MessageKey.raceOffTrack), tuning.nav.toastS);
      case RaceGrid():
        if (_navOn) phone.cancelNav();
        _navOn = false;
        say(t(MessageKey.raceOnGrid), tuning.nav.toastS);
      case RaceLight():
        raceSound.tone(rt.beepHz, rt.beepMs);
      case RaceGo():
        raceSound.tone(rt.goHz, rt.goMs);
        if (_navOn) phone.cancelNav();
        _navOn = false;
      case RaceCpEvent(:final split, :final vs):
        if (split != null) {
          say(
            t(vs == 'leader' ? MessageKey.raceSplitLeader : MessageKey.raceSplitBest, {'delta': raceGapText(split)}),
            tuning.nav.toastS,
          );
        }
      case RaceLapEvent(:final lap, :final lapMs):
        if (lap < s.race.laps) {
          say(
            '${t(MessageKey.raceLap, {'lap': lap + 1, 'laps': s.race.laps})} · ${raceTime(lapMs)}',
            tuning.nav.toastS,
          );
        }
      case RaceFastest(:final id, :final ms):
        if (s.race.phase == 'run') {
          final en = s.race.entries.where((x) => x.id == id).firstOrNull;
          say(
            t(MessageKey.raceFastestLap, {'name': nameOf(id, en?.ai ?? -1), 'time': raceTime(ms)}),
            tuning.nav.toastS,
          );
        }
      case RaceFinished(:final place):
        say(t(MessageKey.raceFinish, {'place': place}), tuning.nav.toastS * 2);
      case RaceWrecked():
        say(t(MessageKey.raceWrecked), tuning.nav.toastS);
      case RaceTakedown(:final k):
        say(t(MessageKey.raceTakedown, {'name': k < aiNames.length ? aiNames[k] : ''}), tuning.nav.toastS);
      case RaceOver(:final rows):
        _finish(rows);
      case RaceFlag():
        break;
    }
  }

  // ---------- per frame

  void _afterUpdate(double dt) {
    _prevUpdate?.call(dt);
    update(game.worldDt(dt), dt);
  }

  /// One frame: [stepDt] = world dt (0 paused), [dt] = real dt; public for tests.
  void update(double stepDt, double dt) {
    if (_flashS > 0 && (_flashS -= dt) <= 0) flash.value = null;
    _spoluFrame();
    final c0 = cut.value;
    if (c0 != null) {
      final left = c0 - dt;
      if (left <= 0) {
        _endCut();
      } else {
        cut.value = left;
      }
    }
    final s = session;
    final car = game.drive.car;
    if (s == null) {
      // Start marker: the context action near a start line.
      var m = -1;
      if (!loop.busy && !loop.inWorldGame && !phone.isOpen && game.police.wantedLevel == 0 && results.value == null) {
        for (final d in tracks) {
          final s0 = d.cps.first;
          if (raceLayerGroup(car.layer) == raceLayerGroup(s0.layer) &&
              math.sqrt(math.pow(car.x - s0.x, 2) + math.pow(car.y - s0.y, 2)) <= rt.markerM) {
            m = d.index;
            break;
          }
        }
      }
      if (m != markerTrack) {
        markerTrack = m;
        notifyListeners();
      }
      _tickHud(dt);
      return;
    }
    if (markerTrack >= 0) markerTrack = -1;
    if (cut.value == null) {
      // Contacts of the last drive steps (derby bodies).
      for (final h in _bodies?.drain() ?? const <RaceTouch>[]) {
        if (h.k >= _peerKey) {
          final id = _peerIds[h.k];
          if (id != null) s.contactPeer(id, h.dv, h.attacker);
        } else {
          s.contactAi(h.k, h.dv, h.attacker);
        }
      }
      s.step(stepDt * 1000, (x: car.x, y: car.y, heading: car.heading, speed: car.speed, layer: car.layer));
      clock += stepDt;
      for (final e in s.drain()) {
        _onEvent(e);
        if (session == null) return;
      }
    }
    final st = s.race;
    // Derby: slower with damage; bodies of the drivers in the player's layer after the grace.
    game.drive.car.topScale = s.topScale(rt.derby.hp, rt.derby.slowFrom, rt.derby.slowPm);
    ais
      ..clear()
      ..addAll(s.aiPoses());
    final b = _bodies;
    if (b != null) {
      final solid = st.phase == 'run' && s.ms >= rt.derby.graceS * 1000;
      for (final a in ais) {
        final on = solid && !a.hidden && a.layer == car.layer;
        b.set(a.k, a.x, a.y, a.heading, math.cos(a.heading) * a.speed, math.sin(a.heading) * a.speed, solid: on);
      }
      final sh = s.host;
      if (sh is SpoluRaceHost) _peerBodies(b, sh, solid);
    }
    status = s.wrongWay
        ? t(MessageKey.raceWrongWay)
        : s.offTrack
        ? t(MessageKey.raceOffTrack)
        : s.missed
        ? t(MessageKey.raceMissedCp)
        : null;
    _tickHud(dt);
  }

  double _hudS = 0;
  void _tickHud(double dt) {
    if ((_hudS += dt) >= 0.1) {
      _hudS = 0;
      notifyListeners();
    }
  }

  /// The "Zpět na trať" button is shown (in the run, not finished, not out).
  bool get canToTrack {
    final s = session;
    if (s == null || s.over || s.race.phase != 'run') return false;
    final e = s.me;
    return e != null && e.ms < 0 && e.out == '';
  }

  /// Back to the last checkpoint (raceToTrack); false when not racing.
  bool toTrack() => session?.toTrack() ?? false;

  /// A rescue or water fall during a race (no tow fee): the last checkpoint, or the staging point
  /// before the run. False when not racing.
  bool rescue() {
    final s = session, d = def;
    if (s == null || d == null) return false;
    if (s.toTrack('cut')) {
      for (final e in s.drain()) {
        _onEvent(e);
      }
      return true;
    }
    if (s.race.phase == 'run') return true;
    _place(d.staging);
    if (!s.hold) _navOn = phone.navigateTo(_startTarget(d), silent: true);
    return true;
  }

  /// Gives the race up (raceGiveUp, phone home screen and the Races app).
  void giveUp() {
    final s = session;
    if (s == null) return;
    s.giveUp();
    // Before the run the race goes away on the next step: settle it now (also while paused).
    if (!s.over) {
      final c = game.drive.car;
      s.step(0, (x: c.x, y: c.y, heading: c.heading, speed: c.speed, layer: c.layer));
    }
    for (final e in s.drain()) {
      _onEvent(e);
      if (session == null) break;
    }
    notifyListeners();
  }

  void _sunk(int node) {
    if (rescue()) {
      game.camera.snap(game.drive.car.x, game.drive.car.y, game.drive.car.heading, tuning);
      return;
    }
    _prevSunk?.call(node);
  }

  void _rescued(StuckKind kind) {
    _prevRescue?.call(kind);
    rescue();
  }

  void _wall(double intoMps) {
    final dv = (intoMps * 10).round();
    if (dv >= rt.derby.dvMin) session?.contactWall(dv);
  }

  /// Holds the car on the grid and while wrecked: brake to a stop, handbrake.
  void _input(ControlInput input) {
    _prevInput?.call(input);
    if (session?.hold != true) return;
    final fwd = game.drive.car.forwardSpeed;
    input
      ..reset()
      ..brake = fwd > tuning.drive.brakeMinMps ? 1 : 0
      ..handbrake = true;
  }

  // ---------- drawing

  void _paintWorld(ui.Canvas c) {
    _prevWorld?.call(c);
    final s = session, d = def;
    if (s == null || d == null) return;
    final car = game.drive.car;
    final run = s.race.phase == 'run';
    paintTrackLine(c, d, run && s.proj != null ? s.proj!.s : 0, car.layer, rt, ppm: _ppm);
    paintBarriers(c, turnsOf(d), d.geom.length, run && s.proj != null ? s.proj!.s : 0, car.layer, rt);
    paintStart(c, d, s.lightsOn, car.layer, tuning);
    if (run) {
      final nc = d.cps[s.next];
      if (raceLayerGroup(nc.layer) == raceLayerGroup(car.layer)) paintCpBar(c, nc, Tokens.colorRaceCheckpoint);
    }
  }

  double get _ppm => game.viewSize.width <= 0 ? 4 : game.camera.pixelsPerMetre(game.viewSize);

  void _paintLayer(ui.Canvas c, int layer) {
    _prevLayer?.call(c, layer);
    if (ais.isEmpty || game.view3dOn) return;
    final carLayer = game.drive.car.layer;
    for (final a in ais) {
      if (a.hidden || a.layer != layer || (a.layer < 0) != (carLayer < 0)) continue;
      paintAiCar(c, game, a, collisions ? 1 : rt.aiAlpha);
      if (a.wrecked) paintSmoke(c, a.x, a.y, clock);
    }
    final me = session?.me;
    if (me != null && me.out == 'wrecked' && layer == carLayer) {
      paintSmoke(c, game.drive.car.x, game.drive.car.y, clock);
    }
  }

  List<Box3> _boxes3d() => [
    ...?_prevBoxes?.call(),
    for (final a in ais)
      if (!a.hidden) aiBox(game, a, collisions ? 1 : rt.aiAlpha),
  ];

  void _paintScreen(ui.Canvas c, ui.Size size) {
    _prevScreen?.call(c, size);
    final s = session;
    if (s == null) return;
    final car = game.drive.car;
    final st = s.race;
    final f = RaceScreen(c, size, game.camera, tuning);
    if (st.phase == 'run') {
      final nc = def!.cps[s.next];
      if (s.missed) {
        f.pointer(car.x, car.y, nc.x, nc.y, Tokens.colorRaceLightOn);
      } else if (s.offTrack && s.proj != null) {
        f.pointer(car.x, car.y, s.proj!.x, s.proj!.y, Tokens.colorRaceLightOn);
      }
      // Edge arrows to the nearest driver ahead and behind.
      final rows = s.rows, i = rows.indexWhere((r) => r.id == s.host.me);
      for (final j in [i - 1, i + 1]) {
        if (i < 0 || j < 0 || j >= rows.length || rows[j].ai < 0) continue;
        final a = ais.where((x) => x.k == rows[j].ai).firstOrNull;
        if (a != null && !a.hidden) f.arrow(a.x, a.y, Tokens.colorRaceAi);
      }
    }
    f.aiLabels(ais, aiNames, t(MessageKey.raceAiTag), car.x, car.y, car.layer);
  }

  // ---------- phone: map outlines and starts, the home action

  List<({List<double> pts, int color, double widthPx})> _mapLines() => [
    for (final d in tracks)
      (
        pts: [
          for (var i = 0; i <= d.geom.n; i++) ...[d.geom.x[i % d.geom.n], d.geom.y[i % d.geom.n]],
        ],
        color: identical(def, d) ? Tokens.colorRaceLine : Tokens.colorRaceLineFar,
        widthPx: identical(def, d) ? 3.0 : 2.0,
      ),
  ];

  List<({double x, double y, int color})> _mapPoints() => [
    for (final d in tracks) (x: d.cps.first.x, y: d.cps.first.y, color: Tokens.colorRaceLine),
  ];

  List<({double x, double y, String label})> _mapLabels() => [
    for (final d in tracks) (x: d.cps.first.x, y: d.cps.first.y, label: '${t(MessageKey.raceMapStart)} · ${title(d)}'),
  ];

  /// A tap on the Map near a start (race.map_tap_px): quiet navigation to it.
  bool _mapTap(double x, double y, double rWorld, double pxPerM) {
    if (session != null) return false;
    final lim = math.max(rWorld, rt.mapTapPx / math.max(pxPerM, 1e-6));
    for (final d in tracks) {
      final s0 = d.cps.first;
      if (math.sqrt(math.pow(s0.x - x, 2) + math.pow(s0.y - y, 2)) <= lim) {
        phone.close();
        phone.navigateTo(_startTarget(d), silent: false);
        return true;
      }
    }
    return false;
  }

  /// "Vzdát závod" on the phone home screen while a race runs.
  ({MessageKey label, VoidCallback onTap})? _homeAction() => active && !(session?.over ?? true)
      ? (
          label: MessageKey.raceGiveUp,
          onTap: () {
            phone.close();
            giveUp();
          },
        )
      : null;

  /// The debug start (`--dart-define=RACE=<id>`, [raceDerbyDefine]).
  void debugStart() {
    if (raceDefine.isEmpty) return;
    final i = tracks.indexWhere((d) => d.id == raceDefine);
    final n = int.tryParse(raceDefine);
    final idx = i >= 0 ? i : (n ?? -1);
    if (idx >= 0) announce(idx, raceDerbyDefine, debug: true);
  }

  @override
  void dispose() {
    passportSections.remove(_passportPage);
    shelfSections.remove(_shelf);
    if (active) _teardown();
    closeResults();
    if (cut.value != null) game.pauseOverlays.unregister(GameOverlay.travel);
    if (game.afterUpdate == _afterUpdate) game.afterUpdate = _prevUpdate;
    if (game.paintWorld == _paintWorld) game.paintWorld = _prevWorld;
    if (game.paintScreen == _paintScreen) game.paintScreen = _prevScreen;
    if (game.paintLayer == _paintLayer) game.paintLayer = _prevLayer;
    if (game.boxes3d == _boxes3d) game.boxes3d = _prevBoxes;
    if (game.inputHook == _input) game.inputHook = _prevInput;
    if (game.drive.onSunk == _sunk) game.drive.onSunk = _prevSunk;
    if (game.drive.onRescue == _rescued) game.drive.onRescue = _prevRescue;
    phone.mapLines.remove(_mapLines);
    phone.mapPoints.remove(_mapPoints);
    phone.mapLabels.remove(_mapLabels);
    phone.mapTaps.remove(_mapTap);
    phone.homeActions.remove(_homeAction);
    loop.worldBusy.remove(_busyWorld);
    cut.dispose();
    offer.dispose();
    results.dispose();
    flash.dispose();
    super.dispose();
  }
}

class _RaceInvite implements RaceInvite {
  _RaceInvite(this.r);
  final RaceController r;

  @override
  bool on() => r._spoluClient() != null && r.tracks.isNotEmpty;

  @override
  int? pick() {
    final own = r._ownOpenTrack();
    if (own >= 0) return own;
    final o = r.roomRace();
    if (o != null && o.phase == 'open' && o.track < r.tracks.length) return o.track;
    final c = r.game.drive.car;
    RaceTrackDef? best;
    var bd = double.infinity;
    for (final d in r.tracks) {
      final s0 = d.cps.first;
      final dd = math.sqrt(math.pow(s0.x - c.x, 2) + math.pow(s0.y - c.y, 2));
      if (dd < bd) {
        bd = dd;
        best = d;
      }
    }
    return best?.index;
  }

  @override
  String? name(int track) => track >= 0 && track < r.tracks.length ? r.title(r.tracks[track]) : null;

  @override
  bool send(int track) => r._ownOpenTrack() == track || r.announce(track, r.lastCollisions);

  @override
  bool go(int track) {
    final o = r.roomRace();
    if (o != null && o.phase == 'open' && o.track == track) return r.join(o);
    if (r._ownOpenTrack() == track) return true;
    r.toast(MessageKey.raceBusy);
    if (r._host != null || r._pending != null || track < 0 || track >= r.tracks.length) return false;
    return r.phone.navigateTo(r._startTarget(r.tracks[track]), silent: true);
  }

  @override
  void shown(int track) => r._invitedTo = (track: track, at: r._wallMs);
}

/// The race messages of the Spolu host as coop.proto ClientMsg.
class _CoopRaceLink implements RaceLink {
  _CoopRaceLink(this.c);
  final CoopClient c;

  @override
  int serverNowMs() => c.serverNowMs();

  @override
  void send(RaceSend m) {
    c.sendRace(switch (m) {
      RaceSendNew() => cpb.ClientMsg(
        raceNew: cpb.RaceNew(
          track: m.track,
          laps: m.laps,
          collisions: m.collisions,
          fp: m.fp,
          tier: m.tier,
          ncp: m.ncp,
          lenDm: m.lenDm,
        ),
      ),
      RaceSendJoin() => cpb.ClientMsg(raceJoin: cpb.RaceJoin(race: m.race, fp: m.fp, tier: m.tier)),
      RaceSendReady() => cpb.ClientMsg(raceReady: cpb.RaceReady(race: m.race)),
      RaceSendCp() => cpb.ClientMsg(raceCp: cpb.RaceCp(race: m.race, lap: m.lap, cp: m.cp, ms: m.ms)),
      RaceSendLeave() => cpb.ClientMsg(raceLeave: cpb.RaceLeave(race: m.race)),
      RaceSendDmg() => cpb.ClientMsg(raceDmg: cpb.RaceDmg(race: m.race, hp: m.hp)),
      RaceSendHit() => cpb.ClientMsg(raceHit: cpb.RaceHit(race: m.race, k: m.k, ms: m.ms, dv: m.dv, by: m.by)),
    });
  }
}

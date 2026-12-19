import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drive_core/drive_core.dart';
import 'package:feed_hub/feed_hub.dart' show NavTarget;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext, Widget;
import 'package:game_loop/game_loop.dart';
import 'package:shared_gen/citypack_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';
import 'package:world_engine/world_engine.dart' show gunzip;

import '../cities/city_library.dart' show cityLibrary;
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

/// Debug start of client F (the counterpart of W `?race=<id>&derby&racepilot`): a race on the grid
/// right after the city loads, optionally with collisions and the bench autopilot.
const raceDefine = String.fromEnvironment('RACE');
const raceDerbyDefine = bool.fromEnvironment('RACE_DERBY');
const racePilotDefine = bool.fromEnvironment('RACE_PILOT');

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
/// the save. Alone against the computer through [LocalRaceHost]. Port of web/src/race/index.ts;
/// [RaceHud] draws its state.
class RaceController extends ChangeNotifier {
  RaceController(this.game, this.phone, this.loop, {GameSettings? settings, List<RaceTrackDef>? tracks})
    : settings = settings ?? gameSettings {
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

  String nameOf(String id, int ai) =>
      ai < 0 ? (id == _meId ? t(MessageKey.raceYou) : id) : (ai < aiNames.length ? aiNames[ai] : id);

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
    if (_host != null) return MessageKey.raceBusy;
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
    raceSound.wake();
    closeResults();
    def = d;
    collisions = coll;
    lastCollisions = coll;
    final h = LocalRaceHost(raceConfigOf(tuning, d.p0));
    final seed = math.Random().nextInt(0x7FFFFFFF);
    final tier = raceTier(rt.license, licence);
    h.announce(track: d.index, laps: d.laps, collisions: coll, fp: d.fp, tier: tier, seed: seed);
    if (h.race.last != 'ok') return false;
    _host = h;
    _meId = h.me;
    final names = raceNames(
      seed,
      [
        for (final e in h.race.entries)
          if (e.ai >= 0) e.ai,
      ],
      _count('coopAdj_'),
      _count('coopNoun_'),
    );
    aiNames = [
      for (final n in names)
        '${t(MessageKey.values.firstWhere((k) => k.key == 'coopAdj_${n.adj}'))} '
            '${t(MessageKey.values.firstWhere((k) => k.key == 'coopNoun_${n.noun}'))}',
    ];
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
      _place(d.grid.first);
      if (racePilotDefine) _startPilot();
      notifyListeners();
      return true;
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
    return true;
  }

  static final Map<String, int> _counts = {};
  static int _count(String prefix) =>
      _counts[prefix] ??= MessageKey.values.where((k) => k.key.startsWith(prefix)).length;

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
        s.contactAi(h.k, h.dv, h.attacker);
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
    results.dispose();
    flash.dispose();
    super.dispose();
  }
}

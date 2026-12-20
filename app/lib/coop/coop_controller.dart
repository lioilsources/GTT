import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:coop_core/coop_core.dart';
import 'package:drive_core/drive_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:game_loop/game_loop.dart' show CarLook;
import 'package:shared_gen/coop_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';

import '../diag/frame_profile.dart';
import '../diag/perf_switches.dart';
import '../game/metropole_game.dart';
import '../game/scene3d.dart' show Box3;
import '../game/paint/car_painter.dart';
import '../game/paint/relief.dart';
import '../phone/phone_controller.dart';
import 'coop_env.dart';
import 'coop_paint.dart';

/// One drawn peer car of this frame (also traces later, without a ring).
class Ghost {
  Ghost(this.x, this.y, this.heading, this.layer, this.alpha, this.look, this.color, this.party, {this.ring = true});
  final double x, y, heading, alpha;
  final int layer, color;
  final LookIdx look;
  final bool party, ring;
}

/// What a Spolu feature module plugs into the controller (S2–S5 build on this, like W's
/// socialUi/cityUi/duoUi/meetUi).
abstract class CoopModule {
  void update(double nowMs, double dt) {}
  void paintScreen(ui.Canvas c, ui.Size size) {}
  void dispose() {}
}

/// Spolu in client F (specs/coop.md v7 "Klient", M8-S6): the connection after the first frame,
/// peer ghosts with rings, name tags, edge arrows and map dots, traffic and pedestrians treat them
/// as obstacles (C5), the Settings block. Port of web/src/coop/index.ts. Off (no server address in
/// the build, `coop.enabled` false) it does nothing at all: no socket, no fetch, no drawing.
class CoopController extends ChangeNotifier {
  CoopController(this.game, this.phone, {required this.store, this.look, String? server})
    : server = coopServer(server ?? coopServerDefine) {
    allowed = coopAllowed(this.server, ct.enabled);
    if (!allowed) return;
    on = readSwitch(store, coopOnKey);
    final words = nameWordsOf(ct.nameNumMax);
    identity = IdentityStore(store, secureBytes, words);
    lists = DeviceLists(store, ct.partyCodeBytes);
    final c = client = CoopClient(
      CoopClientEnv(
        url: coopWsUrl(this.server),
        tuning: ct,
        city: math.max(0, CityId.values.indexWhere((x) => x.id == game.city.id)),
        identity: identity,
        socket: ioSocket,
        wall: () => DateTime.now().millisecondsSinceEpoch,
        party: () => lists.party(),
        blocked: () => lists.blockedIds(),
      ),
    );
    c.listeners.add(_event);
    _prevUpdate = game.afterUpdate;
    _prevScreen = game.paintScreen;
    game
      ..afterUpdate = _afterUpdate
      ..paintScreen = _paintScreen
      ..paintLayer = _paintLayer
      ..boxes3d = _boxes3d
      ..pedPeers = _pedPeers;
    phone.mapPoints.add(_mapPoints);
    phone.mapLabels.add(mapLabels);
    _life = AppLifecycleListener(
      onResume: () {
        background = false;
        client?.retryNow();
      },
      onPause: () => background = true,
    );
  }

  final MetropoleGame game;
  final PhoneController phone;
  final KeyStore store;

  /// Garage looks of the driven car (paint, wheels, decal indices), null = catalog look.
  final Map<String, int>? Function()? look;
  final String server;
  late final bool allowed;
  bool on = true;
  late final IdentityStore identity;
  late final DeviceLists lists;
  CoopClient? client;
  final List<CoopModule> modules = [];

  /// The app is in the background (notifications, plan 07 kap. 7.4).
  bool background = false;
  final List<Ghost> ghosts = [];
  final Stopwatch _clock = Stopwatch()..start();
  bool _started = false;
  AppLifecycleListener? _life;
  void Function(double)? _prevUpdate;
  void Function(ui.Canvas, ui.Size)? _prevScreen;
  final OwnPose _own = OwnPose();
  String _lastLook = '';

  /// People per city and the city of the day from GET /v1/cities (null = not known).
  Map<String, Object?>? cities;
  double _citiesAt = double.negativeInfinity;

  /// Peers to draw (blocked ones dropped).
  final List<Peer> shown = [];

  /// Name tag rectangles of this frame by slot (taps open the peer card, S2).
  final Map<int, Rect> tagRects = {};

  /// Extra marks after the honk (📯) and bubbles under tags (S2 fills these).
  bool Function(int slot, double nowMs)? honking;
  String? Function(int slot, double nowMs)? bubble;

  /// Toasts with text (the phone toast takes keys; the coop strip shows these).
  final toast = ValueNotifier<String?>(null);
  double _toastS = 0;

  TuningCoop get ct => game.tuning.coop;
  Tuning get tuning => game.tuning;
  String get locale => ui.PlatformDispatcher.instance.locale.languageCode;
  double get nowMs => _clock.elapsedMicroseconds / 1000;
  String t(MessageKey k, [Map<String, Object> a = const {}]) => tr(locale, k, a);
  String nameOf(Name n) => coopNameText(locale, n);

  void showToast(String text, {double? seconds}) {
    toast.value = text;
    _toastS = seconds ?? tuning.nav.toastS;
  }

  void _event(CoopEvent e) {
    if (e == CoopEvent.update) showToast(t(MessageKey.coopUpdate));
    if (e == CoopEvent.renameLimit) showToast(t(MessageKey.coopRenameLimit));
    notifyListeners();
  }

  /// The settings switch (default on, K3).
  void setOn(bool v) {
    final c = client;
    if (c == null || v == on) return;
    on = v;
    writeSwitch(store, coopOnKey, v);
    if (v) {
      if (_started) {
        c.resume(nowMs);
      } else {
        _maybeStart();
      }
      unawaited(refreshCities(force: true));
    } else {
      c.stop();
    }
    notifyListeners();
  }

  void _maybeStart() {
    final c = client;
    if (c == null || _started || !on || _perfOff || game.firstFrameMs == 0) return;
    _started = true;
    c.start(nowMs);
    unawaited(refreshCities(force: true));
  }

  /// GET /v1/cities at most once per map_every_s (Trips, the meetup notice).
  Future<Map<String, Object?>?> refreshCities({bool force = false}) async {
    if (client == null || !on) return null;
    final n = nowMs;
    if (!force && n - _citiesAt < ct.mapEveryS * 1000) return cities;
    _citiesAt = n;
    final j = await fetchCities(server, Duration(milliseconds: (ct.citiesTimeoutS * 1000).round()));
    if (j != null) {
      cities = j;
      notifyListeners();
    }
    return cities;
  }

  /// People online per city id from the last /v1/cities, or null.
  Map<String, int>? get counts {
    final l = cities?['cities'];
    if (l is! List) return null;
    return {
      for (final c in l)
        if (c is Map && c['id'] is String && c['online'] is int) c['id'] as String: c['online'] as int,
    };
  }

  /// The city of the day by server time (or local time without one).
  CityId get cityOfDayId {
    final ms = client?.serverNowMs() ?? DateTime.now().millisecondsSinceEpoch;
    return CityId.values[cityOfDay((ms / 1000).floor(), CityId.values.length)];
  }

  void _afterUpdate(double dt) {
    _prevUpdate?.call(dt);
    // Its own part of the frame breakdown (specs/diag.md v2).
    final pf = game.profile;
    final t0 = pf.now();
    _coopFrame(dt);
    pf.lap(FrameSection.coop, t0);
  }

  bool _perfOff = false;

  /// The `coop` switch of specs/diag.md v2: off disconnects and stops drawing, without touching
  /// the stored Settings switch.
  void _perfSwitch(CoopClient c) {
    final off = !game.perf.on(PerfSwitch.coop);
    if (off == _perfOff) return;
    _perfOff = off;
    if (off) {
      c.stop();
      shown.clear();
      ghosts.clear();
      game.drive.traffic?.peers = const [];
    } else if (on && _started) {
      c.resume(nowMs);
    }
  }

  void _coopFrame(double dt) {
    if (_toastS > 0 && (_toastS -= dt) <= 0) toast.value = null;
    final c = client;
    if (c == null) return;
    _perfSwitch(c);
    if (_perfOff) return;
    final now = nowMs;
    if (!_started) _maybeStart();
    if (_started) {
      final car = game.drive.car;
      _own
        ..x = car.x
        ..y = car.y
        ..heading = car.heading
        ..speed = car.forwardSpeed
        ..layer = car.layer
        ..braking = car.braking
        ..lights = game.night
        ..airborne = game.drive.hop.airborne
        ..paused = game.worldPaused && playing() == null
        ..minigame = playingIndex()
        ..horn = horn?.call(now) ?? false;
      final lk = look?.call();
      final li = LookIdx(
        math.max(0, CarId.values.indexWhere((x) => x.id == game.drive.spec.id)),
        lk?['paint'] ?? 0,
        lk?['wheels'] ?? 0,
        lk?['decal'] ?? 0,
      );
      if (li.key != _lastLook) {
        _lastLook = li.key;
        c.setLook(li);
      }
      c.update(now, dt, _own);
      for (final m in modules) {
        m.update(now, dt);
      }
      shown
        ..clear()
        ..addAll(c.peers.values.where((p) => !lists.isBlocked(p.idHex)));
    }
    _ghosts();
  }

  /// The minigame being played (index in MinigameId order) or -1; set by the loop wiring.
  MinigameId? Function() playing = () => null;
  int playingIndex() {
    final p = playing();
    return p == null ? -1 : MinigameId.values.indexOf(p);
  }

  /// S2: honking now (POSE_FLAG_HORN).
  bool Function(double nowMs)? horn;

  /// S3: the seed of a challenge accepted for a spot (the same task), null = random.
  int? Function(String spotId)? challengeSeed;

  /// Extra ghosts of this frame (S3 traces), drawn without a ring and no obstacle.
  final List<List<Ghost> Function()> ghostSources = [];

  void _ghosts() {
    ghosts.clear();
    final obs = <PeerObstacle>[];
    for (final p in shown) {
      final tr = p.track;
      if (!tr.visible) continue;
      final spec = _spec(p.look.car);
      final hl = (spec?.lengthM ?? tuning.traffic.carLengthM) * tuning.carScale / 2;
      final hw = (spec?.widthM ?? tuning.traffic.carWidthM) * tuning.carScale / 2;
      ghosts.add(Ghost(tr.x, tr.y, tr.heading, tr.layer, tr.alpha, p.look, p.color, p.party));
      obs.add(PeerObstacle(tr.x, tr.y, tr.heading, tr.layer, hl, hw));
    }
    for (final s in ghostSources) {
      ghosts.addAll(s());
    }
    game.drive.traffic?.peers = obs;
  }

  CarSpec? _spec(int car) => car >= 0 && car < CarId.values.length ? game.data.cars[CarId.values[car].id] : null;

  List<CarPose> _pedPeers() {
    final car = game.drive.car, r2 = ct.pedRangeM * ct.pedRangeM;
    final out = <CarPose>[];
    for (final p in shown) {
      final tr = p.track;
      if (!tr.visible || tr.layer != 0) continue;
      final dx = tr.x - car.x, dy = tr.y - car.y;
      if (dx * dx + dy * dy > r2) continue;
      final spec = _spec(p.look.car);
      out.add(
        CarPose(
          x: tr.x,
          y: tr.y,
          heading: tr.heading,
          halfLength: (spec?.lengthM ?? tuning.traffic.carLengthM) * tuning.carScale / 2,
          halfWidth: (spec?.widthM ?? tuning.traffic.carWidthM) * tuning.carScale / 2,
          vx: math.cos(tr.heading) * tr.speed,
          vy: math.sin(tr.heading) * tr.speed,
        ),
      );
    }
    return out;
  }

  /// Ghosts in their road layer: ring on the ground, then the car (specs/coop.md "Duch").
  void _paintLayer(ui.Canvas c, int layer) {
    if (ghosts.isEmpty) return;
    // 3D views (specs/camera.md v2): ghosts and their rings are 3D (_boxes3d).
    if (game.view3dOn) return;
    final carLayer = game.drive.car.layer;
    for (final g in ghosts) {
      if (g.layer != layer || (g.layer < 0) != (carLayer < 0)) continue;
      final spec = _spec(g.look.car) ?? game.drive.spec;
      final (x, y) = mapRelief.onRoad(g.x, g.y, g.heading, g.layer);
      final bounds = Rect.fromCircle(center: Offset(x, y), radius: math.max(ct.ringRadiusM, spec.lengthM) + 2);
      c.saveLayer(bounds, Paint()..color = Color.fromRGBO(0, 0, 0, g.alpha));
      if (g.ring) {
        c.drawCircle(
          Offset(x, y),
          ct.ringRadiusM,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = ct.ringWidthM
            ..color = Color(ringColour(g.color, g.party)),
        );
      }
      final lk = CarLook.of({'paint': g.look.paint, 'wheels': g.look.wheels, 'decal': g.look.decal});
      paintGhostCar(
        c,
        spec,
        x,
        y,
        g.heading,
        tuning,
        night: game.night,
        braking: false,
        look: lookPaint(lk, tuning.garage, night: game.night, layer: g.layer),
      );
      c.restore();
    }
  }

  String statusText(Peer p) => switch (p.status) {
    pb.Status.STATUS_STOPPED => t(MessageKey.coopStatusStopped),
    pb.Status.STATUS_PHONE => t(MessageKey.coopStatusPhone),
    pb.Status.STATUS_MINIGAME => t(MessageKey.coopStatusPlaying, {
      'game': p.minigame < MinigameId.values.length ? mgName(MinigameId.values[p.minigame]) : '',
    }),
    _ => t(MessageKey.coopStatusDriving),
  };

  String mgName(MinigameId id) {
    final k = messageKey('mg_${id.id}');
    return k == null ? id.id : t(k);
  }

  /// Where a peer is: the drawn track, else its map dot while fresh (three map periods).
  ({double x, double y})? where(Peer p, double now) {
    final tr = p.track;
    if (tr.visible) return (x: tr.x, y: tr.y);
    final d = p.dot;
    return d != null && now - d.at < ct.mapEveryS * 3000 ? (x: d.x, y: d.y) : null;
  }

  /// Peer ghosts as boxes of the 3D views, in their garage paint and opacity.
  List<Box3> _boxes3d() => [
    for (final g in ghosts)
      if (_spec(g.look.car) ?? game.drive.spec case final spec)
        (
          x: g.x,
          y: g.y,
          heading: g.heading,
          layer: g.layer,
          carId: spec.id,
          hl: spec.lengthM * game.tuning.carScale / 2,
          hw: spec.widthM * game.tuning.carScale / 2,
          color: CarLook.of({'paint': g.look.paint}).paint ?? paintArgb(spec),
          alpha: g.alpha,
          ringR: g.ring ? ct.ringRadiusM : 0,
          ringW: ct.ringWidthM,
          ringColor: ringColour(g.color, g.party),
        ),
  ];

  void _paintScreen(ui.Canvas c, ui.Size size) {
    _prevScreen?.call(c, size);
    tagRects.clear();
    for (final m in modules) {
      m.paintScreen(c, size);
    }
    if (shown.isEmpty) return;
    final cam = game.camera, car = game.drive.car, now = nowMs;
    final order = <({Peer p, double d, double x, double y})>[];
    for (final p in shown) {
      final w = where(p, now);
      if (w != null) order.add((p: p, d: math.sqrt(math.pow(w.x - car.x, 2) + math.pow(w.y - car.y, 2)), x: w.x, y: w.y));
    }
    order.sort((a, b) => a.d.compareTo(b.d));
    final tagPx = ct.tagPx.toDouble();
    var tags = 0;
    final arrows = <({Peer p, double d, double x, double y})>[];
    for (final o in order) {
      final p = o.p, tr = p.track;
      final q = cam.toScreen(o.x, o.y, size, tuning);
      final onScreen = q.dx >= 0 && q.dy >= 0 && q.dx <= size.width && q.dy <= size.height;
      if (!onScreen) {
        if (o.d <= ct.arrowsRangeM) arrows.add(o);
        continue;
      }
      if (!tr.visible || tags >= ct.tagsMax || o.d > ct.tagRangeM || (tr.layer < 0) != (car.layer < 0)) continue;
      tags++;
      final name = nameOf(p.name) + ((honking?.call(p.slot, now) ?? false) ? ' 📯' : '');
      final y = q.dy - ct.tagLiftPx;
      final r = paintTag(c, q.dx, y, name, statusText(p), ringColour(p.color, p.party), tr.alpha, tagPx);
      tagRects[p.slot] = r;
      final bub = bubble?.call(p.slot, now);
      if (bub != null) paintPill(c, q.dx, r.bottom + tagPx * 1.1, bub, tagPx, Tokens.colorCoopInvite, Tokens.colorCoopNoteInk);
    }
    arrows.sort((a, b) => (b.p.party ? 1 : 0) - (a.p.party ? 1 : 0) != 0 ? (b.p.party ? 1 : 0) - (a.p.party ? 1 : 0) : a.d.compareTo(b.d));
    final cx = size.width * tuning.carAnchor.x, cy = size.height * tuning.carAnchor.y;
    final ap = ct.arrowPx.toDouble();
    for (final o in arrows.take(ct.arrowsMax)) {
      final a = cam.screenAngle(math.atan2(o.y - car.y, o.x - car.x));
      final e = edgePoint(cx, cy, a, size.width, size.height, ct.arrowMarginPx.toDouble());
      paintArrow(c, e.dx, e.dy, a, ap, ringColour(o.p.color, o.p.party));
      paintPill(
        c,
        e.dx - math.cos(a) * ap * 2.2,
        e.dy - math.sin(a) * ap * 2.2,
        t(MessageKey.coopMeters, {'meters': (o.d / 10).round() * 10}),
        (tagPx * 0.9).roundToDouble(),
        Tokens.colorCoopTagBg,
        Tokens.colorCoopArrow,
      );
    }
  }

  List<({double x, double y, int color})> _mapPoints() {
    final now = nowMs;
    return [
      for (final p in shown)
        if (where(p, now) case final w?) (x: w.x, y: w.y, color: ringColour(p.color, p.party)),
    ];
  }

  /// Map labels of peers (the Map app draws names next to dots).
  List<({double x, double y, String label})> mapLabels() {
    final now = nowMs;
    return [
      for (final p in shown)
        if (where(p, now) case final w?) (x: w.x, y: w.y, label: nameOf(p.name)),
    ];
  }

  /// The settings status line (coopConnected / coopConnecting / coopOffline / coopOff).
  String statusLine() {
    final c = client;
    if (c == null) return '';
    if (!on) return t(MessageKey.coopOff);
    return switch (c.state) {
      CoopState.joined => t(MessageKey.coopConnected, {'count': c.peers.length + 1}),
      CoopState.waiting || CoopState.off => t(MessageKey.coopOffline),
      _ => t(MessageKey.coopConnecting),
    };
  }

  @override
  void dispose() {
    for (final m in modules) {
      m.dispose();
    }
    _life?.dispose();
    client?.stop();
    if (allowed) {
      if (game.afterUpdate == _afterUpdate) game.afterUpdate = _prevUpdate;
      if (game.paintScreen == _paintScreen) game.paintScreen = _prevScreen;
      if (game.boxes3d == _boxes3d) game.boxes3d = null;
      game
        ..paintLayer = null
        ..pedPeers = null;
      game.drive.traffic?.peers = const [];
      phone.mapPoints.remove(_mapPoints);
      phone.mapLabels.remove(mapLabels);
    }
    toast.dispose();
    super.dispose();
  }
}

/// Word counts of the name lists (i18n coopAdj_<i>, coopNoun_<i>).
NameWords nameWordsOf(int numMax) {
  var adj = 0, noun = 0;
  while (messageKey('coopAdj_$adj') != null) {
    adj++;
  }
  while (messageKey('coopNoun_$noun') != null) {
    noun++;
  }
  return NameWords(adj, noun, numMax);
}

/// A name in the player's language (`coopName`).
String coopNameText(String locale, Name n) {
  final a = messageKey('coopAdj_${n.adj}'), b = messageKey('coopNoun_${n.noun}');
  return tr(locale, MessageKey.coopName, {
    'adj': a == null ? '' : tr(locale, a),
    'noun': b == null ? '' : tr(locale, b),
    'num': n.num,
  });
}

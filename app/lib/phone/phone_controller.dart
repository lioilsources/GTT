import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drive_core/drive_core.dart' show RouteGraph;
import 'package:feed_hub/feed_hub.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show BuildContext, Widget;
import 'package:world_engine/world_engine.dart';

import '../game/metropole_game.dart';
import '../game/pause.dart';
import 'shortcut_store.dart';

/// Phone apps in home-screen order (specs/phone.md "Telefon").
enum PhoneAppId { feed, map, taxi, garage, passport, camera, contacts, wallet, travel, races, radio, settings }

/// What the navigation pill shows; refreshed ~10× a second.
class NavHudState {
  const NavHudState(this.place, this.remainingM, [this.clock]);
  final String place;
  final double remainingM;

  /// Running time of the daily Shortcut instead of the distance (specs/artery.md v3).
  final String? clock;
}

/// State of the in-game phone, the feed session and the GPS navigation (specs/phone.md).
/// Wires itself into [MetropoleGame] through its feature hooks.
class PhoneController extends ChangeNotifier {
  PhoneController(this.game, {int? feedSeed}) : _firstSeed = feedSeed {
    final city = game.city;
    final fast = tuning.route.fast;
    rg = RouteGraph.fromPb(city.graphPb, tuning.route.classCost, arteryCost: fast.arteryCost);
    _lens = edgeLengthsDm(city.graphPb);
    nav = Navigator(
      city.graph,
      rg,
      tuning.route,
      tuning.nav,
      short: city.graph.edges.any((e) => e.artery)
          ? RouteGraph.fromPb(city.graphPb, [for (final _ in tuning.route.classCost) fast.shortCost])
          : null,
    );
    _spots = {for (final s in city.spots.items) s.id: s};
    final pair = pickShortcut(city, tuning.route.shortcut, localDay(DateTime.now()));
    if (pair != null) {
      _shortcut = Shortcut(pair, tuning.route.shortcut, tuning.traffic.teleportM);
      shortcuts.load();
    }
    _lastX = game.drive.car.x;
    _lastY = game.drive.car.y;
    // The open phone pauses the game (phone.md v3, specs/pause.md); no slow motion any more.
    game
      ..afterUpdate = _update
      ..paintWorld = _paintRoute
      ..paintScreen = _paintArrow;
  }

  final MetropoleGame game;

  // ---------- the daily Shortcut (specs/artery.md v3)
  Shortcut? _shortcut;
  final ShortcutStore shortcuts = ShortcutStore();

  /// Start, goal and record of today's Shortcut; null without one or while a route runs.
  ({String from, String to, String? best})? get shortcutOffer {
    final p = _shortcut?.pair;
    if (p == null || nav.active) return null;
    final ms = shortcuts.best(game.city.id, p.key);
    return (from: p.from.name, to: p.to.name, best: ms == null ? null : shortcutTime(ms / 1000));
  }

  void startShortcut() {
    final s = _shortcut;
    if (s == null) return;
    close();
    s.begin();
    navigateTo(s.target, silent: true);
  }

  void _stepShortcut(double dt) {
    final s = _shortcut;
    if (s == null || s.phase == ShortcutPhase.idle) return;
    // Cancelled, or the driver goes somewhere else.
    if (nav.target?.id != s.target.id) {
      s.stop();
      return;
    }
    final car = game.drive.car;
    switch (s.step(dt, car.x, car.y)) {
      case ShortcutEvent.start:
        navigateTo(s.target, silent: true);
      case ShortcutEvent.lost:
        cancelNav();
      case ShortcutEvent.done:
        cancelNav();
        final record = shortcuts.keep(game.city.id, s.pair.key, (s.time * 1000).round());
        _showToast(
          record ? MessageKey.shortcutRecord : MessageKey.shortcutDone,
          seconds: tuning.route.shortcut.toastS,
          args: {'time': shortcutTime(s.time)},
        );
      case null:
        break;
    }
  }
  late final RouteGraph rg;
  late final Int32List _lens;
  late final Navigator nav;
  late final Map<String, Spot> _spots;

  Tuning get tuning => game.tuning;

  bool isOpen = false;
  PhoneAppId? app;

  /// arrived(spotId): the minigame launch hook (the loop, specs/loop.md).
  final List<void Function(String spotId)> onArrived = [];

  /// Travel app hooks (specs/cities.md), wired by the game screen: switch to a city, and the
  /// passport completion of a city from its save.
  void Function(CityId city)? onTravel;
  Future<int> Function(CityId city)? passportPercent;

  /// "Na silnici" on the home screen (the phone is the pause menu, specs/flow.md "Ručně"); wired by
  /// the game screen, null = no such action.
  VoidCallback? onToRoad;

  /// Called when the player accepts a feed card (spot id); not for [acceptSpot].
  final List<void Function(String spotId)> onAccept = [];

  /// Extra points on the Map app (metres, ARGB colour), e.g. a ringing booth (specs/booths.md).
  final List<List<({double x, double y, int color})> Function()> mapPoints = [];

  /// Cards over the feed deck (Spolu people and challenges, specs/phone.md v6–v7); null = none.
  final List<Widget? Function(BuildContext context)> feedTop = [];

  /// A line under a city in the Travel app (Spolu people, the city of the day, specs/cities.md v3–v4).
  String? Function(BuildContext context, CityId city)? travelNote;

  /// Called when the Travel app opens (Spolu asks GET /v1/cities).
  Future<void> Function()? travelRefresh;

  /// Extra lines on the Map app (metres, ARGB colour, width in px), e.g. race tracks
  /// (specs/raceworld.md "Mapa").
  final List<List<({List<double> pts, int color, double widthPx})> Function()> mapLines = [];

  /// Taps on the Map app at a world point (metres) with the tap radius in metres and the map scale
  /// (px per metre); true = handled (a race start, specs/raceworld.md "Mapa").
  final List<bool Function(double x, double y, double radiusM, double pxPerM)> mapTaps = [];

  /// Extra actions on the home screen (the pause menu), e.g. "Vzdát závod"; null = hidden now.
  final List<({MessageKey label, VoidCallback onTap})? Function()> homeActions = [];

  /// Text labels next to Map app points (metres), e.g. Spolu names (specs/coop.md "Mapa").
  final List<List<({double x, double y, String label})> Function()> mapLabels = [];

  /// The last accepted feed card; the loop reads its distance and difficulty on arrival and clears it.
  ({String spot, int distDm, int difficulty})? accepted;

  /// Landmarks the player has discovered (passport stamps), for the feed's landmark bonus.
  Set<String> Function() discovered = () => const {};

  /// The feed state the save keeps (specs/save.md `feed`).
  ({Map<String, int> prefs, Map<String, int> visits, List<String> districts}) feedSave() =>
      (prefs: {..._prefs}, visits: {..._visits}, districts: _visitedDistricts.toList());

  void feedRestore(({Map<String, int> prefs, Map<String, int> visits, List<String> districts}) f) {
    _prefs = {...f.prefs};
    _visits
      ..clear()
      ..addAll(f.visits);
    _visitedDistricts
      ..clear()
      ..addAll(f.districts);
    _deck = null;
  }

  final navHud = ValueNotifier<NavHudState?>(null);

  /// i18n key of the toast shown now, or null.
  final toast = ValueNotifier<MessageKey?>(null);
  double _toastS = 0;
  double _hudS = 0;

  void open([PhoneAppId? a]) {
    isOpen = true;
    game.pauseOverlays.set(GameOverlay.phone, true);
    if (a != null) app = a;
    notifyListeners();
  }

  void close() {
    isOpen = false;
    game.pauseOverlays.set(GameOverlay.phone, false);
    notifyListeners();
  }

  void toggle() => isOpen ? close() : open();

  void launch(PhoneAppId? a) {
    app = a;
    notifyListeners();
  }

  String spotName(String id) => _spots[id]?.name ?? id;

  // ---------- feed session (specs/feed.md "Po balíčku")
  final _rules = FeedRules();
  FeedState? _deck;
  Map<String, int> _prefs = {};
  final Map<String, int> _visits = {};
  final Set<String> _visitedDistricts = {};
  double _driven = 0;
  bool _arrivedSinceDeal = false;
  double _lastX = 0, _lastY = 0;
  int? _firstSeed;
  final _random = math.Random();

  FeedRules get rules => _rules;

  FeedState get deck {
    final d = _deck;
    // specs/feed.md v3 "Po balíčku": a new place = new tips, even while the old deck has cards.
    if (d == null || _driven >= tuning.feed.redealM || _arrivedSinceDeal) _deal();
    return _deck!;
  }

  void _deal() {
    final city = game.city, car = game.drive.car, g = city.graph;
    final start = navStart(g, game.drive.layers.hit, car.x, car.y, car.heading, tuning.nav.searchM);
    final candidates = buildCandidates(
      cityId: city.id,
      spots: [for (final s in city.spots.items) CandidateSpot(s.id, s.minigame, s.x, s.y)],
      catalog: {for (final e in minigameCatalog.entries) e.key.id: e.value},
      districtAt: (x, y) => city.districtAt(x / 10, y / 10) ?? '',
      landmarks: [for (final l in city.landmarks.items) (id: l.id, x: l.x, y: l.y)],
      discovered: discovered(),
      visits: _visits,
      landmarkRadiusDm: tuning.feed.landmarkRadiusDm,
      distDm: (id) => _distDm(id, start),
    );
    final seed = _firstSeed ?? _random.nextInt(1 << 32);
    _firstSeed = null;
    _deck = _rules.deal(FeedConfig.fromTuning(tuning.feed, candidates, _prefs, _visitedDistricts.toList()), seed);
    _driven = 0;
    _arrivedSinceDeal = false;
  }

  /// Integer road distance from the car to a spot, as on feed cards (specs/feed.md).
  int _distDm(String id, NavEnd? start) {
    final car = game.drive.car;
    final t = NavTarget.fromSpot(_spots[id]!);
    return feedDistDm(rg, _lens, start, navGoal(game.city.graph, t), car.x, car.y, t, tuning.feed.straightPct);
  }

  /// Accepts a spot like a feed card (a booth offer, specs/booths.md): route to the spot,
  /// `distDm` = road distance as on feed cards, the given difficulty. Does not call [onAccept].
  bool acceptSpot(String spotId, int difficulty) {
    if (!_spots.containsKey(spotId)) return false;
    final car = game.drive.car;
    final start = navStart(game.city.graph, game.drive.layers.hit, car.x, car.y, car.heading, tuning.nav.searchM);
    accepted = (spot: spotId, distDm: _distDm(spotId, start), difficulty: difficulty);
    close();
    return navigate(spotId);
  }

  /// Applies a feed gesture through the rules; accept closes the phone and navigates.
  void act(FeedOp op) {
    final s = deck;
    if (!_rules.legalActions(s).contains(op)) return;
    // v3: accept removes the card from the deck, so take it before.
    final card = s.deck[s.at];
    final next = _rules.apply(s, op);
    _deck = next;
    _prefs = next.prefs;
    if (op == FeedOp.accept) {
      accepted = (spot: card.spot, distDm: card.distDm, difficulty: card.difficulty);
      close();
      navigate(next.accepted);
      for (final f in [...onAccept]) {
        f(next.accepted);
      }
    }
    notifyListeners();
  }

  // ---------- navigation
  bool _silent = false;

  bool navigate(String spotId) {
    final s = _spots[spotId];
    if (s == null) return false;
    return navigateTo(NavTarget.fromSpot(s), silent: false);
  }

  /// Navigation to any target (a world minigame's passenger or destination). Silent: on arrival the
  /// route just ends (no toast, no visit, no onArrived).
  bool navigateTo(NavTarget target, {required bool silent}) {
    final car = game.drive.car;
    final ok = nav.start(target, car.x, car.y, car.heading, game.drive.layers.hit);
    _silent = silent;
    if (!ok && !silent) _showToast(MessageKey.noRoute);
    _hudS = 1e9;
    notifyListeners();
    return ok;
  }

  void cancelNav() {
    nav.cancel();
    navHud.value = null;
    _silent = false;
    notifyListeners();
  }

  /// Shows a short HUD message (the route toast), e.g. the boost hint (specs/controls.md v2).
  void showToast(MessageKey k, {double? seconds}) => _showToast(k, seconds: seconds);

  /// Arguments of the toast's text.
  Map<String, Object> toastArgs = const {};

  void _showToast(MessageKey k, {double? seconds, Map<String, Object> args = const {}}) {
    toastArgs = args;
    toast.value = k;
    _toastS = seconds ?? tuning.nav.toastS;
  }

  void _update(double dt) {
    final car = game.drive.car;
    _driven += math.sqrt(math.pow(car.x - _lastX, 2) + math.pow(car.y - _lastY, 2));
    _lastX = car.x;
    _lastY = car.y;
    if (_toastS > 0 && (_toastS -= dt) <= 0) toast.value = null;
    // Navigation timers are world clocks: they stand while the game is paused.
    if (game.worldPaused) return;
    _stepShortcut(dt);
    if (!nav.active) return;
    final ev = nav.update(car.x, car.y, car.heading, game.drive.layers.hit, dt);
    if (ev == NavEvent.arrived && _silent) {
      cancelNav();
      return;
    }
    if (ev == NavEvent.arrived) {
      final id = nav.target!.id;
      cancelNav();
      _visits[id] = (_visits[id] ?? 0) + 1;
      final s = _spots[id]!;
      final d = game.city.districtAt(s.x / 10, s.y / 10);
      if (d != null) _visitedDistricts.add(d);
      _arrivedSinceDeal = true;
      _showToast(MessageKey.arrived);
      for (final f in onArrived) {
        f(id);
      }
      return;
    }
    _hudS += dt;
    if (_hudS >= 0.1) {
      _hudS = 0;
      final s = _shortcut;
      final timed = s != null && (s.phase == ShortcutPhase.run || s.phase == ShortcutPhase.atStart);
      navHud.value = NavHudState(nav.target!.name, nav.remaining, timed ? shortcutTime(s.time) : null);
    }
  }

  void _paintRoute(ui.Canvas c) {
    if (!nav.active) return;
    final pts = nav.ahead();
    if (pts.length < 4) return;
    final path = ui.Path()..moveTo(pts[0], pts[1]);
    for (var i = 2; i + 1 < pts.length; i += 2) {
      path.lineTo(pts[i], pts[i + 1]);
    }
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = tuning.route.lineWidthM
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(Tokens.colorUiRoute),
    );
  }

  void _paintArrow(ui.Canvas c, ui.Size size) {
    if (!nav.active) return;
    final p = game.camera.toScreen(nav.parkX, nav.parkY, size, tuning);
    final a = edgeArrow(
      p.dx,
      p.dy,
      size.width,
      size.height,
      tuning.nav.arrowMarginPx,
      size.width * tuning.carAnchor.x,
      size.height * tuning.carAnchor.y,
    );
    if (a == null) return;
    final s = tuning.nav.arrowPx;
    c.save();
    c.translate(a.x, a.y);
    c.rotate(a.angle);
    c.drawPath(
      ui.Path()
        ..moveTo(s, 0)
        ..lineTo(-s * 0.7, s * 0.8)
        ..lineTo(-s * 0.3, 0)
        ..lineTo(-s * 0.7, -s * 0.8)
        ..close(),
      Paint()..color = const Color(Tokens.colorUiRouteArrow),
    );
    c.restore();
  }

  @override
  void dispose() {
    game.pauseOverlays.set(GameOverlay.phone, false);
    game
      ..afterUpdate = null
      ..paintWorld = null
      ..paintScreen = null;
    navHud.dispose();
    toast.dispose();
    super.dispose();
  }
}

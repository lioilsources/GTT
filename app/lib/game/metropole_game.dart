import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drive_core/drive_core.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../cities/city_library.dart';
import 'package:game_loop/game_loop.dart' show CarLook;
import 'package:meta_progress/meta_progress.dart';
import 'package:world_engine/world_engine.dart';

import 'paint/air_painter.dart';
import 'paint/bollards_painter.dart';
import 'paint/car_painter.dart';
import 'paint/night_lights.dart' show coneJumpGapM;
import 'paint/controls_painter.dart';
import 'paint/pedestrians_painter.dart';
import 'paint/police_painter.dart';
import 'paint/nature_labels.dart';
import 'paint/props_painter.dart';
import 'paint/relief.dart';
import 'paint/traffic_painter.dart';
import 'paint/ships_painter.dart';
import 'paint/trams_painter.dart';
import '../phone/map_nature.dart';
import '../ui/passport.dart' show passportCityOf;
import '../diag/error_log.dart';
import '../diag/frame_profile.dart';
import '../audio/engine_audio.dart' show EngineAudioFrame;
import '../diag/perf_switches.dart';
import '../gamepad/gamepad_service.dart';
import '../gamepad/input_mix.dart';
import '../gamepad/pad_drive.dart';
import '../gamepad/throttle_hint.dart';
import 'camera_view.dart';
import 'game_settings.dart';
import 'pause.dart';
import 'perf_probe.dart' show autoBench;
import 'quality.dart';
import 'scene3d.dart';

/// Everything loaded before the first frame.
class GameAssets {
  GameAssets({
    required this.city,
    required this.source,
    required this.tuning,
    required this.car,
    required this.cars,
    required this.textures,
    this.risograph,
    this.shapes,
    this.facades,
    SurfaceMaps? surface,
  }) : surface = surface ?? SurfaceMaps.none(),
       tuningBaseline = tuning.flatten(),
       carBaseline = car.toJson();

  final City city;
  final PackSource source;
  final Tuning tuning;
  final CarSpec car;

  /// Every car of content/cars by id (specs/cars.md); [car] is one of them.
  final Map<String, CarSpec> cars;
  final FacadeTextures textures;

  /// Risograph shader (specs/style.md), null where shader filters are unsupported (no Impeller).
  final ui.FragmentProgram? risograph;

  /// 3D car shapes (specs/cars3d.md), null when the app bundles none: plain boxes then.
  final CarShapes? shapes;

  /// Surface detail maps of the city (specs/style.md v3), none where the app bundles none.
  final SurfaceMaps surface;

  /// Painted facades of the city, null without an atlas.
  final FacadeAtlas? facades;

  /// Values as loaded, so the tuning panel can export only what was changed.
  final Map<String, Object> tuningBaseline;
  final Map<String, Object?> carBaseline;

  /// Shared runtime files are copied into assets/shared/ by `metro sync`.
  static const shared = 'assets/shared/';

  /// [wrap] decorates the pack source, e.g. to count the bytes read (specs/firstrun.md).
  static Future<GameAssets> load(CityId city, CarId car, {PackSource Function(PackSource)? wrap}) async {
    await initializeForge2D();
    final pack = AssetPackSource('${shared}packs/${city.id}/', bundle: cityAssets);
    final source = wrap == null ? pack : wrap(pack);
    final results = await Future.wait([
      City.load(source),
      rootBundle.loadString('${shared}content/tuning.yaml'),
      Future.wait([for (final c in CarId.values) rootBundle.loadString('${shared}content/cars/${c.id}.json')]),
      _loadRisograph(),
      _loadShapes(),
    ]);
    final cars = {
      for (final j in results[2] as List<String>)
        for (final s in [parseCarSpec(j)]) s.id: s,
    };
    final tuning = Tuning.fromYaml(results[1] as String);
    final surface = await _loadSurface(city.id, tuning);
    return GameAssets(
      surface: surface,
      facades: await _loadFacades(results[0] as City, tuning),
      city: results[0] as City,
      source: source,
      tuning: tuning,
      car: cars[car.id]!,
      cars: cars,
      textures: await FacadeTextures.create(NightLook.of(city.id, tuning.look)),
      risograph: results[3] as ui.FragmentProgram?,
      shapes: results[4] as CarShapes?,
    );
  }

  /// `assets/cities/<city>/surface/*.png`; a missing file leaves that surface plain. Day and night
  /// images of the top view are baked before the first frame.
  static Future<SurfaceMaps> _loadSurface(String city, Tuning t) async {
    final maps = await SurfaceMaps.load((file) async {
      try {
        final d = await cityAssets.load('${shared}assets/cities/$city/surface/$file');
        return d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
      } catch (_) {
        return null;
      }
    }, t.surface.sizePx);
    for (final k in SurfaceKind.values) {
      for (final night in const [false, true]) {
        await maps.prebake(k, surfaceK(t, city, k, night: night));
      }
    }
    return maps;
  }

  /// Painted facades `assets/cities/<city>/facade/` (specs/citylook.md v3); null where the city has none.
  static Future<FacadeAtlas?> _loadFacades(City city, Tuning t) => FacadeAtlas.load((file) async {
    try {
      final d = await cityAssets.load('${shared}assets/cities/${city.id}/facade/$file');
      return d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
    } catch (_) {
      return null;
    }
  }, t.look, city.districtAt);

  static Future<CarShapes?> _loadShapes() async {
    try {
      return CarShapes.parse(await rootBundle.loadString('${shared}content/car_meshes.json', cache: false));
    } catch (e) {
      debugPrint('no 3D car shapes: $e');
      return null;
    }
  }

  static Future<ui.FragmentProgram?> _loadRisograph() async {
    if (!ui.ImageFilter.isShaderFilterSupported) return null;
    try {
      return await ui.FragmentProgram.fromAsset('shaders/risograph.frag');
    } catch (e) {
      debugPrint('risograph shader unavailable: $e');
      return null;
    }
  }
}

/// Values the Flutter HUD shows; refreshed ~10× a second, not every frame.
class HudState {
  const HudState({
    this.street = '',
    this.district,
    this.speedMps = 0,
    this.layer = 0,
    this.fps = 0,
    this.frameMs = 0,
    this.prepMs = 0,
    this.buildings = 0,
    this.chunks = 0,
    this.nearBorder = false,
    this.carName = '',
    this.carAction,
    this.hopFull,
    this.hopCharges = 0,
    this.hopReady = false,
    this.flowButton = false,
    this.stuck10 = 0,
    this.gradePct,
    this.altitudeM,
    this.quality = '',
    this.perfTop = const [],
    this.steps = 0,
    this.bodies = 0,
  });

  final String street;
  final String? district;
  final double speedMps;
  final int layer;
  final double fps;
  final double frameMs;
  final double prepMs;
  final int buildings;
  final int chunks;
  final bool nearBorder;

  /// Name of the car being driven and the context button (specs/cars.md).
  final String carName;
  final CarAction? carAction;

  /// Air tank of the driven car (specs/hop.md): full size (null = the car cannot hop), hops left,
  /// and whether the "Hop" button is live now.
  final int? hopFull;
  final int hopCharges;
  final bool hopReady;

  /// The "Na silnici" button (specs/flow.md "Ručně") and the debug count `flowStuck10`.
  final bool flowButton;
  final int stuck10;

  /// Relief HUD (specs/terrain.md): grade in % (null = under 2 % or a flat pack) and elevation in
  /// metres (null = a flat pack).
  final int? gradePct;
  final int? altitudeM;

  /// Picture quality level for the FPS overlay (specs/quality.md), e.g. `Q2`, `Q1*`.
  final String quality;

  /// The most expensive frame parts (specs/diag.md v2), with their average ms; physics steps per
  /// frame (average, rounded up) and the Box2D body count.
  final List<(FrameSection, double)> perfTop;
  final int steps;
  final int bodies;
}

/// Context button next to a parked car or in the garage.
enum CarAction { board, garage }

/// M0 game loop: drive, stream, render (no traffic, peds, police, feed or saving).
class MetropoleGame extends Game {
  MetropoleGame(this.data) {
    final city = data.city;
    tuning = data.tuning;
    // Installed at once: the keyboard tracker must see the key events from the first frame on.
    pad = PadDrive(tuning, gamepad);
    // Picture quality (specs/quality.md): one per app run, a new city starts calm.
    quality = sharedQuality(tuning.quality)..settle();
    drive = DriveWorld(city: city, spec: data.cars[tuning.cars.startCar] ?? data.car, tuning: tuning);
    // Cars, switching and the garage (specs/cars.md).
    final g = city.spots.items.where((s) => s.kind == 'garage').firstOrNull;
    fleet = CarFleet(
      drive,
      data.cars,
      tuning,
      g == null ? null : (id: g.id, x: g.parkX / 10, y: g.parkY / 10, heading: g.parkHeading),
    );
    streamer = ChunkStreamer(
      city,
      data.source,
      tuning,
      onLoaded: (c) {
        drive.addChunk(c.data);
        fleet.addChunk(c.data);
        police.addChunk(c.data);
        data.facades?.enqueue(c.data, c.data.buildings);
      },
      onUnloaded: (c) {
        fleet.removeChunk(c.data);
        police.removeChunk(c.data);
        drive.removeChunk(c.data);
        data.facades?.forget(c.data);
      },
    );
    scheme = ControlScheme.create(ControlSchemeId.a, tuning.controls);
    renderer = WorldRenderer(
      city: city,
      roads: RoadMeshes.build(
        city.graph,
        city.chunkM,
        sidewalkM: tuning.sidewalkWidthM,
        laneM: tuning.laneWidthM,
        crosswalks: crosswalksOn(tuning.style, city.id) ? CrosswalkParams.fromTuning(tuning) : null,
        relief: city.terrain.enabled,
      ),
      streamer: streamer,
      tuning: tuning,
      textures: data.textures,
    )..surface = data.surface;
    // Relief from above (specs/terrain.md): the projection follows the ground under the car.
    renderer.relief
      ..on = city.terrain.enabled
      ..h = tuning.camera.topdown.heightM;
    mapRelief = renderer.relief;
    // Fallen saplings are not drawn (specs/flow.md); DriveWorld fills city.nature.
    renderer.treeHidden = drive.treeFallen;
    // Tracks are part of the city even with trams switched off (specs/trams.md).
    _applySkin();
    renderer.facades = data.facades?..lazy = true;
    _tramsPainter = city.trams.isEmpty
        ? null
        : TramsPainter(city.trams, tuning.trams, decker: tramDecker(tuning.trams, city.id), cityId: city.id);
    camera.snap(drive.car.x, drive.car.y, drive.car.heading, tuning);
    // Every rescue move (specs/flow.md) puts the car elsewhere at once: the camera follows.
    drive.onRescue = (_) => camera.snap(drive.car.x, drive.car.y, drive.car.heading, tuning);
    // After sinking in water (specs/nature.md "Voda"): the car is on the nearest road; the camera
    // follows and the tow is paid (economy op "tow").
    drive.onSunk = (_) {
      camera.snap(drive.car.x, drive.car.y, drive.car.heading, tuning);
      for (final f in onTow) {
        f();
      }
    };
    peds = PedestrianWorld(city, tuning);
    _pedBubbles = PedBubblePainter(
      tr(ui.PlatformDispatcher.instance.locale.languageCode, MessageKey.pedestrianBubble),
      tuning.pedestrians.bubblePx,
    );
    _boostLabel = tr(ui.PlatformDispatcher.instance.locale.languageCode, MessageKey.boostButton);
    _handLabel = tr(ui.PlatformDispatcher.instance.locale.languageCode, MessageKey.handbrakeButton);
    passport = PassportTracker(passportCityOf(city), tuning.passport)..onStamp((e) => passportEvent.value = e);
    // Police and wanted level (specs/police.md); the HUD listens to its hooks.
    police = Police(drive, tuning, fleet);
    // Traffic switch (specs/traffic.md v8): the player's setting, the benchmark ignores it, a
    // race suppresses it (M28 R2). Applies at once, without reloading the city.
    trafficSwitch = TrafficSwitch()
      ..userOn = settings.traffic
      ..ignoreUser = autoBench
      ..listeners.add(_applyLive);
    settings.addListener(_applySettings);
    _applyLive(trafficSwitch.live);
    quality.addListener(_applyQuality);
    perf.addListener(_applyQuality);
    _applyQuality();
    // The benchmark result card pauses the game until it is closed (specs/pause.md).
    benchResult.addListener(() => pauseOverlays.set(GameOverlay.bench, benchResult.value != null));
  }

  final GameAssets data;
  late final PedestrianWorld peds;
  late final PedBubblePainter _pedBubbles;
  late final String _boostLabel;
  late final String _handLabel;
  late final Tuning tuning;

  /// The controller in this game (specs/gamepad.md "Ve hře").
  late final PadDrive pad;
  final ControlInput _touchInput = ControlInput();
  final ControlInput _keyInput = ControlInput();
  late final DriveWorld drive;
  late final CarFleet fleet;
  late final Police police;
  double _policeClock = 0;

  /// The game settings of the device (Settings → Hra).
  final GameSettings settings = gameSettings;

  /// Traffic, trams and police on or off (specs/traffic.md v8); a race sets `suppressed`.
  late final TrafficSwitch trafficSwitch;

  void _applySettings() => trafficSwitch.userOn = settings.traffic;

  void _applyLive(bool live) {
    drive.traffic?.live = live;
    drive.trams?.live = live;
    police.live = live;
  }

  late final ChunkStreamer streamer;
  late final WorldRenderer renderer;
  late final TramsPainter? _tramsPainter;

  /// Ships on the ferry routes (specs/nature.md v2 "Lodě"); null without `ferries.pb`.
  late final Ships? ships = city.ferries.isEmpty ? null : Ships(city.ferries, tuning.nature.ships);
  late final ShipsPainter _shipsPainter = ShipsPainter(tuning.nature.ships);
  late final void Function(ui.Canvas)? _drawShips = ships == null ? null : (c) => _shipsPainter.paint(c, ships!);
  final camera = CameraRig();
  late ControlScheme scheme;
  final hud = ValueNotifier<HudState>(const HudState());
  bool night = false;

  /// Tourist passport (specs/passport.md); the save feature will pass stamps in and read them out.
  late final PassportTracker passport;
  final passportEvent = ValueNotifier<StampEvent?>(null);

  /// Benchmark (specs/bench.md): progress 0..1 while running, then the result.
  Autopilot? pilot;
  final benchProgress = ValueNotifier<double?>(null);
  final benchResult = ValueNotifier<BenchResult?>(null);
  final List<double> _benchMs = [];
  double _benchClock = 0;
  String _benchRoute = '';

  /// Milliseconds from `main` to the first frame with the car's surroundings loaded.
  int firstFrameMs = 0;

  /// Feature hooks (the phone, specs/phone.md): per-frame update with the real dt (read [worldPaused]
  /// for world clocks), drawing in world metres on layer 0 and on top of the screen.
  void Function(double dt)? afterUpdate;

  /// Engine and tyre sound (specs/audio.md): once per frame after the drive, also while paused.
  void Function(EngineAudioFrame f)? audioHook;
  void Function(ui.Canvas canvas)? paintWorld;
  void Function(ui.Canvas canvas, ui.Size size)? paintScreen;

  /// Spolu (specs/coop.md C5): peer cars pedestrians dodge (after the player), and drawing in
  /// world metres per road layer (peer ghosts in the layer they drive).
  List<CarPose> Function()? pedPeers;
  void Function(ui.Canvas canvas, int layer)? paintLayer;

  /// Screen-space drawing straight over the world layer (after the risograph pass), under
  /// [paintScreen], street labels and the HUD: rain and fog of specs/weather.md.
  void Function(ui.Canvas canvas, ui.Size size)? paintOverWorld;

  /// Camera view (specs/camera.md v2), set by the screen from [cameraViews].
  CameraView get view => _view;
  set view(CameraView v) {
    if (v != _view) quality.settle();
    _view = v;
    camera.high = v == CameraView.high;
  }

  CameraView _view = CameraView.topdown;

  /// The 3D views (chase, cockpit), null where Flutter GPU is not available.
  late final Scene3D? scene3d = world3d == null ? null : Scene3D(this, world3d!);

  /// A 3D view is drawn: chase or cockpit chosen, Flutter GPU there and no Camera shot
  /// (specs/camera.md: the Camera frames from above and returns to the chosen view).
  bool get view3dOn => isPerspective(_view) && scene3d != null && !scene3d!.failed && !_hookDrove;

  /// The camera hook drove the rig this frame (a Camera shot is framed from above).
  bool _hookDrove = false;

  /// Boxes other modules add to the 3D views (Spolu ghosts); their top-down drawing goes to
  /// [paintLayer] (on the ground marks in 3D, where [view3dOn] tells them to skip the car).
  List<Box3> Function()? boxes3d;
  double _lastDt = 0;

  /// Drives the camera rig this frame with the real dt (the Camera glide, specs/photo.md); false =
  /// the rig follows the car.
  bool Function(double dt)? cameraHook;

  /// Looks of owned cars (specs/garage.md "Kreslení"), set by the garage: the driven car's look
  /// (null = the catalog drawing: a stolen car, a Taxi shift) and that of a car the player left
  /// parked (owner `player`).
  CarLook? Function()? playerLook;
  CarLook? Function(ParkedCar p)? parkedLook;

  /// Rewrites the player's control input after the scheme and the keyboard (not under the
  /// autopilot or while paused): the drunk driver of specs/shops.md brakes to a stop.
  void Function(ControlInput input)? inputHook;

  /// Boost hint (specs/controls.md v2): set by the screen once the stored count is read; the
  /// callback persists the count and shows the toast. Off under the autopilot.
  BoostHint? boostHint;
  void Function(BoostHintEvent e)? onBoostHint;

  /// U-turn hint (specs/drive.md v4 "Nápověda otočky"): set by the screen like [boostHint].
  UturnHint? uturnHint;
  void Function(BoostHintEvent e)? onUturnHint;

  /// Throttle hint (specs/gamepad.md v2 "Nápověda plynu"): the screen shows `throttleHintPad`.
  late final throttleHint = ThrottleHint(afterS: tuning.gamepad.throttleHintS, stopMps: tuning.drive.stopSpeedMps);
  VoidCallback? onThrottleHint;

  /// A finished quick 180 (specs/drive.md v3 "HUD"): the screen shows "Otočka!". Finished turns
  /// of the current car are counted, so several fixed steps per frame never lose one.
  void Function()? onUturn;
  Car? _uturnCar;
  int _uturnTurns = 0;

  /// v5: the first full lap of a donut (specs/drive.md v5 "HUD"): the screen shows "Donut!".
  void Function()? onDonut;
  int _donutShown = 0;

  ui.Size _size = ui.Size.zero;
  double _hudTimer = 0;
  int _frames = 0;
  double _frameAcc = 0;
  double _fps = 0;
  double _frameMs = 0;
  double _prepAcc = 0;
  int _prepN = 0;

  City get city => data.city;

  /// The game view size in logical pixels (zero before the first resize).
  ui.Size get viewSize => _size;

  Future<void> preload() async {
    await streamer.preload(drive.car.x, drive.car.y, drive.car.heading);
    data.facades?.warm(basePalette.sunX, basePalette.sunY);
  }

  /// The facades and roofs of a chunk are prepared (or the city has none).
  bool facadesReady(LoadedChunk c) => data.facades?.ready(c.data) ?? true;

  void setNight(bool v) {
    if (v != night) quality.settle();
    night = v;
    drive.traffic?.night = v;
    _applySkin();
  }

  /// City skin (specs/style.md): the city's day palette, or the shared night one, and the
  /// risograph filter over the world layer by day. The renderer rebuilds nothing per palette
  /// (colours are applied per draw), so swapping the palette is all a switch needs; a city
  /// switch builds a new game, which lands here from the constructor.
  late final Palette _dayBase = Palette.forCity(city.id).withAir(city.id, tuning.look);
  late final Palette _nightBase = Palette.nightPalette.withNight(city.id, tuning.look);

  /// The palette of the city without the wet roads: buildings depend on nothing else.
  late Palette basePalette;

  void _applySkin() {
    // One palette object per game and side: the 3D meshes are rebuilt when it changes (specs/citylook.md).
    final base = basePalette = night ? _nightBase : _dayBase;
    renderer.palette = base.wet(_wet / _wetSteps);
    renderer.worldFilter = risographEnabled(tuning.style, city.id, night: night) && quality.current.risograph
        ? _risographFilter()
        : null;
  }

  /// Picture quality (specs/quality.md), from [sharedQuality].
  late final Quality quality;

  /// Frame breakdown (specs/diag.md v2 "Rozpis snímku").
  late final FrameProfile profile = FrameProfile(ema: tuning.diag.perfEma, windowS: tuning.diag.perfWindowS);

  /// Runtime switches (specs/diag.md v2 "Přepínače výkonu"), shared by the app run.
  final PerfSwitches perf = perfSwitches;

  final _airVeil = AirPainter();

  int _pedsFrame = 0;
  double _pedsDt = 0;

  /// Applies the quality level: risograph, shadows, surfaces, trees, pedestrians, traffic.
  void _applyQuality() {
    final q = quality.current;
    renderer
      ..castShadowAllowed = q.castShadow
      ..surfaceAllowed = q.surface
      ..treeCap = (_treeCap2d * treeScale).round();
    peds.countScale = q.peds;
    drive.traffic?.densityScale = q.traffic;
    // CPU items of specs/quality.md v2: fewer physics steps per frame and sub-steps.
    drive
      ..maxSteps = q.maxSteps
      ..substeps = q.substeps
      ..trafficOn = perf.on(PerfSwitch.traffic)
      ..tramsOn = perf.on(PerfSwitch.trams);
    if (!perf.on(PerfSwitch.peds)) peds.peds.clear();
    _applySkin();
  }

  /// Scale of the drawn tree cap: the quality level's, 0 with the `trees` switch off.
  double get treeScale => perf.on(PerfSwitch.trees) ? quality.current.trees : 0;

  static const _treeCap2d = 1500;

  /// Wet roads (specs/weather.md): the darkening in [_wetSteps] steps, so a blend rebuilds the
  /// palette a few dozen times, not every frame.
  int _wet = 0;
  static const _wetSteps = 32;

  /// Road, sidewalk and alley colours × (1 − [k]) (`weather.wet_darken` × the rain amount).
  void setWet(double k) {
    final q = (k.clamp(0.0, 1.0) * _wetSteps).round();
    if (q == _wet) return;
    _wet = q;
    _applySkin();
  }

  ui.ImageFilter? _risoFilter;

  /// The filter is built once per game: its uniforms (tuning, inks, pixel ratio) are fixed.
  ui.ImageFilter? _risographFilter() {
    final program = data.risograph;
    if (program == null) return null;
    final f = _risoFilter;
    if (f != null) return f;
    final st = tuning.style;
    final ink = Palette.forCity(city.id).inks.first;
    final dpr = ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 1.0;
    final sh = program.fragmentShader();
    // Index 0–1 is uSize, set by the engine for an image filter.
    var i = 2;
    for (final v in [
      dpr,
      st.misregistrationPx,
      st.fringe,
      st.grainStrength,
      st.grainSizePx,
      st.halftoneCellPx,
      st.halftoneStrength,
      st.halftoneLow,
      st.halftoneHigh,
      ink.r,
      ink.g,
      ink.b,
    ]) {
      sh.setFloat(i++, v);
    }
    return _risoFilter = ui.ImageFilter.shader(sh);
  }

  void setScheme(ControlSchemeId id) => scheme = ControlScheme.create(id, tuning.controls);

  /// Starts the D1 benchmark: the autopilot takes over and drives the route of content/bench.
  /// [ram]: the Tank scene of specs/bench.md v4 (a pile-up of standing cars on the first metres).
  Future<void> startBench({bool ram = false}) async {
    final json = await rootBundle.loadString('${GameAssets.shared}content/bench/${city.id}.json');
    final def = BenchRoute.fromJson(jsonDecode(json) as Map<String, Object?>);
    _benchRoute = ram ? 'ram' : def.id;
    _ramBench = ram;
    _ramFirst = -1;
    // Measuring ignores the player's traffic switch (specs/traffic.md v8): the same traffic always.
    trafficSwitch.ignoreUser = true;
    final route = resolveRoute(city.graph, def);
    final p = pilot = Autopilot(route, tuning)..start(drive);
    if (ram) {
      drive.traffic?.solid = true;
      drive.trams?.solid = true;
      drive.ram.flyingMax = 0;
      _ramPile(route);
    }
    drive.beforeStep = (step) {
      p.step(drive, drive.input, step);
      // 25 m/s into the pile (specs/bench.md v4): boost until then, the autopilot steers.
      if (ram && !p.finished) drive.input.boost = drive.car.speed < 25;
    };
    camera.snap(drive.car.x, drive.car.y, drive.car.heading, tuning);
    await streamer.preload(drive.car.x, drive.car.y, drive.car.heading);
    _benchMs.clear();
    _benchClock = 0;
    benchResult.value = null;
    benchProgress.value = 0;
  }

  bool _ramBench = false;
  double _ramFirst = -1;

  /// Tank scene (specs/bench.md v4): max_flying + 3 standing cars ahead on the route, three rows.
  void _ramPile(RoutePath route) {
    final tr = drive.traffic;
    if (tr == null) return;
    tr.reset();
    final n = tuning.ram.maxFlying + 3;
    for (var i = 0; i < n; i++) {
      final row = i % 3, k = i ~/ 3;
      final q = route.at(60 + k * 18.0);
      final side = (row - 1) * 5.0;
      final x = q.x - math.sin(q.dir) * side, y = q.y + math.cos(q.dir) * side;
      final hit = city.graph.nearest(x, y, maxDist: 60, where: (e) => e.kept);
      if (hit == null) continue;
      final c =
          tr.addCar(hit.edge.index, 1, hit.t * hit.edge.length, 0) ??
          tr.addCar(hit.edge.index, -1, (1 - hit.t) * hit.edge.length, 0);
      if (c == null) continue;
      tr.setPose(c, x, y, q.dir);
      c.blocking = true;
    }
  }

  void _benchFrame(double dt) {
    final p = pilot;
    if (p == null || benchResult.value != null) return;
    _benchClock += dt;
    if (_ramBench) {
      // Measured for 6 s from the first launch (specs/bench.md v4).
      if (_ramFirst < 0 && drive.ram.launches > 0) _ramFirst = _benchClock;
      if (_ramFirst >= 0) _benchMs.add(dt * 1000);
      final done = (_ramFirst >= 0 && _benchClock - _ramFirst >= 6) || p.finished || _benchClock > 30;
      if (!done) {
        benchProgress.value = _ramFirst < 0 ? 0 : (_benchClock - _ramFirst) / 6;
        return;
      }
      debugPrint('bench ram: flying_max ${drive.ram.flyingMax}');
    } else {
      if (_benchClock >= tuning.bench.warmupS) _benchMs.add(dt * 1000);
      if (!p.finished) {
        benchProgress.value = p.s / p.route.length;
        return;
      }
    }
    final s = frameStats(_benchMs);
    double r(double v, int d) => (v * math.pow(10, d)).round() / math.pow(10, d);
    benchResult.value = BenchResult(
      client: 'flutter',
      route: _benchRoute,
      device: '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      completed: true,
      durationS: r(_benchClock, 1),
      frames: _benchMs.length,
      fpsAvg: r(s.fpsAvg, 1),
      fps1low: r(s.fps1Low, 1),
      frameMsP50: r(s.p50, 2),
      frameMsP99: r(s.p99, 2),
      firstFrameMs: firstFrameMs.toDouble(),
      memoryMb: r(ProcessInfo.currentRss / 1e6, 0),
      respawns: p.respawns,
      date: DateTime.now().toUtc().toIso8601String(),
    );
    benchProgress.value = null;
    drive.beforeStep = null;
    pilot = null;
    trafficSwitch.ignoreUser = autoBench;
    if (_ramBench) {
      _ramBench = false;
      drive.traffic?.solid = true;
      drive.trams?.solid = true;
    }
  }

  /// A context button with priority ("Zvednout", specs/booths.md): while true, the car button hides.
  bool Function()? carActionYield;

  /// Seconds the "test drive over" toast stays (specs/testdrive.md "Konec"); set when the timer ran out.
  double testDriveOverS = 0;

  /// The context button: switch to the parked car, or open the garage (the UI shows the list).
  void boardCandidate() {
    final p = fleet.boardTarget;
    if (hud.value.carAction == CarAction.board && p != null && fleet.parked.contains(p)) fleet.board(p);
  }

  /// Open overlays (specs/pause.md): while any is open the simulation and the game clock stand.
  final pauseOverlays = OverlayRegistry();

  /// True while an overlay pauses the game; paused frames give every simulation and clock dt 0.
  bool get worldPaused => pauseOverlays.isPaused;
  bool _wasPaused = false;

  /// World time step of this frame: the real dt, or 0 while [worldPaused].
  /// World dt of a frame (specs/drive.md v7 "Snímek a pevný krok"): 0 in a pause, at most
  /// `drive.max_frame_dt_s`, so a hitch slows the world instead of skipping it.
  double worldDt(double dt) => worldPaused ? 0 : math.min(dt, tuning.drive.maxFrameDtS);

  /// The HUD "Hop" button (specs/hop.md).
  bool hop() => !worldPaused && drive.startHop();

  /// "Na silnici" (specs/flow.md "Ručně"): the HUD button and the pause menu (the phone home screen,
  /// which pauses the game itself). Free, counted as stuck; not during a rescue move.
  bool toRoad() => drive.flow.animT == 0 && drive.toRoad();

  void respawn() {
    police.clearRoadblock(); // specs/roadblock.md: a respawn drops the roadblock
    drive.spawn(city.startX, city.startY, city.startHeading);
    camera.snap(drive.car.x, drive.car.y, drive.car.heading, tuning);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _size = ui.Size(size.x, size.y);
  }

  /// Keyboard devices (specs/controls.md v4: desktop platforms) draw the touch pads only after the
  /// first touch; phones and tablets draw them from the start.
  bool touchSeen = !const {
    TargetPlatform.macOS,
    TargetPlatform.windows,
    TargetPlatform.linux,
  }.contains(defaultTargetPlatform);

  // Pointer events arrive from a Listener wrapping the GameWidget.
  void pointerDown(int id, ui.Offset p, {ui.PointerDeviceKind kind = ui.PointerDeviceKind.touch}) {
    if (kind == ui.PointerDeviceKind.touch) {
      touchSeen = true;
      pad.active.value = InputDevice.touch;
    }
    scheme.down(id, (x: p.dx, y: p.dy), _size.width, _size.height);
  }

  void pointerMove(int id, ui.Offset p) => scheme.move(id, (x: p.dx, y: p.dy), _size.width, _size.height);
  void pointerUp(int id) => scheme.up(id);

  /// Errors of the game loop go to the [errorLog] (specs/diag.md); a frame that throws must not
  /// escape, or Flutter's ticker stops rescheduling and the drive stands for good.
  @override
  void update(double dt) {
    try {
      // The frame that ended now (with its render) goes into the breakdown with the real dt.
      // Paused frames (the debug panel itself pauses) are not folded in: the panel shows the drive.
      if (worldPaused) {
        profile.discard();
      } else {
        profile.endFrame(dt, drive.stats.steps, drive.stats.substeps);
      }
      _rawDt = dt;
      quality.frame(dt, measuring: !worldPaused);
      _update(math.min(dt, tuning.drive.maxFrameDtS));
      errorLog.loopOk('update');
    } catch (e, s) {
      errorLog.loopError('update', e, s);
    }
  }

  double _rawDt = 0;

  void _update(double dt) {
    _lastDt = dt;
    final pf = profile;
    var t = pf.now();
    final pause = worldPaused;
    if (pause != _wasPaused) {
      _wasPaused = pause;
      // Resume from zero input (released throttle, no brake): a finger that went down before the
      // overlay opened never reaches the scheme's up event (specs/pause.md).
      if (!pause) scheme = ControlScheme.create(scheme.id, tuning.controls);
    }
    // One step of the controller module before the drive step (specs/gamepad.md "Ve hře"); the
    // benchmark autopilot ignores the controller.
    final mode = padMode(pauseOverlays.open);
    if (pilot == null) pad.step(dt, mode, hop: hop);
    final input = drive.input;
    if (pause) {
      input.reset();
    } else if (pilot == null) {
      // Touch, keyboard and controller composed in one place (specs/controls.md v5).
      _touchInput.reset();
      scheme.update(_touchInput);
      _keyInput.reset();
      _keyboard(_keyInput);
      composeInput(input, [_touchInput, _keyInput, pad.input]);
      inputHook?.call(input);
    }
    t = pf.lap(FrameSection.input, t);
    final stepDt = worldDt(dt);
    if (!pause) {
      drive.update(stepDt);
      // A pushed parked car is drawn where its body is after this step, not up to the HUD tick
      // later (D4, plan 09: the 3D views drew it up to a metre off its collision body).
      fleet.syncPoses();
      final ds = drive.stats;
      pf
        ..add(FrameSection.box2d, ds.box2dUs)
        ..add(FrameSection.traffic, ds.trafficUs)
        ..add(FrameSection.trams, ds.tramsUs)
        ..add(FrameSection.drive, ds.driveUs);
      t = pf.now();
      final car = drive.car;
      if (!identical(car, _uturnCar)) {
        _uturnCar = car;
        _uturnTurns = car.uturn.turns;
        _donutShown = car.uturn.donuts;
      } else {
        if (car.uturn.turns != _uturnTurns) {
          _uturnTurns = car.uturn.turns;
          onUturn?.call();
        }
        if (car.uturn.lap >= 1 && car.uturn.donuts != _donutShown) {
          _donutShown = car.uturn.donuts;
          onDonut?.call();
        }
      }
      final hint = boostHint;
      if (hint != null && pilot == null) {
        final e = hint.step(stepDt, drive.car.speed, input.boost);
        if (e != null) onBoostHint?.call(e);
      }
      final uh = uturnHint;
      if (uh != null && pilot == null) {
        final u = car.uturn;
        final e = uh.step(stepDt, input.handbrake, car.speed, u.phase == 'spin' || u.turns > 0);
        if (e != null) onUturnHint?.call(e);
      }
      if (pilot == null &&
          throttleHint.step(
            stepDt,
            pad: mode == 'drive' && pad.active.value == InputDevice.gamepad,
            speed: car.speed,
            throttle: input.throttle,
            brake: input.brake,
            boost: input.boost,
          )) {
        onThrottleHint?.call();
      }
      police.update(stepDt);
      _policeClock += stepDt;
      // Test drive countdown in game time (specs/testdrive.md "Odpočet").
      if (fleet.tickTest(stepDt)) testDriveOverS = tuning.nav.toastS;
    }
    if (testDriveOverS > 0) testDriveOverS -= dt;
    if (audioHook case final hook?) {
      final c = drive.car;
      hook(
        EngineAudioFrame(
          carId: c.spec.id,
          carClass: c.spec.class_,
          topSpeed: c.spec.topSpeed,
          steps: pause ? 0 : drive.stats.steps,
          paused: pause,
          action: audioAction(
            forwardSpeed: c.forwardSpeed,
            accel: c.accel,
            power: c.spec.power * c.powerScale,
            fullThrottle: fullThrottle(input, tuning.drive),
            rearSlip: c.rearSlip,
            braking: c.braking,
            surface: c.layer == 0 ? drive.surface.name : 'asphalt',
          ),
          impacts: pause ? const [] : List.of(drive.ram.impacts),
        ),
      );
    }
    drive.ram.impacts.clear();
    t = pf.lap(FrameSection.police, t);
    // Spolu measures its own part (coop); the rest of the hooks is "hooks".
    final coop0 = pf.cur(FrameSection.coop);
    // New chunks: their facades and roofs a little at a time (specs/citylook.md).
    data.facades?.warm(basePalette.sunX, basePalette.sunY, budgetUs: 1200);
    afterUpdate?.call(dt);
    t = pf.lap(FrameSection.hooks, t);
    pf.add(FrameSection.hooks, -(pf.cur(FrameSection.coop) - coop0));
    if (!pause) _benchFrame(dt);
    final car = drive.car;
    _hookDrove = cameraHook?.call(dt) ?? false;
    if (!_hookDrove) {
      camera.follow(car.x, car.y, car.heading, car.speed, dt, tuning, reversing: car.forwardSpeed < -0.5);
    }
    // Look with the right stick (specs/camera.md v4): only while driving; an overlay, a Camera
    // shot and the autopilot straighten it.
    if (_hookDrove || pilot != null || mode != 'drive') {
      camera.resetLook();
    } else {
      final st = pad.state;
      pad.look.update(
        camera,
        lookView,
        rx: st.rx,
        ry: st.ry,
        back: st.lookBack,
        dt: dt,
        l: tuning.gamepad.look,
        invertY: gamepad.prefs.invertY,
      );
    }
    _followRelief(dt);
    t = pf.lap(FrameSection.camera, t);
    // Streaming may finish loading chunks while paused.
    streamer.update(car.x, car.y, car.heading);
    t = pf.lap(FrameSection.stream, t);
    if (!_size.isEmpty && !pause && perf.on(PerfSwitch.peds)) {
      // specs/quality.md v2 `peds_every`: every n-th frame with the dt of the skipped ones.
      _pedsDt += stepDt;
      if (++_pedsFrame >= quality.current.pedsEvery) {
        _pedsFrame = 0;
        peds.update(
          _pedsDt,
          // Flying cars of the tank too (specs/pedestrians.md v3, specs/ram.md).
          [CarPose.of(car), ...?pedPeers?.call(), ...ramPedCars(drive)],
          camera.visibleRadius(_size, tuning),
          night: night,
        );
        _pedsDt = 0;
      }
    }
    t = pf.lap(FrameSection.peds, t);

    _frames++;
    // The FPS overlay shows the real frame time, not the one cut to drive.max_frame_dt_s.
    _frameAcc += _rawDt;
    _prepAcc += renderer.stats.buildingPrepMicros / 1000;
    _prepN++;
    if (_frameAcc >= 0.5) {
      _fps = _frames / _frameAcc;
      _frameMs = _frameAcc * 1000 / _frames;
      _frames = 0;
      _frameAcc = 0;
    }
    _hudTimer += dt;
    if (_hudTimer >= 0.1) {
      final action = fleet.action(pause ? 0 : _hudTimer);
      _hudTimer = 0;
      if (!pause) fleet.update();
      final edge = drive.layers.edge;
      final (gradePct, altitudeM) = _reliefHud();
      hud.value = HudState(
        gradePct: gradePct,
        altitudeM: altitudeM,
        quality: quality.label,
        perfTop: [for (final s in profile.ranked().take(tuning.diag.perfTop)) (s, profile.avgMs[s.index])],
        steps: profile.stepsAvg.ceil(),
        bodies: bodyCount,
        street: edge?.name ?? '',
        // Inside a named park the park replaces the district (specs/nature.md).
        district: switch (car.layer == 0 ? city.nature.parkAt(car.x, car.y) : '') {
          '' => city.districtAt(car.x, car.y),
          final park => park,
        },
        speedMps: car.speed,
        layer: car.layer,
        fps: _fps,
        frameMs: _frameMs,
        prepMs: _prepN == 0 ? 0 : _prepAcc / _prepN,
        buildings: renderer.stats.buildings,
        chunks: renderer.stats.chunks,
        nearBorder: _nearBorder(),
        carName: drive.spec.name,
        hopFull: hopCharges(drive.spec),
        hopCharges: drive.hop.charges,
        hopReady: !pause && drive.hopReady,
        flowButton: !pause && pilot == null && drive.flow.buttonShown && drive.flow.animT == 0,
        stuck10: drive.flow.count10(drive.time),
        carAction: (carActionYield?.call() ?? false)
            ? null
            : switch (action) {
                'board' => CarAction.board,
                'garage' => CarAction.garage,
                _ => null,
              },
      );
      _prepAcc = 0;
      _prepN = 0;
      if (pilot == null) passport.update(car.x, car.y, hud.value.district);
    }
    pf.lap(FrameSection.hud, t);
  }

  /// Box2D bodies (specs/diag.md v2): those of the drive world and the parked cars.
  int get bodyCount => drive.bodyCount + fleet.parked.length;

  double _reliefX = double.nan, _reliefY = double.nan;

  /// Relief camera (specs/terrain.md): z_ref follows the ground under the car at rate 2/s (a
  /// teleport snaps it); a short zoom-out (× 1.15 for 0.4 s) at an edge and on a hard landing,
  /// which also shakes.
  void _followRelief(double dt) {
    final rel = renderer.relief;
    if (!rel.on) {
      _shake();
      return;
    }
    mapRelief = rel;
    final car = drive.car, j = drive.jump;
    final moved = !(((car.x - _reliefX).abs() + (car.y - _reliefY).abs()) < 60);
    _reliefX = car.x;
    _reliefY = car.y;
    rel.follow(j.z - j.gap, dt, TerrainSpec.zRefRate, snap: moved);
    double pulse(double t0) {
      final a = (drive.time - t0) / TerrainSpec.zoomOutS;
      return a >= 0 && a < 1 ? math.sin(math.pi * a) : 0;
    }

    camera.zoom = 1 + (TerrainSpec.zoomOut - 1) * math.max(pulse(drive.takeoffAt), pulse(drive.hardLandingAt));
    _shake();
  }

  /// Camera shake of a hard landing (specs/terrain.md) or a heavy tank hit (specs/ram.md): same
  /// mechanism, 0.3 s; with or without relief.
  void _shake() {
    final sh = drive.time - math.max(drive.hardLandingAt, drive.ram.shakeAt);
    if (sh >= 0 && sh < TerrainSpec.shakeS) {
      final amp = 0.8 * (1 - sh / TerrainSpec.shakeS);
      final ms = DateTime.now().millisecondsSinceEpoch.toDouble();
      camera
        ..shakeX = amp * math.sin(ms * 0.09)
        ..shakeY = amp * math.cos(ms * 0.11);
    } else {
      camera
        ..shakeX = 0
        ..shakeY = 0;
    }
  }

  /// Relief HUD (specs/terrain.md): the grade along the direction of travel in % (rounded, only
  /// above 2 %) and the elevation z0 + z / exaggeration; nulls in a flat pack.
  (int?, int?) _reliefHud() {
    final ter = city.terrain;
    if (!ter.enabled) return (null, null);
    final c = drive.car, v = c.body.linearVelocity;
    final sp = v.length;
    final dx = sp > 0.5 ? v.x / sp : math.cos(c.heading), dy = sp > 0.5 ? v.y / sp : math.sin(c.heading);
    final grade = drive.gradX * dx + drive.gradY * dy;
    return (
      grade.abs() > TerrainSpec.hudMinGrade ? (grade * 100).round() : null,
      ter.altitude(drive.jump.z - drive.jump.gap).round(),
    );
  }

  bool _nearBorder() {
    final d = drive.borderDistance();
    return d != null && d < tuning.hud.borderNoticeM;
  }

  /// The view the look works in: a 3D view the device cannot draw is drawn from above.
  CameraView get lookView =>
      isPerspective(_view) && !(scene3d != null && !scene3d!.failed) ? CameraView.topdown : _view;

  /// Keys of a real keyboard only: key events from a controller do not steer (specs/controls.md v5).
  void _keyboard(ControlInput input) {
    final keys = pad.keyboard.pressed;
    bool any(List<LogicalKeyboardKey> k) => k.any(keys.contains);
    if (any([LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.keyA])) input.steer = -1;
    if (any([LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.keyD])) input.steer = 1;
    if (any([LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.keyS])) input.brake = 1;
    if (any([LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.keyW])) input.boost = true;
    if (any([LogicalKeyboardKey.space])) input.handbrake = true;
    // Hop on the J key edge, like client W (specs/hop.md "Ovládání").
    final j = keys.contains(LogicalKeyboardKey.keyJ);
    if (j && !_hopKey) hop();
    _hopKey = j;
  }

  bool _hopKey = false;

  /// Called after the car sank in water and was moved to the road (the loop pays the tow).
  final onTow = <void Function()>[];

  final _bollards = BollardPainter();
  final _natureLabels = NatureLabelPainter();

  /// Water, parks and names of the whole city for the phone Map (specs/nature.md), loaded on first use.
  late final MapNatureSource mapNature = MapNatureSource(city, data.source);

  /// Everything the top view paints flat into the world on layer 0 (tracks, skids, props,
  /// bollards, signals, module marks: route, zones, rings) for the ground marks of the 3D views;
  /// [canvas] is in world metres, y north, around ([x], [y]) within [r].
  void paintGroundMarks(ui.Canvas canvas, double x, double y, double r) {
    // Rails are 3D geometry there (scene3d.dart); the stops stay marks.
    _tramsPainter?.paintStops(canvas, x, y, r);
    paintSkids(canvas, drive.skids, drive.skidZ, drive.car.halfWidth * 0.32, vpX: x, vpY: y, radius: r);
    paintProps(canvas, drive.propsNear(x, y, r), night: night, glow: renderer.palette.nightLook?.lamp);
    _bollards.paint(canvas, drive.zones.bollards, tuning, vpX: x, vpY: y, radius: r);
    final tr = drive.traffic;
    if (tr != null && drive.car.layer >= 0) paintTrafficLights(canvas, tr, x, y, r, tuning.traffic);
    paintWorld?.call(canvas);
    paintLayer?.call(canvas, 0);
  }

  @override
  void render(ui.Canvas canvas) {
    final saves = canvas.getSaveCount();
    try {
      _render(canvas);
      errorLog.loopOk('render');
    } catch (e, s) {
      canvas.restoreToCount(saves);
      errorLog.loopError('render', e, s);
    }
  }

  void _render(ui.Canvas canvas) {
    if (_size.isEmpty) return;
    final pf = profile;
    var t = pf.now();
    ships?.update(drive.time, drive.car.x, drive.car.y);
    final s3 = scene3d;
    if (view3dOn && s3 != null && s3.render(canvas, _size, cockpit: _view == CameraView.cockpit, dt: _lastDt)) {
      t = pf.lap(FrameSection.world3d, t);
      _paintOverlays(canvas);
      pf.lap(FrameSection.overlays, t);
      return;
    }
    camera.view3 = null;
    final car = drive.car;
    final lift = _hopLift();
    final shadow = renderer.palette.shadow;
    renderer.render(
      canvas,
      _size,
      camera,
      playerLayer: car.layer,
      drawOnWater: _drawShips,
      drawDynamic: (c, layer) {
        final r = camera.visibleRadius(_size, tuning);
        _tramsPainter?.paintTracks(c, layer, camera.x, camera.y, r);
        if (layer == 0) {
          paintSkids(c, drive.skids, drive.skidZ, car.halfWidth * 0.32, vpX: camera.x, vpY: camera.y, radius: r);
          paintProps(c, drive.propsNear(car.x, car.y, r), night: night, glow: renderer.palette.nightLook?.lamp);
          _bollards.paint(c, drive.zones.bollards, tuning, vpX: camera.x, vpY: camera.y, radius: r);
          paintParked(
            c,
            fleet.parked.where((p) => (p.x - car.x).abs() < r && (p.y - car.y).abs() < r),
            data.cars,
            tuning,
            shadow: shadow,
            lookOf: parkedLook == null
                ? null
                : (p) => switch (parkedLook!(p)) {
                    final l? => lookPaint(l, tuning.garage, night: night),
                    null => null,
                  },
          );
          paintPedestrians(c, peds);
          paintWorld?.call(c);
          final tr = drive.traffic;
          if (tr != null && car.layer >= 0) {
            paintTrafficLights(c, tr, camera.x, camera.y, r, tuning.traffic);
          }
        }
        final tr = drive.traffic;
        if (tr != null) {
          paintTraffic(c, tr, layer, night: night, tuning: tuning, shadow: shadow);
          paintPolice(
            c,
            tr,
            layer,
            timeS: _policeClock,
            blinkS: tuning.police.lightBlinkS,
            night: night,
            tuning: tuning,
            shadow: shadow,
          );
        }
        final tm = drive.trams;
        if (tm != null) _tramsPainter?.paintTrams(c, tm, layer, night: night, shadow: shadow);
        paintLayer?.call(c, layer);
        final pl = playerLook?.call();
        final look = pl == null ? null : lookPaint(pl, tuning.garage, night: night, layer: car.layer);
        if (lift == null) {
          if (layer == car.layer) {
            // Rescue move (specs/flow.md): the car fades in at its new place over the animation.
            final anim = drive.flow.animT;
            if (anim > 0) c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, 1 - anim / rescueAnimS));
            paintCar(c, car, night: night, shadow: shadow, look: look);
            if (anim > 0) c.restore();
          }
        } else if (layer == 0) {
          if (drive.hop.airborne) {
            paintHopShadow(c, car, lift, shadow: shadow);
          } else {
            final gap = drive.jump.gap, pal = renderer.palette;
            final sl = math.sqrt(pal.sunX * pal.sunX + pal.sunY * pal.sunY);
            paintHopShadow(
              c,
              car,
              lift,
              shadow: shadow,
              scale: shadowScale(gap),
              dx: sl > 1e-6 ? -pal.sunX / sl * gap : 0,
              dy: sl > 1e-6 ? -pal.sunY / sl * gap : 0,
            );
          }
        } else if (layer == 1) {
          // In the air above everything on the ground, buildings included (specs/hop.md).
          paintCar(c, car, night: night, lift: lift, look: look);
        }
      },
    );
    t = pf.lap(FrameSection.world2d, t);
    _paintOverlays(canvas);
    pf.lap(FrameSection.overlays, t);
  }

  void _paintOverlays(ui.Canvas canvas) {
    // The veil of the city's air lies under rain and fog (specs/citylook.md); not in a tunnel.
    if (drive.car.layer >= 0) _airVeil.paint(canvas, _size, renderer.palette.air);
    paintOverWorld?.call(canvas, _size);
    _natureLabels.paint(canvas, _size, city.nature, camera, tuning);
    _streetLabels(canvas);
    paintScreen?.call(canvas, _size);
    _pedBubbles.paint(canvas, _size, peds, camera, tuning);
    // Touch pads: not while the controller is the active device or the HUD is hidden (v5).
    if (touchSeen && pad.active.value != InputDevice.gamepad && !pad.hudHidden.value) {
      paintControls(canvas, _size, scheme, _boostLabel, _handLabel);
    }
  }

  /// Lift and roll of the car while it hops (specs/hop.md "Kreslení"), null on the ground.
  CarLift? _hopLift() {
    final h = drive.hop, t = tuning.hop;
    if (!h.airborne) {
      // A jump off a terrain edge (specs/terrain.md "Skok"): the car rises by the gap over the
      // ground; its shadow stays below, shrinks and slides away from the sun.
      final gap = drive.jump.gap;
      if (!renderer.relief.on || gap < coneJumpGapM) return null;
      final car = drive.car;
      return carLift(car.x, car.y, camera.x, camera.y, gap, 0, tuning);
    }
    final car = drive.car;
    final roll = 2 * math.pi * t.flips * h.t / t.airS;
    return carLift(car.x, car.y, camera.x, camera.y, hopArc(h.t, t.airS, t.heightM), roll, tuning);
  }

  final Map<String, TextPainter> _labels = {};

  /// Street names along the road axis while driving slowly (METROPOLE_PLAN 6.3 step 8).
  void _streetLabels(ui.Canvas canvas) {
    final car = drive.car;
    final h = tuning.hud;
    if (car.speed > h.streetLabelsBelowMps) return;
    final hits = city.graph.near(car.x, car.y, h.streetLabelRadiusM)
      ..removeWhere((h) => !h.edge.kept || h.edge.name.isEmpty || h.edge.drawLayer != car.layer)
      ..sort((a, b) => a.dist.compareTo(b.dist));
    final shown = <String>{};
    for (final hit in hits) {
      if (shown.length >= h.streetLabelsMax || !shown.add(hit.edge.name)) continue;
      final tp = _labels.putIfAbsent(
        hit.edge.name,
        () => TextPainter(
          text: TextSpan(
            text: hit.edge.name.toUpperCase(),
            style: const TextStyle(
              fontSize: Tokens.fontLabel,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w700,
              color: Color(Tokens.colorUiStreetLabel),
              shadows: [Shadow(blurRadius: 3, color: Color(Tokens.colorUiLabelShadow))],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
      );
      // Label at the edge midpoint nearest to the car, rotated along the road, kept upright.
      final p = camera.toScreen(hit.x, hit.y, _size, tuning);
      var a = camera.screenAngle(math.atan2(hit.dirY, hit.dirX));
      while (a > math.pi / 2) {
        a -= math.pi;
      }
      while (a < -math.pi / 2) {
        a += math.pi;
      }
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(a);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  /// Back from the background: the first frames are not measured (specs/quality.md "Klid").
  @override
  void lifecycleStateChange(ui.AppLifecycleState state) {
    super.lifecycleStateChange(state);
    if (state == ui.AppLifecycleState.resumed) {
      quality.settle();
      // Controllers may have come or gone in the background (specs/gamepad.md "Připojení").
      unawaited(gamepad.resumed());
    }
  }

  @override
  void onRemove() {
    settings.removeListener(_applySettings);
    quality.removeListener(_applyQuality);
    perf.removeListener(_applyQuality);
    scene3d?.dispose();
    pad.dispose();
    streamer.dispose();
    police.dispose();
    drive.dispose();
    super.onRemove();
  }
}

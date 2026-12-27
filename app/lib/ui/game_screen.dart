import 'dart:async';
import 'dart:convert';

import 'package:drive_core/drive_core.dart';
import 'package:flame/game.dart';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, TimingsCallback;
import 'package:flutter/services.dart';
import 'package:mg_api/mg_api.dart' show artCity;
import 'package:npc_dialogue/npc_dialogue.dart';
import 'package:shared_gen/shared_gen.dart';
import 'package:world_engine/core.dart' show chunkPath;

import '../booths/booths_controller.dart';
import '../booths/booths_layer.dart';
import '../cities/cities.dart';
import '../cities/city_library.dart';
import '../cities/passport_percent.dart';
import '../appicon/settings_screen.dart' show settingsSections;
import '../audio/engine_audio.dart' show engineAudio;
import '../audio/sound_settings.dart' show soundSettings;
import '../coop/coop_controller.dart';
import '../coop/coop_env.dart';
import '../coop/coop_install.dart';
import '../coop/coop_social.dart' show coopRaceInvite;
import '../coop/coop_layer.dart';
import '../game/boost_hint_store.dart';
import '../gamepad/gamepad_service.dart';
import '../gamepad/input_mix.dart';
import '../gamepad/pad_drive.dart';
import '../gamepad/pad_overlay.dart';
import '../gamepad/pad_ui.dart';
import '../game/camera_view.dart';
import '../game/perf_probe.dart';
import '../diag/error_log.dart';
import '../diag/error_ui.dart';
import '../diag/perf_switches.dart';
import '../game/metropole_game.dart';
import '../game/pause.dart';
import '../game/stuck_log.dart';
import '../garage/garage_controller.dart';
import '../garage/test_drive_hud.dart';
import '../l10n/app_localizations.dart';
import '../loop/loop_controller.dart';
import '../loop/loop_layer.dart';
import '../loop/save_store.dart';
import '../main.dart' show appClock;
import '../phone/nav_hud.dart';
import '../phone/phone_controller.dart';
import '../phone/phone_sheet.dart';
import '../photo/photo_controller.dart';
import '../photo/photo_layer.dart';
import '../shops/shops_controller.dart';
import '../shops/shops_layer.dart';
import '../drift/drift_controller.dart';
import '../firstrun/intro_card.dart';
import '../firstrun/intro_gate.dart';
import '../firstrun/intro_store.dart';
import '../firstrun/load_progress.dart';
import '../drift/drift_hud.dart';
import '../minigames/world_hud.dart';
import '../race/race_controller.dart';
import '../race/race_hud.dart';
import '../sprint/sprint_controller.dart';
import '../sprint/sprint_hud.dart';
import '../taxi/taxi_controller.dart';
import '../taxi/taxi_hud.dart';
import '../telemetry/telemetry.dart';
import '../travel/fast_travel.dart';
import '../radio/radio_controller.dart';
import '../radio/radio_screen.dart';
import '../weather/weather_controller.dart';
import '../weather/weather_layer.dart';
import '../travel/fast_travel_layer.dart';
import 'garage_sheet.dart';
import 'hud.dart';
import 'passport.dart';
import 'police_hud.dart';
import 'tuning_panel.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    this.city = CityId.nyc,
    this.car = CarId.m0Coupe,
    this.from,
    this.intro,
    this.noIntro = false,
  });

  final CityId city;
  final CarId car;

  /// Where the closed first run card is remembered (specs/firstrun.md); null = `intro.json`.
  final IntroStore? intro;

  /// No first run card: automated runs and deep links (the F counterpart of W `?nointro` & co.).
  final bool noIntro;

  /// The city the player travelled from; a failed load offers the way back (specs/cities.md).
  final CityId? from;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final Future<MetropoleGame> _game = _load();
  ControlSchemeId _scheme = ControlSchemeId.a;
  PhoneController? _phone;
  // Loop glue and the save (specs/loop.md, specs/save.md): read before the first frame.
  LoopController? _loop;
  LoopController? _finesWired;
  TaxiController? _taxi;
  DriftController? _drift;
  SprintController? _sprint;
  // Races (specs/raceworld.md, M28-R2): alone against the computer.
  RaceController? _race;
  BoothsController? _booths;
  FastTravelController? _fastTravel;
  PhotoController? _photo;
  ShopsController? _shops;
  WeatherController? _weather;
  GarageController? _garage;
  // Spolu (specs/coop.md, M8-S6): off without COOP_SERVER in the build.
  CoopController? _coop;
  FileKeyStore? _coopStore;
  Widget Function(BuildContext)? _coopSettings;
  VoidCallback? _coopUninstall;
  final SaveStore _store = FileSaveStore();
  final CityStore _cities = FileCityStore();
  final BoostHintStore _boostHints = FileBoostHintStore();
  int _boostHintShown = 0;
  final BoostHintStore _uturnHints = FileBoostHintStore.uturn();
  int _uturnHintShown = 0;
  Object? _saved;
  DialogueSession? _npc;
  bool _hasBench = false;
  bool _leaving = false;
  bool _shown = false;
  // First run (specs/firstrun.md): the loading percent until the first frame, then the intro card.
  final ValueNotifier<int> _loadPct = ValueNotifier(0);
  late final LoadProgress _progress = LoadProgress(onChange: (p) => _loadPct.value = p);
  late final IntroStore _intro = widget.intro ?? FileIntroStore();
  IntroGate? _introGate;
  // Car radio (specs/radio.md): play / duck / pause from this game's overlays and phone app.
  VoidCallback? _radioSync;
  // Frame breakdown (specs/diag.md v2): Flutter's frame timings and the radio switch.
  TimingsCallback? _timings;
  final VoidCallback _radioSwitch = _applyRadioSwitch;

  static void _applyRadioSwitch() {
    radio.suspended = !perfSwitches.on(PerfSwitch.radio);
    engineAudio.suspended = !perfSwitches.on(PerfSwitch.audio);
  }

  MetropoleGame? _radioGame;
  // Controller (specs/gamepad.md "Ve hře"): the Settings block and the connection hooks.
  Widget Function(BuildContext)? _padSettings;
  VoidCallback? _padConnected;
  VoidCallback? _padDisconnected;

  /// Reports the screen to the anonymous statistics (specs/telemetry.md); set once per screen.
  VoidCallback? _telemetryScreen;

  @override
  void initState() {
    super.initState();
    // NPC portraits follow the city of this screen (specs/art.md v4 "Portréty podle města"); a
    // city switch replaces the screen, so the new one takes over here. Not reset on dispose: the
    // old screen is disposed after the new one started.
    artCity = widget.city.id;
    // Camera view (specs/camera.md): the high view widens the rig; a change applies at once.
    cameraViews.addListener(_applyCamera);
    _applyCamera();
  }

  void _applyCamera() => _game.then((g) => g.view = cameraViews.shown, onError: (_) {});

  @override
  void dispose() {
    cameraViews.removeListener(_applyCamera);
    perfSwitches.removeListener(_radioSwitch);
    if (_timings case final t?) SchedulerBinding.instance.removeTimingsCallback(t);
    if (_radioSync case final f?) {
      _radioGame?.pauseOverlays.removeListener(f);
      _phone?.removeListener(f);
    }
    if (_radioGame case final g? when g.audioHook != null) {
      g.audioHook = null;
      engineAudio.standBy();
    }
    // A game that never reached the GameWidget (still loading) is released when it arrives; a shown
    // one is released by the GameWidget (onRemove: streamer, police, physics).
    if (!_shown) _game.then((g) => g.onRemove(), onError: (_) {});
    _loop?.save();
    if (_coopSettings != null) settingsSections.remove(_coopSettings);
    if (_padSettings != null) settingsSections.remove(_padSettings);
    gamepad.onConnected.remove(_padConnected);
    gamepad.onDisconnected.remove(_padDisconnected);
    _race?.dispose();
    _coopUninstall?.call();
    if (identical(coopRaceInvite, _race?.invite)) coopRaceInvite = null;
    _coop?.dispose();
    _weather?.dispose();
    _garage?.dispose();
    _shops?.dispose();
    _photo?.dispose();
    _fastTravel?.dispose();
    _booths?.dispose();
    _loop?.dispose();
    _taxi?.dispose();
    TaxiGame.startInCity = null;
    _drift?.dispose();
    _sprint?.dispose();
    WorldCardGame.startInCity.clear();
    _phone?.dispose();
    _loadPct.dispose();
    super.dispose();
  }

  Future<MetropoleGame> _load() async {
    final assets = await GameAssets.load(widget.city, widget.car, wrap: (s) => ProgressSource(s, _progress));
    cityLibrary.configure(assets.tuning.cityBundles);
    // The last city is written on every city start, after its pack loaded (specs/cities.md).
    unawaited(_cities.write(widget.city.id));
    _hasBench = await _assetExists('${GameAssets.shared}content/bench/${widget.city.id}.json');
    _saved = await _store.read(widget.city.id);
    _boostHintShown = await _boostHints.read();
    _uturnHintShown = await _uturnHints.read();
    _coopStore = await FileKeyStore.load();
    _npc = await ensureDialogueSession(
      assets.tuning,
      city: widget.city.id,
    ).then<DialogueSession?>((s) => s, onError: (_) => null);
    final introSeen = widget.noIntro || await _intro.seen();
    final game = MetropoleGame(assets);
    // The first preload's own chunk and ring join the total from the manifest (specs/firstrun.md).
    final car = game.drive.car;
    _progress.announceChunks(game.streamer.wanted(car.x, car.y, car.heading), {
      for (final c in game.city.manifest.chunks) chunkPath(c.x, c.y): c.bytes,
    });
    await game.preload();
    _progress.stop();
    // The intro card pauses the game from its first frame like the overlays of specs/pause.md.
    installPerfProbe(game);
    if (!autoBench && !raceJoinDefine && shouldShowIntro(skip: widget.noIntro, seen: introSeen)) {
      _introGate = IntroGate(_intro, game.pauseOverlays)..open();
    }
    return game;
  }

  static Future<bool> _assetExists(String path) async {
    try {
      return (await AssetManifest.loadFromAssetBundle(rootBundle)).listAssets().contains(path);
    } catch (_) {
      return false;
    }
  }

  /// Travel app (specs/cities.md): close the phone, save this city as on pause, then replace the
  /// screen with the chosen city; dispose releases this game. A running loop is dropped unscored.
  Future<void> _travel(CityId to) async {
    if (_leaving || to == widget.city || !cityLibrary.playable(to)) return;
    _leaving = true;
    _phone?.close();
    _booths?.clear(); // the booth offer does not travel (specs/booths.md "Bonus")
    await switchCity(widget.city, to, saveCurrent: () => _loop?.save() ?? Future.value());
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(city: to, car: widget.car, from: widget.city),
      ),
    );
  }

  /// Closes the intro card: remembered on the device, the game goes on; another city switches to it
  /// like the Travel app (specs/firstrun.md).
  void _closeIntro(CityId? target) {
    final gate = _introGate;
    if (gate == null || !gate.isOpen) return;
    final to = gate.close(target);
    setState(() {});
    if (to != null) unawaited(_travel(to));
  }

  Future<int> _passportPercent(MetropoleGame game, CityId c) => c.id == game.city.id
      ? Future.value(game.passport.result.percent)
      : cityPassportPercent(c, _store, game.tuning).then((p) => p, onError: (_) => 0);

  /// Gallery: teleport to the taxi stand and start the shift there.
  void _startTaxi(MetropoleGame game, LoopController loop) {
    final s = game.city.spots.items.where((s) => s.minigame == MinigameId.taxi.id).firstOrNull;
    if (s == null) return;
    game.drive.spawn(s.parkX / 10, s.parkY / 10, s.parkHeading.toDouble());
    game.camera.snap(game.drive.car.x, game.drive.car.y, game.drive.car.heading, game.tuning);
    loop.start(s.id);
  }

  /// Gallery: moves the car to the first spot of a world minigame and starts it there.
  void _startAtSpot(MetropoleGame game, LoopController loop, MinigameId id) {
    final s = game.city.spots.items.where((s) => s.minigame == id.id).firstOrNull;
    if (s == null) return;
    game.drive.spawn(s.parkX / 10, s.parkY / 10, s.parkHeading.toDouble());
    game.camera.snap(game.drive.car.x, game.drive.car.y, game.drive.car.heading, game.tuning);
    loop.start(s.id);
  }

  RaceController _installRace(MetropoleGame game, PhoneController phone, LoopController loop) {
    // Spolu races (specs/raceworld.md v2): through the coop client while it is switched on.
    final r = RaceController(
      game,
      phone,
      loop,
      coop: () {
        final c = _coop;
        return c != null && c.on ? c.client : null;
      },
    );
    // v9 (M28-R5): INVITE_RACE in the signal wheel carries a track and announces like the button.
    coopRaceInvite = r.invite;
    registerPhoneApp(PhoneAppId.races, (context, phone) {
      r.appOpened();
      return RacesAppScreen(race: r);
    });
    RaceController.loadTracks(game).then((ts) {
      if (_race != r) return;
      r.tracks = ts;
      r.debugStart();
      if (mounted) setState(() {});
    });
    return r;
  }

  /// The controller in this game (specs/gamepad.md "Ve hře"): the Settings block, the actions, the
  /// context buttons X / Y report into (the same conditions their layers draw them by) and the
  /// connection (toast; a disconnect past the grace pauses with the phone and shows the HUD).
  void _wirePad(
    MetropoleGame game,
    PhoneController phone, {
    required RaceController race,
    required LoopController loop,
    required BoothsController booths,
    required FastTravelController travel,
    required PhotoController photo,
    required ShopsController shops,
    required Future<void> Function() openGarage,
    required VoidCallback openPassport,
  }) {
    gamepad.graceS = game.tuning.gamepad.disconnectGraceS;
    final ps = _padSettings = gamepadSettings(game.tuning);
    settingsSections.insert(settingsSections.contains(soundSettings) ? 1 : 0, ps);
    final pad = game.pad;
    pad
      ..onHorn = (() => coopPadHorn?.call())
      ..onAction = ((a) => _padAction(game, phone, a, openPassport: openPassport))
      ..onScroll = padOverlays.scroll
      ..onAnalog = padOverlays.analog;
    // The overlay focus ring follows the active device (specs/gamepad.md v2 "Rámeček fokusu").
    void device() => padOverlays.device.value = pad.active.value;
    pad.active.addListener(device);
    device();
    pad.context
      ..register(
        CtxKind.boothAnswer,
        () => booths.answerable.value && booths.card.value == null
            ? () {
                if (booths.canAnswer()) booths.answer();
              }
            : null,
      )
      ..register(CtxKind.photo, () => photo.mode == null && photo.openable.value ? photo.tryOpen : null)
      ..register(CtxKind.shop, () => shops.here.value != null && shops.card.value == null ? shops.tryOpen : null)
      ..register(CtxKind.raceTrack, () => race.canToTrack ? () => race.toTrack() : null)
      ..register(
        CtxKind.raceAnnounce,
        () => race.markerTrack >= 0 && race.session == null && race.results.value == null
            ? () => race.announce(race.markerTrack, race.lastCollisions)
            : null,
      )
      ..register(CtxKind.play, () {
        final spot = loop.playSpot.value;
        return spot != null && loop.outcome.value == null ? () => loop.start(spot.id) : null;
      })
      ..register(CtxKind.car, () {
        final a = game.hud.value.carAction;
        if (a == null) return null;
        return () => a == CarAction.board ? game.boardCandidate() : unawaited(openGarage());
      })
      ..register(
        CtxKind.travel,
        () => travel.metroHere.value != null && travel.metroCard.value == null && travel.cut.value == null
            ? travel.openMetro
            : null,
      )
      ..register(CtxKind.toRoad, () => game.hud.value.flowButton ? () => game.toRoad() : null);
    final on = _padConnected = () => phone.showToast(MessageKey.gamepadConnected);
    final off = _padDisconnected = () {
      phone.showToast(MessageKey.gamepadDisconnected);
      // Nothing stays held, the HUD is back and the car does not drive on without a driver.
      pad
        ..reset()
        ..hudHidden.value = false
        ..active.value = InputDevice.touch;
      if (!game.worldPaused) phone.open();
    };
    gamepad.onConnected.add(on);
    gamepad.onDisconnected.add(off);
  }

  /// Edge actions of the controller (specs/gamepad.md "Akce jízdy", "Překryv"). Overlay actions go
  /// to the top [PadOverlay] first (specs/gamepad.md v2 "Překryvy ovladačem"); without one `close`
  /// and `back` close the phone or the top route.
  void _padAction(MetropoleGame game, PhoneController phone, String a, {required VoidCallback openPassport}) {
    if (_overlayActions.contains(a) && padOverlays.handle(a)) return;
    switch (a) {
      case 'ctx1' || 'ctx2':
        final v = game.pad.context.visible();
        final i = a == 'ctx1' ? 0 : 1;
        if (i < v.length) {
          v[i]();
        } else if (a == 'ctx2') {
          phone.open(PhoneAppId.map);
        }
      case 'view_next' || 'view_prev':
        unawaited(a == 'view_next' ? cameraViews.next() : cameraViews.prev());
        // The HUD may be hidden: the name of the view as a toast (specs/camera.md v4).
        phone.showToast(cameraViewKey(cameraViews.shown));
      // v2: the d-pad has no "off" position, X switches the radio (specs/radio.md "UI").
      case 'radio_next' || 'radio_prev':
        radio.padStep(a == 'radio_next' ? 1 : -1);
      case 'radio_toggle':
        radio.padToggle();
      case 'daynight':
        setState(() => game.setNight(!game.night));
      case 'passport':
        openPassport();
      case 'phone':
        phone.open();
      case 'hud':
        game.pad.hudHidden.value = !game.pad.hudHidden.value;
      case 'back' when phone.isOpen && phone.app != null:
        phone.launch(null);
      case 'close' || 'back':
        if (phone.isOpen) {
          phone.close();
        } else {
          unawaited(Navigator.of(context).maybePop());
        }
    }
  }

  void _setSettings(MetropoleGame game, LoopSettings s) {
    _scheme = ControlSchemeId.values.firstWhere((c) => c.name == s.scheme, orElse: () => ControlSchemeId.a);
    game.setScheme(_scheme);
    game.setNight(s.night);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: const Color(Tokens.colorUiBackground),
      body: FutureBuilder<MetropoleGame>(
        future: _game,
        builder: (context, snap) {
          if (snap.hasError) {
            final back = widget.from;
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l.loadFailed('${snap.error}'), style: const TextStyle(color: Color(Tokens.colorUiText))),
                    if (back != null)
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Color(Tokens.colorUiText)),
                        onPressed: () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute<void>(
                            builder: (_) => GameScreen(city: back, car: widget.car),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }
          final game = snap.data;
          if (game != null && game.firstFrameMs == 0) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (game.firstFrameMs == 0) game.firstFrameMs = appClock.elapsedMilliseconds;
            });
          }
          if (game == null) {
            return Center(
              child: ValueListenableBuilder<int>(
                valueListenable: _loadPct,
                builder: (context, pct, _) => Text(
                  l.loadingProgress(widget.city.name, pct),
                  style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
                ),
              ),
            );
          }
          _shown = true;
          final phone = _phone ??= PhoneController(game)
            ..onTravel = _travel
            ..passportPercent = ((c) => _passportPercent(game, c));
          if (_radioSync == null) {
            // The radio switch of specs/diag.md v2 before the radio may start its synth.
            _applyRadioSwitch();
            perfSwitches.addListener(_radioSwitch);
            final timings = _timings = (ts) {
              for (final f in ts) {
                game.profile.flutterFrame(
                  f.buildDuration.inMicroseconds / 1000,
                  f.rasterDuration.inMicroseconds / 1000,
                );
              }
            };
            SchedulerBinding.instance.addTimingsCallback(timings);
            radio.attach(game.tuning.radio);
            unawaited(radio.setCity(game.city.id));
            // Engine and tyre sound (specs/audio.md): one per app; this game feeds it every frame.
            engineAudio.attach(game.tuning);
            game.audioHook = engineAudio.frame;
            if (!settingsSections.contains(soundSettings)) settingsSections.insert(0, soundSettings);
            final sync = _radioSync = () => radio.setContext([
              for (final o in game.pauseOverlays.open) o.name,
            ], phone.isOpen ? phone.app?.name : null);
            _radioGame = game;
            game.pauseOverlays.addListener(sync);
            phone.addListener(sync);
            sync();
          }
          // Wall slide and rescue (specs/flow.md, F-069): the road move faces along the GPS route, the
          // phone home screen (the pause menu) has "Na silnici", the debug build logs stuck events.
          // Boost hint (specs/controls.md v2): toast for the active scheme, count kept on the device.
          if (game.boostHint == null) {
            final hint = game.boostHint = BoostHint(game.tuning.controls, _boostHintShown);
            final keyboard = const {
              TargetPlatform.macOS,
              TargetPlatform.windows,
              TargetPlatform.linux,
            }.contains(defaultTargetPlatform);
            // The controller as the active device has its own texts (specs/controls.md v5).
            bool pad() => game.pad.active.value == InputDevice.gamepad;
            game.onBoostHint = (e) {
              unawaited(_boostHints.write(hint.shown));
              if (e == BoostHintEvent.show) {
                phone.showToast(BoostHint.textFor(game.scheme.id, keyboard: keyboard, pad: pad()));
              }
            };
            // U-turn hint (specs/drive.md v4): handbrake held at speed without a turn.
            final uturn = game.uturnHint = UturnHint(game.tuning.drive, _uturnHintShown);
            game.onUturnHint = (e) {
              unawaited(_uturnHints.write(uturn.shown));
              if (e == BoostHintEvent.show) {
                phone.showToast(UturnHint.textFor(game.scheme.id, keyboard: keyboard, pad: pad()));
              }
            };
          }
          // Throttle hint (specs/gamepad.md v2 "Nápověda plynu"): standing with the controller, no R2.
          game.onThrottleHint ??= () => phone.showToast(MessageKey.throttleHintPad);
          // Quick 180 (specs/drive.md v3 "HUD"): "Otočka!" for drive.uturn.toast_s.
          game.onUturn ??= () => phone.showToast(MessageKey.uturnDone, seconds: game.tuning.drive.uturn.toastS);
          // Donut (specs/drive.md v5 "HUD"): "Donut!" after the first full lap.
          game.onDonut ??= () => phone.showToast(MessageKey.donutDone, seconds: game.tuning.drive.donut.toastS);
          if (phone.onToRoad == null) {
            phone.onToRoad = () => game.toRoad();
            game.drive.routeAhead = () {
              final r = phone.nav.ahead();
              return r.length >= 4 ? r : null;
            };
            if (kDebugMode) game.drive.flow.onStuck = StuckLogFile(game.city.id).append;
          }
          final loop = _loop ??= LoopController(
            game,
            phone,
            store: _store,
            npc: _npc,
            saved: _saved,
            settingsGet: () => (scheme: _scheme.name, night: game.night),
            settingsSet: (s) => _setSettings(game, s),
          );
          // Anonymous statistics (specs/telemetry.md): the city, then the screen on every phone and
          // loop change (driving, a minigame, its result card, the phone home screen or an app).
          if (_telemetryScreen == null) {
            final report = _telemetryScreen = () => telemetry.screen(
              screenOf(
                minigame: loop.request.value != null,
                result: loop.outcome.value != null,
                phoneOpen: phone.isOpen,
                app: phone.app,
              ),
            );
            telemetry.cityOpened(widget.city.id, travel: widget.from != null);
            phone.addListener(report);
            loop.addListener(report);
            report();
          }
          // Police fines take cash through the economy (specs/economy.md); wired once per controller.
          if (_finesWired != loop) {
            _finesWired = loop;
            game.police.onFined.add(loop.fine);
          }
          // Taxi: a world minigame the loop starts at the taxi stand (specs/minigames/taxi.md).
          final taxi = _taxi ??= TaxiController(game, phone);
          loop.worldGames[MinigameId.taxi] = taxi;
          TaxiGame.startInCity = () => _startTaxi(game, loop);
          // Drift zone and Sprint A→B: world minigames in the player's own car (specs/minigames/drift.md,
          // sprint.md); the Gallery card moves the car to the spot and starts it.
          final drift = _drift ??= DriftController(game);
          loop.worldGames[MinigameId.drift] = drift;
          final sprint = _sprint ??= SprintController(game, phone);
          loop.worldGames[MinigameId.sprint] = sprint;
          for (final id in [MinigameId.drift, MinigameId.sprint]) {
            WorldCardGame.startInCity[id] = () => _startAtSpot(game, loop, id);
          }
          // Ringing phone booths (specs/booths.md): offer a minigame with a cash bonus.
          final booths = _booths ??= BoothsController(game, phone, loop);
          // Fast travel by metro and taxi (specs/travel.md): stations unlock by passing, the move
          // resets traffic, patrols and pedestrians like a teleport.
          final fastTravel = _fastTravel ??= FastTravelController(game, phone, loop);
          // Photo spots and the Camera (specs/photo.md): after the booths, whose "Zvednout" goes first.
          final photo = _photo ??= PhotoController(game, phone, loop);
          // Shops and bars (specs/shops.md): after the Camera, whose "Foťák" goes first.
          final shops = _shops ??= ShopsController(game, phone, loop);
          // Weather (specs/weather.md): a new module per game, so a city switch starts clear.
          final weather = _weather ??= WeatherController(game);
          // Tuning and cosmetics (specs/garage.md): the garage tabs, the tuned body, the looks.
          final garage = _garage ??= GarageController(game, loop, phone: phone)..shelf = shops.shelf;
          // The garage sheet: from the context button at the spot, or from the phone Garage app
          // anywhere (specs/testdrive.md v2: away from the spot cars appear in place).
          Future<void> openGarage() async {
            // Opening the garage ends a test drive: back in the own car (specs/testdrive.md).
            game.fleet.endTest();
            final here = !game.fleet.atGarage();
            await game.pauseOverlays.hold(
              GameOverlay.garage,
              showGarage(
                context,
                game.fleet,
                shelf: shops.shelf,
                garage: garage,
                testBlocked: loop.inWorldGame,
                here: here,
              ),
            );
            garage.leave();
          }

          garage.openSheet = () {
            phone.close();
            openGarage();
          };
          // Spolu: other people's cars as ghosts, signals, games together (specs/coop.md v7).
          final coop = _coop ??= CoopController(
            game,
            phone,
            store: _coopStore ?? FileKeyStore.memory(),
            look: () => garage.drivesOwn(game.drive.spec.id) ? garage.world.looks(game.drive.spec.id) : null,
          );
          if (_coopSettings == null && coop.allowed) {
            _coopSettings = (context) => CoopSettings(coop: coop);
            settingsSections.add(_coopSettings!);
            coop.playing = () =>
                loop.request.value?.id ??
                loop.worldGames.entries.where((e) => e.value.active).map((e) => e.key).firstOrNull;
            _coopUninstall = installCoopModules(coop, loop);
          }
          // The Passport from the HUD and the controller's Options (pauses like the phone).
          void openPassport() => PassportScreen.open(
            context,
            game.passport,
            game.city.manifest.name,
            AboutInfo.of(game.city),
            city: game.city.id,
            overlays: game.pauseOverlays,
          );
          // Races (specs/raceworld.md): after Spolu, whose layer drawing they chain; tracks from races.pb.
          final race = _race ??= _installRace(game, phone, loop);
          if (_padSettings == null) {
            _wirePad(
              game,
              phone,
              race: race,
              loop: loop,
              booths: booths,
              travel: fastTravel,
              photo: photo,
              shops: shops,
              openGarage: openGarage,
              openPassport: openPassport,
            );
          }
          final view = Stack(
            fit: StackFit.expand,
            children: [
              Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) => game.pointerDown(e.pointer, e.localPosition, kind: e.kind),
                onPointerMove: (e) => game.pointerMove(e.pointer, e.localPosition),
                onPointerUp: (e) => game.pointerUp(e.pointer),
                onPointerCancel: (e) => game.pointerUp(e.pointer),
                child: GameWidget(game: game, autofocus: true),
              ),
              Hud(
                game: game,
                scheme: _scheme,
                camera: cameraViews,
                radioButton: RadioButton(radio: radio),
                onNight: () => setState(() => game.setNight(!game.night)),
                onPhone: phone.toggle,
                onCarAction: (a) async {
                  if (a == CarAction.board) return game.boardCandidate();
                  await openGarage();
                },
                onHop: game.hop,
                onToRoad: () {
                  if (!game.worldPaused) game.toRoad();
                },
                onTuning: () => showTuningPanel(
                  context,
                  game,
                  onScheme: (id) {
                    setState(() => _scheme = id);
                    game.setScheme(id);
                  },
                  onBench: _hasBench ? game.startBench : null,
                  onBenchRam: _hasBench ? () => game.startBench(ram: true) : null,
                  onResetSave: loop.resetSave,
                  onDebugCash: loop.grantDebugCash,
                  weather: weather,
                  extra: [
                    for (final d in race.tracks)
                      (
                        label: '${race.t(MessageKey.raceAnnounce)}: ${race.title(d)}',
                        onTap: () => race.announce(d.index, false, debug: true),
                      ),
                  ],
                ),
                onPassport: openPassport,
              ),
              // Release diagnostics (specs/diag.md): shown while the game loop keeps throwing.
              Positioned(
                top: 0,
                left: 24,
                right: 24,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 96),
                    child: Center(child: LoopErrorBanner(log: errorLog)),
                  ),
                ),
              ),
              PoliceHud(police: game.police),
              NavHud(phone: phone),
              TaxiHud(taxi: taxi),
              TestDriveHud(game: game),
              DriftHud(drift: drift),
              SprintHud(sprint: sprint),
              RaceHud(race: race),
              CoopLayer(coop: coop),
              PhoneLayer(phone: phone),
              LoopLayer(loop: loop),
              BoothsLayer(booths: booths),
              FastTravelLayer(travel: fastTravel),
              PhotoLayer(photo: photo),
              ShopsLayer(shops: shops),
              WeatherLayer(weather: weather),
              RaceOverlayLayer(race: race),
              Positioned(top: 120, left: 0, right: 0, child: RadioToast(radio: radio)),
              PassportOverlay(
                events: game.passportEvent,
                seconds: game.tuning.passport.postcardS,
                city: game.city.id,
                overlays: game.pauseOverlays,
                quiet: () => race.active,
              ),
              _BenchOverlay(game: game),
              if (_introGate?.isOpen ?? false)
                IntroCard(current: widget.city, cities: cityLibrary.playableCities, onClose: _closeIntro),
            ],
          );
          // The pad scope gives the context buttons of every layer their controller letter.
          return PadScope(pad: game.pad, child: view);
        },
      ),
    );
  }
}

/// Progress pill while the benchmark runs, then the result with a copy button (specs/bench.md).
/// Actions of the `overlay` mode the top [PadOverlay] takes.
const _overlayActions = {
  'confirm',
  'back',
  'close',
  'tab_prev',
  'tab_next',
  'nav_up',
  'nav_down',
  'nav_left',
  'nav_right',
};

class _BenchOverlay extends StatelessWidget {
  const _BenchOverlay({required this.game});
  final MetropoleGame game;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([game.benchProgress, game.benchResult]),
      builder: (context, _) {
        final p = game.benchProgress.value;
        final r = game.benchResult.value;
        if (p == null && r == null) return const SizedBox.shrink();
        if (r == null) {
          return SafeArea(
            child: Align(
              alignment: const Alignment(0, -0.82),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(Tokens.colorUiNotice),
                  borderRadius: BorderRadius.circular(Tokens.radiusPill),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Text(
                    l.benchRunning((p! * 100).floor()),
                    style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontNotice),
                  ),
                ),
              ),
            ),
          );
        }
        final text = const JsonEncoder.withIndent('  ').convert(r.toJson());
        return Center(
          child: Container(
            width: 380,
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(Tokens.colorUiSheet),
              borderRadius: BorderRadius.circular(Tokens.radiusButton),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l.benchDone,
                  style: const TextStyle(color: Color(Tokens.colorUiText), fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: SelectableText(
                      text,
                      style: const TextStyle(
                        color: Color(Tokens.colorUiTextMuted),
                        fontSize: Tokens.fontFaint,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.copy, size: 16),
                  label: Text(l.copy),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: text));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.copied)));
                    }
                  },
                ),
                TextButton(onPressed: () => game.benchResult.value = null, child: Text(l.close)),
              ],
            ),
          ),
        );
      },
    );
  }
}

import { Engine } from '@babylonjs/core/Engines/engine';
import type { AbstractEngine } from '@babylonjs/core/Engines/abstractEngine';
import { WebGPUEngine } from '@babylonjs/core/Engines/webgpuEngine';

import { ASSET_BASE_URL } from './config';
import { Autopilot, benchResult } from './drive/autopilot';
import { RamBench } from './drive/ramBench';
import { assignParams, demoParams, isDemo, ogMoment } from './demo/demo';
import { DemoPilot } from './demo/demoPilot';
import { resolveRoute, routeFile } from './drive/route';
import { hillPanel } from './drive/hillPanel';
import { createQuality, Quality, velocityIterations } from './diag/quality';
import { FrameProfile } from './diag/frameProfile';
import { parsePerfOff, PerfSwitches } from './diag/perfSwitches';
import { perfLines, perfOverlayLines, perfPanel } from './diag/perfUi';
import { BoostHint, boostHintKey, readBoostHint, writeBoostHint } from './drive/boostHint';
import { readUturnHint, UturnHint, uturnHintKey, writeUturnHint } from './drive/uturnHint';
import { applyKeys, ControlInput, createScheme, handButton as handButtonRect, SchemeA, SchemeB, SchemeC, type ControlScheme, type ControlSchemeId } from './drive/controls';
import { DriveWorld } from './drive/driveWorld';
import { installFlowHud } from './drive/flowHud';
import { TERRAIN_SPEC } from './drive/slope';
import { t as tr, type Locale, type MessageKey } from './gen/i18n';
import { carIdValues, cityIdNames, cityIdValues, minigameCatalog, type CityId, type MinigameId } from './gen/ids';
import { CarFleet } from './cars/fleet';
import { CarsHud } from './cars/ui';
import { HopHud } from './cars/hopHud';
import { UturnHud } from './drive/uturnHud';
import type { BenchResult, BenchRoute, CarSpec, NpcPack } from './gen/schema';
import { tokens } from './gen/tokens';
import { carPose, PedestrianWorld } from './peds/pedestrians';
import { drawPedBubbles, PedView } from './render/pedView';
import { Tuning } from './gen/tuning';
import { TrafficView } from './render/trafficView';
import { trafficSettings } from './traffic/trafficSettings';
import { parseTrafficOn, TRAFFIC_ON_KEY, TrafficSwitch } from './traffic/trafficSwitch';
import { baseHeight } from './render/geometry';
import { ShipView } from './render/shipView';
import { FarSceneryView } from './render/farScenery';
import { TramView, tramDecker } from './render/tramView';
import type { CarMeshPack } from './render/carShapes';
import { CarShapeScene } from './render/carShapeScene';
import { CockpitBodyView, type BodySources } from './render/cockpitBodies';
import { installPassport } from './passport/hud';
import { overlays, PauseGate } from './pause';
import { WorldView } from './render/worldView';
import { installPhone } from './phone';
import { installPolice } from './police';
import { installBooths } from './booths';
import { installPhoto } from './photo';
import { installShops } from './shops';
import { installWeather } from './weather';
import { installRadio } from './radio';
import { installEngineAudio } from './audio';
import { installGarage } from './garage';
import { installLoop } from './loop';
import { MemorySaveStore } from './loop/store';
import { opponentIndex } from './loop/logic';
import { loadArt, setArtCity } from './art';
import { installTaxi } from './minigames/taxi';
import { installDrift } from './minigames/drift';
import { installSprint } from './minigames/sprint';
import { installTravel } from './travel';
import { installFastTravel } from './travel/fastTravel';
import { cityUrl, pickStartCity, readLastCity, switchCity, writeLastCity } from './travel/cities';
import { chunkPath, HttpPackSource } from './world/citypack';
import { LoadProgress, ProgressSource } from './firstrun/progress';
import { introStore, rememberIntro, shouldShowIntro, showIntro } from './firstrun/intro';
import './firstrun/intro.css';
import { City } from './world/model';
import { ChunkStreamer } from './world/streaming';
import { MapNatureSource } from './phone/mapNature';
import { drawNatureLabels } from './render/natureLabels';
import { treeHitSound } from './render/treeSound';
import { CAMERA_MODES, cameraGlyph, cameraLabelKey, isPerspective, nextCameraMode, prevCameraMode, readCameraMode, TwoFingerTap, writeCameraMode, type CameraMode } from './render/chase';
import { installGamepad, type GamepadFeature } from './gamepad';
import { composeInput } from './gamepad/compose';
import { visibleCtx } from './gamepad/ctx';
import { padModeOf, PadNav } from './gamepad/focus';
import type { GamepadMode } from './gamepad/rules';
import { registerPhoneApp } from './phone';
import { h } from './minigames/dom';
import { AppIconChoice, appIconLinks, appIconSection } from './appicon';
import { installCoop } from './coop';
import { installRace, type RaceApi } from './race';
import type { CarPose } from './peds/pedestrians';
import './appicon/appicon.css';

const params = new URLSearchParams(location.search);
/** ?demo=roadster: the scripted demo shot (specs/bench.md v3 "Demo záběr"). */
const demoMode = isDemo(params);
const locale: Locale = navigator.language.startsWith('cs') ? 'cs' : 'en';
const t = (k: MessageKey, a?: Record<string, string | number>): string => tr(locale, k, a);
const $ = <T extends HTMLElement>(id: string): T => document.getElementById(id) as T;

// App icon (specs/appicon.md): the tab icon follows the remembered mode before anything loads; ?icon= for debug.
const appIcon = new AppIconChoice(params.get('icon'), appIconLinks(document));

// Start city (specs/cities.md "Výchozí město"): ?city → last city → first bundled city.
const lastCity = readLastCity();
const cityId: CityId = pickStartCity(params.get('city'), lastCity, cityIdValues);
/** Where the error screen links back to while the pack is loading (null once it loaded). */
let backCity: CityId | null = lastCity !== null && lastCity !== cityId ? lastCity : null;
/** Download progress of this load; a load error stops it so the error text stays (specs/firstrun.md). */
let loadProgress: LoadProgress | null = null;

const canvas = $<HTMLCanvasElement>('world');
const overlay = $<HTMLCanvasElement>('overlay');
const ctx = overlay.getContext('2d')!;

/** WebGL2 by default; WebGPU only on request (?gpu=webgpu), never required (DUALSTACK 2). */
async function createEngine(): Promise<AbstractEngine> {
  if (params.get('gpu') === 'webgpu' && (await WebGPUEngine.IsSupportedAsync)) {
    const e = new WebGPUEngine(canvas, { antialias: true, adaptToDeviceRatio: true });
    await e.initAsync();
    return e;
  }
  return new Engine(canvas, true, { preserveDrawingBuffer: false, stencil: false, powerPreference: 'high-performance' }, true);
}

async function json<T>(path: string): Promise<T> {
  const res = await fetch(ASSET_BASE_URL + path, { cache: 'no-cache' });
  if (!res.ok) throw new Error(`${path}: HTTP ${res.status}`);
  return (await res.json()) as T;
}

async function main(): Promise<void> {
  // Generated art index (specs/art.md): fetched once; missing = placeholders everywhere. NPC
  // portraits follow the city of this page (v4): a city switch reloads the page with the new one.
  setArtCity(cityId);
  const artReady = loadArt();
  // ?gallery / ?mg=<id>: minigames without the world (specs/minigames/README.md "Galerie").
  // ?skits: NPC dialogue debug list (specs/dialogue.md); the gallery also gets NPC opponents.
  // ?mg=<id> of a world minigame (engine drive, Taxi) opens the world at its spot and starts it there.
  const worldMg = minigameCatalog[params.get('mg') as MinigameId]?.engine === 'drive' ? params.get('mg') : null;
  if (params.has('gallery') || (params.has('mg') && !worldMg) || params.has('skits')) {
    const [{ runGallery }, { runSkits }, { DialogueSession, setDialogueSession }, tuning, npcPack] = await Promise.all([
      import('./minigames/gallery'),
      import('./dialogue/skits'),
      import('./dialogue/session'),
      json<unknown>('content/tuning.json').then((j) => Tuning.fromJson(j)),
      json<NpcPack>('content/npc.json'),
      artReady,
    ]);
    const npc = new DialogueSession(npcPack, tuning.npc, cityId, (Math.random() * 0xffffffff) >>> 0);
    setDialogueSession(npc);
    for (const id of ['world', 'overlay', 'hud', 'loading']) $(id).hidden = true;
    const host = document.createElement('div');
    host.id = 'minigames';
    document.body.append(host);
    if (params.has('skits')) runSkits(host, { locale, t }, npc, params.get('skits'));
    else runGallery(host, { tuning, locale, t }, params, npc, cityId);
    return;
  }
  // ?cars: debug contact sheet of every car shape (specs/cars.md "Kreslení"), without the world.
  if (params.has('cars')) {
    const [{ runCarSheet }, tuning, cars] = await Promise.all([
      import('./cars/sheet'),
      json<unknown>('content/tuning.json').then((j) => Tuning.fromJson(j)),
      Promise.all(carIdValues.map(async (id) => [id, await json<CarSpec>(`content/cars/${id}.json`)] as const)).then((e) => new Map<string, CarSpec>(e)),
      artReady,
    ]);
    for (const id of ['world', 'overlay', 'hud', 'loading']) $(id).hidden = true;
    const host = document.createElement('div');
    document.body.append(host);
    runCarSheet(host, cars, tuning, t);
    return;
  }
  $('loading').textContent = t('loading', { city: cityIdNames[cityId] });
  $('about').textContent = t('aboutMaps');
  const tStart = performance.now();

  const [tuning, cars, source] = await Promise.all([
    json<unknown>('content/tuning.json').then((j) => Tuning.fromJson(j)),
    Promise.all(carIdValues.map(async (id) => [id, await json<CarSpec>(`content/cars/${id}.json`)] as const)).then((e) => new Map<string, CarSpec>(e)),
    HttpPackSource.open(ASSET_BASE_URL, cityId),
    artReady,
  ]);
  // Demo shot (specs/bench.md v3): its city, quiet parameters; a page in another city reloads.
  if (demoMode) {
    const dp = demoParams(params, tuning.demo);
    if (cityId !== tuning.demo.city) {
      location.replace(`${location.pathname}?${dp.toString()}`);
      return;
    }
    assignParams(params, dp);
    $('perf').hidden = true;
  }
  // Download progress in % until the first frame (specs/firstrun.md).
  const progress = new LoadProgress((pct) => {
    $('loading').textContent = t('loadingProgress', { city: cityIdNames[cityId], pct });
  });
  loadProgress = progress;
  const loadSource = new ProgressSource(source.root, progress);
  const city = await City.load(loadSource);
  // ?flat (debug, A/B): drive and draw the pack without its heights (specs/terrain.md flat pack).
  if (params.has('flat')) city.terrain.enabled = false;
  // ?look=0: the picture without the city look (specs/citylook.md "Ladění").
  if (params.get('look') === '0') tuning.look.enabled = false;
  // The pack loaded: remember the city now, not only when leaving it (specs/cities.md).
  if (!demoMode) writeLastCity(cityId);
  backCity = null;
  const engine = await createEngine();
  const demoSpec = demoMode ? cars.get(tuning.demo.car) ?? null : null;
  const drive = new DriveWorld(city, demoSpec ?? cars.get(tuning.cars.startCar)!, tuning);
  // Cars, switching and the garage (specs/cars.md).
  const garageSpot = city.spots.items.find((s) => s.kind === 'garage');
  const fleet = new CarFleet(drive, cars, tuning, garageSpot
    ? { id: garageSpot.id, x: garageSpot.parkX / 10, y: garageSpot.parkY / 10, heading: garageSpot.parkHeading }
    : null);
  // Passport (specs/passport.md); ?passport / ?about open its screens.
  const passport = installPassport(city, tuning.passport, { t }, { root: $('hud'), about: $('about') });
  if (params.has('passport')) passport.openPassport();
  if (params.has('about')) passport.openAbout();

  if (worldMg) {
    const s = city.spots.items.find((x) => x.minigame === worldMg);
    if (s) {
      params.set('spot', s.id);
      params.set('play', s.id);
    }
  }
  // ?spot=<id> puts the player on a spot (DUALSTACK 6.6).
  const spot = city.spots.items.find((s) => s.id === params.get('spot'));
  if (spot) drive.spawn(spot.parkX / 10, spot.parkY / 10, spot.parkHeading);

  const view = new WorldView(engine, city, tuning, drive);
  view.setPackSource(source);
  // Surface textures (specs/style.md v3): the detail maps listed in assets/index.json.
  void artReady.then((ix) => Promise.all([view.loadSurface(ix), view.loadFacades(ix)]));
  // Camera mode (specs/terrain.md "Upřesnění T2"): ?camera=, else the remembered choice, else top-down.
  view.setCameraMode(readCameraMode(params.get('camera')));
  const peds = new PedestrianWorld(city, tuning);
  const pedView = new PedView(view.scene, cityId);
  const trafficView = drive.traffic ? new TrafficView(view.scene, drive.traffic, tuning) : null;
  // Trams (specs/trams.md): drive.trams exposes items, onHit and stops for police and dialogue.
  const tramView = drive.trams ? new TramView(view.scene, drive.trams, tuning, cityId) : null;
  // Heights (specs/terrain.md): trams and pedestrians stand on the terrain or their bridge.
  if (tramView) tramView.terrain = city.terrain;
  // Cockpit (specs/camera.md, plan 09 D4): collision bodies as boxes, flat cars are edge-on from the eye.
  const cockpitBodies = new CockpitBodyView(view.scene, tuning, tramDecker(tuning, cityId), cityId);
  const bodySources: BodySources = { traffic: drive.traffic?.cars ?? [], trams: drive.trams?.items ?? [], parked: fleet.parked, specs: fleet.specs };
  const bodyHeight = (x: number, y: number, layer: number, z: number | null, heading?: number): number =>
    baseHeight(city.terrain, x, y, layer, tuning.layers.deckLiftM, z ?? (heading === undefined ? null : city.terrain.vehicleZ(x, y, heading, layer)));
  // Ships on the ferry routes (specs/nature.md v2 "Lodě"): scenery, none without ferries.pb.
  const shipView = city.ferries.length > 0 ? new ShipView(view.scene, city.ferries, tuning) : null;
  // Far scenery (specs/models.md v10): the Corcovado silhouette and the Sugarloaf cable car, 3D views only.
  const farScenery = city.silhouettes.length + city.cableways.length > 0
    ? new FarSceneryView(view.scene, city.silhouettes, city.cableways, tuning, (x, y) => city.terrain.terrainAt(x, y))
    : null;
  // After WorldView.render placed the camera, before the scene draws: the pull-in is centred in the eye.
  if (farScenery) {
    view.scene.onBeforeRenderObservable.add(() => {
      const e = view.camera.position, c = drive.car;
      farScenery.update(drive.time, e.x, e.z, e.y, c.x, c.y, view.chase, c.layer, view.palette);
    });
  }
  pedView.terrain = city.terrain;
  // 3D car shapes of the chase and cockpit views (specs/cars3d.md); without the file the old boxes stay.
  void json<CarMeshPack>('content/car_meshes.json').then((pack) => {
    view.setShapes(new CarShapeScene(view.scene, pack, {
      traffic: drive.traffic?.cars ?? [], parked: fleet.parked, specs: fleet.specs,
      parkedRam: (p) => drive.ram.parkedOf(p)?.ram ?? null, heightOf: bodyHeight, peers: () => view.shapePeers,
    }, tuning));
    // The cockpit boxes are left to the trams.
    bodySources.traffic = bodySources.parked = [];
  }).catch((e: unknown) => console.warn('no 3D car shapes', e));
  // Police and wanted level (specs/police.md).
  const police = installPolice({ drive, cars: fleet, tuning, t, hud: $('hud'), scene: view.scene });
  // Vehicle ground shadows in the city skin's colour by day (specs/style.md).
  const applyShadows = (): void => {
    trafficView?.setShadow(view.palette.shadow);
    tramView?.setShadow(view.palette.shadow);
    police.setShadow(view.palette.shadow);
  };
  applyShadows();
  const streamer = new ChunkStreamer(city, loadSource, tuning, (c) => {
    drive.addChunk(c);
    fleet.addChunk(c);
    police.addChunk(c);
    view.addChunk(c);
  }, (c) => {
    fleet.removeChunk(c);
    police.removeChunk(c);
    drive.removeChunk(c);
    view.removeChunk(c);
  });
  // ?bench: the autopilot drives the route of specs/bench.md and reports the numbers.
  // A city without content/bench/<cityId>.json has no benchmark (specs/cities.md).
  // ?route=<id> (bench v2): the route content/bench/<cityId>-<id>.json; the player starts on it with
  // the navigation along it, with ?bench the autopilot drives it.
  const routeId = params.get('route');
  const benchRoute = params.has('bench') || routeId !== null
    ? await json<BenchRoute>(`content/bench/${routeFile(cityId, routeId)}`).catch((e: unknown) => {
      console.warn(`no route ${routeId ?? 'benchmark'} for ${cityId}`, e);
      return null;
    })
    : null;
  const routePath = benchRoute ? resolveRoute(city.graph, benchRoute) : null;
  // ?bench=ram (bench v4): the tank scene on the same route.
  const pilot = routePath && params.has('bench') ? (params.get('bench') === 'ram' ? new RamBench(routePath, tuning) : new Autopilot(routePath, tuning)) : null;
  // Demo shot: its own route and pilot, the tram and the queue ahead (specs/bench.md v3).
  const demoRoute = demoMode
    ? await json<BenchRoute>(`content/bench/${tuning.demo.route}.json`).then((r) => resolveRoute(city.graph, r))
    : null;
  const demoPilot = demoRoute ? new DemoPilot(demoRoute, tuning) : null;
  /** The world drives itself (benchmark or demo): no player input, hints or passport. */
  const auto = pilot !== null || demoPilot !== null;
  // Traffic switch (specs/traffic.md v8): the Settings choice; benchmark, ?route and demo ignore
  // it, a race closes the track (trafficSwitch.suppressed, Z5). Applies at once, no city reload.
  const trafficSwitch = new TrafficSwitch(parseTrafficOn(introStore()?.getItem(TRAFFIC_ON_KEY) ?? null), auto || routeId !== null);
  const applyTrafficLive = (live: boolean): void => {
    if (drive.traffic) drive.traffic.live = live;
    if (drive.trams) drive.trams.live = live;
    police.police.live = live;
  };
  trafficSwitch.onChange(applyTrafficLive);
  applyTrafficLive(trafficSwitch.live);
  if (demoPilot) {
    demoPilot.start(drive, city.graph, city.trams);
    view.carChanged();
    drive.beforeStep = (step) => demoPilot.step(drive, drive.input, step);
  } else if (pilot) {
    pilot.start(drive);
    view.carChanged();
    drive.beforeStep = (step) => pilot.step(drive, drive.input, step);
  } else if (routePath) {
    const p = routePath.at(0);
    drive.spawn(p.x, p.y, p.dir);
    view.carChanged();
  }
  view.setFleet(fleet);
  // Adaptive picture quality (specs/quality.md) and the perf switches (specs/diag.md v2). The
  // benchmark and the demo stay at the full level, unmeasured: comparable numbers, the same shot.
  const quality = auto ? new Quality(tuning.quality, 2) : createQuality(tuning.quality, introStore());
  const switches = new PerfSwitches(auto ? null : introStore(), parsePerfOff(params.get('perf_off')));
  const profile = new FrameProfile(tuning.diag.perfEma, tuning.diag.perfWindowS);
  // Car sprites (specs/art.md v2): one atlas set for the player, parked cars, traffic and patrols.
  if (view.sprites) {
    trafficView?.setSprites(view.sprites);
    police.setSprites(view.sprites);
  }
  view.rig.snap(drive.car.x, drive.car.y, drive.car.heading, tuning);
  // Own chunk and its ring first (3×3 = 9); the rest streams in while driving. Their sizes join the
  // download total from the manifest right away (specs/firstrun.md).
  const sizes = new Map(city.manifest.chunks.map((c) => [chunkPath(c.x, c.y), c.bytes]));
  for (const [cx, cy] of streamer.window.wanted(drive.car.x, drive.car.y, drive.car.heading).slice(0, 9)) {
    const p = chunkPath(cx, cy);
    progress.announce(p, sizes.get(p) ?? 0);
  }
  await streamer.preload(drive.car.x, drive.car.y, drive.car.heading, 9);
  progress.stop();
  $('loading').hidden = true;
  let firstFrameMs = 0;
  // In-game phone, feed, map and GPS navigation (specs/phone.md).
  const phone = installPhone({ city, drive, tuning, t, rig: view.rig, parent: document.body, buttons: $('buttons'), params,
    mapNature: city.manifest.natureVersion > 0 ? new MapNatureSource(city, source) : null,
    discovered: () => new Set(passport.tracker.stamps.filter((s) => s.startsWith('landmark:')).map((s) => s.slice(9))) });
  const loadMs = performance.now() - tStart;
  // ?route=: navigation along the route to its last crossing (specs/bench.md v2).
  if (routeId !== null && routePath && benchRoute && routePath.edges.length > 0) {
    const end = routePath.at(routePath.length), last = benchRoute.legs[benchRoute.legs.length - 1]!.to;
    phone.followRoute({ id: `route:${benchRoute.id}`, name: last.b, edge: routePath.edges[routePath.edges.length - 1]!,
      parkX: Math.round(end.x * 10), parkY: Math.round(end.y * 10) }, routePath.pts);
  }

  // ---------- input
  let scheme: ControlScheme = createScheme((['a', 'b', 'c'].includes(params.get('scheme') ?? '') ? params.get('scheme') : 'a') as ControlSchemeId, tuning.controls);
  const schemeBtn = $('btn-scheme');
  const schemeLabel = (): void => {
    schemeBtn.textContent = scheme.id.toUpperCase();
    schemeBtn.title = t(scheme.id === 'a' ? 'schemeA' : scheme.id === 'b' ? 'schemeB' : 'schemeC');
  };
  schemeLabel();
  schemeBtn.addEventListener('click', () => {
    scheme = createScheme(scheme.id === 'a' ? 'b' : scheme.id === 'b' ? 'c' : 'a', tuning.controls);
    schemeLabel();
  });
  let night = false;
  $('btn-night').title = t('dayNight');
  $('btn-night').addEventListener('click', () => {
    night = !night;
    quality.settle();
    view.setNight(night);
    if (drive.traffic) drive.traffic.night = night;
    tramView?.setNight(night);
    applyShadows();
  });
  $('btn-respawn').title = t('respawn');
  $('btn-respawn').addEventListener('click', () => {
    drive.spawn(city.startX, city.startY, city.startHeading);
    police.police.clearRoadblock();
    view.carChanged();
    view.rig.snap(drive.car.x, drive.car.y, drive.car.heading, tuning);
  });

  // Camera views (specs/camera.md): HUD button, two-finger double tap and key C go round the cycle,
  // the Settings app picks one; the icon shows the current view, the title names the next.
  const cameraBtn = $('btn-camera');
  const cameraLabel = (): void => {
    cameraBtn.textContent = cameraGlyph(view.cameraMode);
    cameraBtn.title = t(cameraLabelKey(nextCameraMode(view.cameraMode)));
  };
  const setCamera = (m: CameraMode): void => {
    view.setCameraMode(m);
    // A view switch straightens the stick look (specs/camera.md v4 "Srovnání").
    view.rig.look.snap();
    quality.settle();
    writeCameraMode(m);
    cameraLabel();
  };
  const toggleCamera = (): void => setCamera(nextCameraMode(view.cameraMode));
  cameraLabel();
  cameraBtn.addEventListener('click', toggleCamera);
  registerPhoneApp('settings', (host) => {
    const modes = CAMERA_MODES;
    const label = (m: CameraMode): string => `${view.cameraMode === m ? '✓ ' : ''}${t(cameraLabelKey(m))}`;
    const names = modes.map((m) => h('span.travel-name', {}, label(m)));
    const rows = modes.map((m, i) => h('button.travel-row', { type: 'button', onclick: () => {
      setCamera(m);
      modes.forEach((k, j) => (names[j]!.textContent = label(k)));
    } }, names[i]!));
    // App icon mode under the camera rows (specs/appicon.md "Výběr ve hře").
    host.append(h('div.taxi-app', {}, ...rows), appIconSection(appIcon, t), trafficSettings(trafficSwitch, t), ...(race ? [race.settings()] : []), engineAudio.settings(), gamepad.settings());
    // Spolu switch, name and state (specs/coop.md v2 "Klient"); nothing without Spolu.
    return coop.settings(host);
  });

  const size = { w: 1, h: 1 };
  // Spolu is installed after the loop; until then a tap never hits a name tag.
  let coopTap = (_x: number, _y: number): boolean => false;
  const pt = (e: PointerEvent): { x: number; y: number } => ({ x: e.clientX, y: e.clientY });
  const taps = new TwoFingerTap();
  // Keyboard devices (specs/controls.md v4): the touch pads are drawn only after the first touch.
  let touchSeen = (() => {
    try {
      return !window.matchMedia('(pointer: fine)').matches;
    } catch {
      return true;
    }
  })();
  canvas.addEventListener('pointerdown', (e) => {
    if (e.pointerType === 'touch') touchSeen = true;
    // A tap on a Spolu name tag opens the peer card (specs/coop.md v4), not the controls.
    if (coopTap(e.clientX, e.clientY)) return;
    canvas.setPointerCapture(e.pointerId);
    scheme.down(e.pointerId, pt(e), size.w, size.h);
    if (e.pointerType === 'touch') taps.pointerDown(e.pointerId, e.clientX, e.clientY, e.timeStamp / 1000);
  });
  canvas.addEventListener('pointermove', (e) => {
    scheme.move(e.pointerId, pt(e), size.w, size.h);
    taps.pointerMove(e.pointerId, e.clientX, e.clientY);
  });
  const up = (e: PointerEvent): void => {
    scheme.up(e.pointerId);
    if (taps.pointerUp(e.pointerId, e.timeStamp / 1000)) toggleCamera();
  };
  canvas.addEventListener('pointerup', up);
  canvas.addEventListener('pointercancel', (e) => {
    scheme.up(e.pointerId);
    taps.cancel(e.pointerId);
  });
  canvas.addEventListener('contextmenu', (e) => e.preventDefault());
  const keys = new Set<string>();
  window.addEventListener('keydown', (e) => {
    keys.add(e.code);
    if (e.code.startsWith('Arrow') || e.code === 'Space') e.preventDefault();
  });
  window.addEventListener('keyup', (e) => keys.delete(e.code));
  window.addEventListener('blur', () => keys.clear());

  /** Pixel ratio of the engine: in 3D views at most the quality level's dpr_3d (specs/quality.md "Klient W"). */
  const engineDpr = (): number => {
    const dpr = Math.min(window.devicePixelRatio || 1, 3);
    return isPerspective(view.cameraMode) ? Math.min(dpr, quality.current.dpr3d) : dpr;
  };
  const resize = (): void => {
    size.w = window.innerWidth;
    size.h = window.innerHeight;
    const dpr = Math.min(window.devicePixelRatio || 1, 3);
    overlay.width = Math.round(size.w * dpr);
    overlay.height = Math.round(size.h * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    engine.setHardwareScalingLevel(1 / engineDpr());
    engine.resize();
  };
  resize();
  window.addEventListener('resize', resize);

  // Car name, "Přesednout" / garage button and the garage list (specs/cars.md).
  const carsHud = new CarsHud(fleet, t, $('hud'), () => view.carChanged());
  carsHud.toast = (text) => phone.toast(text);
  // "Skok" over traffic (specs/hop.md): HUD button and key J.
  const hopHud = new HopHud(drive, t, $('hud'), tuning.nav.toastS);
  // Quick 180 label (specs/drive.md v3 "HUD").
  const uturnHud = new UturnHud(drive, t, $('hud'), tuning.drive.uturn.toastS, tuning.drive.donut.toastS);
  window.addEventListener('keydown', (e) => {
    if (e.code === 'KeyJ' && !e.repeat && !auto) hopHud.press();
    // Key C: the next camera view (specs/camera.md), not while typing (Spolu name).
    const typing = e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement;
    if (e.code === 'KeyC' && !e.repeat && !typing) toggleCamera();
  });

  // Loop glue: arrival → minigame → result → cash, stamp, save (specs/loop.md); loads the save.
  const npcPack = await json<NpcPack>('content/npc.json').catch(() => null);
  // Feed cards of a spot are hosted by its NPC (the spot's opponent, specs/loop.md); the bust
  // replaces the silhouette when it exists (specs/art.md).
  const hosts = npcPack?.characters ?? [];
  phone.feedHost = (spot) => hosts[opponentIndex(spot, hosts.length)]?.id ?? null;
  const loop = await installLoop({
    city, tuning, locale, t, drive, fleet, passport, phone, params, hud: $('hud'), buttons: $('buttons'),
    // The demo never reads nor writes the player's save (specs/bench.md v3).
    ...(demoMode ? { store: new MemorySaveStore() } : {}),
    npcPack,
    onCarChanged: () => view.carChanged(),
    settings: {
      get: () => ({ scheme: scheme.id, night }),
      set: (st) => {
        scheme = createScheme(st.scheme, tuning.controls);
        schemeLabel();
        if (night !== st.night) quality.settle();
        night = st.night;
        view.setNight(night);
        if (drive.traffic) drive.traffic.night = night;
        tramView?.setNight(night);
        applyShadows();
      },
    },
  });
  // The fresh game drives the start car: the demo drives its own (specs/bench.md v3).
  if (demoSpec && drive.spec.id !== demoSpec.id) {
    fleet.restore({ cash: fleet.state.cash, owned: [demoSpec.id], driving: demoSpec.id });
    view.carChanged();
  }
  // No test drive during a world minigame (specs/testdrive.md "Pořadí").
  carsHud.blockTest = () => loop.inWorldGame;
  // Taxi: a world minigame started by the loop at the taxi stand (specs/minigames/taxi.md).
  const taxi = installTaxi({ city, tuning, t, drive, fleet, phone, rig: view.rig, cars, hud: $('hud'), onCarChanged: () => view.carChanged() });
  loop.worldGames.taxi = taxi;
  // Drift zone and Sprint A→B: world minigames in the player's own car (specs/minigames/drift.md, sprint.md).
  const drift = installDrift({ city, tuning, t, drive, fleet, rig: view.rig, hud: $('hud') });
  loop.worldGames.drift = drift;
  const sprint = installSprint({ city, tuning, t, drive, fleet, phone, rig: view.rig, hud: $('hud'), onCarChanged: () => view.carChanged() });
  loop.worldGames.sprint = sprint;
  // Travel app: switch cities from the phone (specs/cities.md).
  // Ringing phone booths (specs/booths.md): offer a minigame with a cash bonus.
  const booths = installBooths({
    city, tuning, t, drive, phone, loop, carsHud, npcPack, hud: $('hud'), rig: view.rig, wanted: () => police.police.wantedLevel,
  });
  // Photo spots and the Camera (specs/photo.md): after the booths, whose "Zvednout" goes first.
  const photo = installPhoto({
    city, tuning, t, drive, phone, loop, carsHud, tracker: passport.tracker, hud: $('hud'), rig: view.rig,
    wanted: () => police.police.wantedLevel, size: () => size,
  });
  // Shops and bars (specs/shops.md): after the photo, whose "Foťák" goes first.
  const shops = installShops({
    city, tuning, locale, t, drive, fleet, phone, loop, carsHud, npcPack, hud: $('hud'), rig: view.rig,
  });
  // Tuning and looks (specs/garage.md): after the shops (the shelf tab); rebuilds the car from its upgrades.
  const garage = installGarage({ tuning, t, fleet, carsHud, loop, view, shops, phone });
  // Weather (specs/weather.md): random seed per start, starts clear; ?weather= sets a kind.
  const weather = installWeather({ cityId, tuning, t, drive, view, hud: $('hud'), params });
  // Car radio (specs/radio.md): HUD button, Radio app, play / duck / pause under overlays.
  const radio = installRadio({ tuning: tuning.radio, t, overlays, buttons: $('buttons'), phoneApp: () => phone.phone.currentApp, cityId });
  // Engine and tyre sound (specs/audio.md): starts with the first gesture, pauses with the world.
  const engineAudio = installEngineAudio({ tuning, t, drive, talking: () => radio.talking });
  const travelPeople: { counts: (() => Promise<import('./coop/meetUi').CitiesInfo | null>) | null } = { counts: null };
  installTravel({ cityId, tuning, t, phone, tracker: passport.tracker, store: loop.store, save: () => loop.save(), onSwitch: () => booths.clear(), people: travelPeople });
  const store = introStore();
  // Spolu (specs/coop.md v2, M8-S1): other people's cars as ghosts; off without a server address,
  // with ?solo, ?bench, ?demo… The socket opens only after the first frame.
  let pausedNow = false;
  let race: RaceApi | null = null;
  const raceX = import.meta.env.DEV || params.has('debug') ? Math.max(1, Math.min(8, Number.parseInt(params.get('racex') ?? '1', 10) || 1)) : 1;
  const coop = installCoop({
    params, tuning, t, cityId, drive, view, phone, specs: cars, store,
    paused: () => pausedNow, playing: () => loop.playing, night: () => night, look: () => view.looks?.driven() ?? null,
    buttons: $('hud'), loop,
    // S5 (specs/coop.md v7): the group photo uses the Camera view; the shot is the world and the
    // overlay at the end of a rendered frame, scaled to px wide, a JPEG that stays in the device.
    group: (x, y, vw, hint) => photo.group(x, y, vw, hint),
    snapshot: (px) => new Promise<string | null>((resolve) => {
      engine.onEndFrameObservable.addOnce(() => {
        try {
          const src = engine.getRenderingCanvas();
          if (!src || src.width === 0) return resolve(null);
          const c = document.createElement('canvas');
          c.width = px;
          c.height = Math.round((src.height * px) / src.width);
          const g = c.getContext('2d');
          if (!g) return resolve(null);
          g.drawImage(src, 0, 0, c.width, c.height);
          g.drawImage(overlay, 0, 0, c.width, c.height);
          resolve(c.toDataURL('image/jpeg', 0.72));
        } catch {
          resolve(null);
        }
      });
    }),
    screen: () => size,
  });
  // Picture quality and perf switches (specs/quality.md "Úrovně", specs/diag.md v2 "Přepínače výkonu").
  const applyQuality = (): void => {
    const q = quality.current;
    view.setQuality(q);
    view.nature.treeScale = switches.on('trees') ? q.trees : 0;
    peds.countScale = q.peds;
    if (drive.traffic) drive.traffic.densityScale = q.traffic;
    drive.maxSteps = q.maxSteps;
    drive.velocityIterations = velocityIterations(tuning.drive.velocityIterations, q.substeps, tuning.drive.substeps);
    drive.trafficOn = switches.on('traffic');
    drive.tramsOn = switches.on('trams');
    if (!switches.on('peds')) peds.clear();
    radio.setDisabled(!switches.on('radio'));
    engineAudio.setDisabled(!switches.on('audio'));
    coop.setSuspended(!switches.on('coop'));
    resize();
  };
  quality.listeners.push(applyQuality);
  switches.listeners.push(applyQuality);
  applyQuality();
  // Back from a hidden tab: the first frames are not measured (specs/quality.md "Klid").
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible') quality.settle();
  });
  // Spolu S2 (specs/coop.md v4): name tag taps, people in Trips, the People page, the feed card.
  coopTap = (x, y) => coop.tap(x, y);
  travelPeople.counts = () => coop.cityCounts();
  passport.extra.push(() => coop.peopleSection());
  passport.extra.push(() => coop.cardsSection());
  phone.feedCard = () => coop.feedCard();
  // First run intro card (specs/firstrun.md): controls and the city choice, once per device.
  if (shouldShowIntro(params, store)) {
    const release = overlays.open('intro');
    showIntro({
      parent: document.body, t, cities: cityIdValues, names: cityIdNames, current: cityId, coop: coop.intro(),
      onClose: (target) => {
        rememberIntro(store);
        release();
        if (target) void switchCity(target, { save: () => loop.save(), navigate: (url) => location.assign(url), href: location.href });
      },
    });
  }
  // Boost hint (specs/controls.md v2): a toast for the active scheme until the player boosts.
  const boostHint = new BoostHint(tuning.controls, readBoostHint(store));
  // U-turn hint (specs/drive.md v4): a toast when the handbrake is held at speed without a turn.
  const uturnHint = new UturnHint(tuning.drive, readUturnHint(store));
  const finePointer = ((): boolean => {
    try {
      return window.matchMedia('(pointer: fine)').matches;
    } catch {
      return false;
    }
  })();
  // Fast travel by metro and taxi (specs/travel.md): stations unlock by passing, the move resets
  // traffic, patrols and pedestrians like a teleport.
  const fastTravel = installFastTravel({
    city, tuning, t, drive, fleet, phone, loop, wanted: () => police.police.wantedLevel, police: police.police, peds, hud: $('hud'), rig: view.rig,
    onMoved: () => {
      view.carChanged();
      view.rig.snap(drive.car.x, drive.car.y, drive.car.heading, tuning);
    },
  });
  // Wall slide, trail, rescue and "Na silnici" (specs/flow.md, F-069).
  const flow = installFlowHud({
    drive, tuning, t, cityId, hud: $('hud'), buttons: $('buttons'), phone: phone.phone, route: () => phone.nav.ahead(),
    debug: import.meta.env.DEV || params.has('debug'),
    onMoved: () => view.rig.snap(drive.car.x, drive.car.y, drive.car.heading, tuning),
  });
  // Water fall (specs/nature.md "Voda"): the sunk car is towed to the nearest road for a fee; a
  // world minigame or taxi shift in progress ends as cancelled.
  drive.onSunk = () => {
    for (const g of [taxi, drift, sprint]) g.quit();
    const paid = loop.book.tow();
    void loop.save();
    phone.toast(t('natureTow', { fee: paid.amount }));
    view.carChanged();
    view.rig.snap(drive.car.x, drive.car.y, drive.car.heading, tuning);
  };
  view.nature.onHit = (size) => treeHitSound(size);
  // Races (specs/raceworld.md, M28-R2): alone against the computer; a rescue or a water fall in a
  // race goes back to the track without the tow fee.
  race = auto ? null : await installRace({
    city, tuning, t, drive, fleet, phone, loop, view, trafficSwitch, police: police.police, source, hud: $('hud'), specs: cars,
    coopGhosts: () => coop.ghosts, coop: () => coop.client, coopCard: (el, sec) => coop.social?.card(el, sec) ?? null, params, debug: import.meta.env.DEV || params.has('debug'), store,
    onMoved: () => {
      view.carChanged();
      view.rig.snap(drive.car.x, drive.car.y, drive.car.heading, tuning);
    },
  });
  passport.quiet = () => race?.active ?? false;
  // v9 (M28-R5): INVITE_RACE in the signal wheel carries a track and announces like the button.
  if (race && coop.social) coop.social.race = race.invite;
  // Race trophies (specs/racecups.md): the Passport page after the stamps, cups on the shelf.
  if (race) {
    const r = race;
    passport.extra.unshift(() => r.passportPage());
    shops.shelfExtra.push(() => r.shelfSection());
  }
  {
    const sunk = drive.onSunk, rescued = drive.onRescue;
    drive.onSunk = (node) => {
      if (race?.rescue()) return;
      sunk?.(node);
    };
    drive.onRescue = (kind) => {
      rescued?.(kind);
      race?.rescue();
    };
  }
  // Police fines take cash through the economy (specs/economy.md).
  police.police.onFined((e) => loop.fine(e.amount));

  // ---------- controller (specs/gamepad.md v2, plans 08 J2 and 09 G2): ignored by ?bench, ?demo and the autopilot.
  // Overlays with the controller (specs/gamepad.md v2 "Překryvy ovladačem", plan 09 G3).
  const padNav = new PadNav({ registry: overlays, scrollPxS: tuning.gamepad.cursor.speedPxS });
  const gamepad: GamepadFeature = installGamepad({
    tuning, t, enabled: !auto, look: view.rig.look, nav: padNav,
    cameraMode: () => view.cameraMode,
    toast: (text) => phone.toast(text),
    initialDevice: touchSeen ? 'touch' : 'keyboard',
    onDisconnect: (mode) => {
      // The car must not drive on without its driver: the phone pauses (specs/gamepad.md P1).
      if (mode === 'drive') phone.phone.open();
    },
    handlers: {
      hop: () => hopHud.press(),
      ctx1: () => visibleCtx((id) => document.getElementById(id))[0]?.click(),
      ctx2: () => {
        const b = visibleCtx((id) => document.getElementById(id))[1];
        if (b) b.click();
        else phone.phone.open('map');
      },
      view_next: () => padCamera(nextCameraMode(view.cameraMode)),
      view_prev: () => padCamera(prevCameraMode(view.cameraMode)),
      radio_next: () => radio.padCycle(1),
      radio_prev: () => radio.padCycle(-1),
      radio_toggle: () => radio.toggle(),
      // The HUD day / night button and the Passport entry (it pauses like the phone, specs/pause.md).
      daynight: () => $('btn-night').click(),
      passport: () => passport.openPassport(),
      phone: () => phone.phone.open(),
      hud: () => gamepad.setHudHidden(!gamepad.hudHidden),
      // Spolu only (specs/coop.md); nothing without it.
      horn: () => coop.social?.honk(),
      // Overlay mode: Menu without an overlay root (debug panel) still closes the phone.
      close: () => {
        if (phone.phone.isOpen) phone.phone.close();
      },
    },
  });
  /** Controller view switch: the view and a toast with its name (the HUD may be hidden). */
  const padCamera = (m: CameraMode): void => {
    setCamera(m);
    phone.toast(t(cameraLabelKey(m)));
  };
  const touchIn = new ControlInput(), keyIn = new ControlInput();

  // ---------- loop
  /**
   * Demo: steps until duration_s, or until the og.png moment when web/scripts/demo.ts asks for the
   * still; in frame-by-frame mode (the recorder) only the frames it asks for.
   */
  // ?frames (the recorder): frame-by-frame from the very first frame.
  const demoCtl = { og: false, manual: params.has('frames'), pending: 0, settled: null as (() => void) | null };
  const demoRuns = (): boolean => !!demoPilot && demoPilot.t < tuning.demo.durationS
    && !(demoCtl.og && demoPilot.hopAt >= 0 && demoPilot.t >= ogMoment(tuning.demo, demoPilot.hopAt, tuning.hop.airS))
    && (!demoCtl.manual || demoCtl.pending > 0);
  const perf = { frames: 0, acc: 0, fps: 0, frameMs: 0, worst: 0, worstAcc: 0, hudTimer: 0 };
  const frameTimes: number[] = [];
  // Pause under overlays (specs/pause.md): the world steps with 0 while one is open.
  const gate = new PauseGate(overlays);
  let last = performance.now();
  const pedCars: CarPose[] = [];
  // specs/quality.md v2 `peds_every`: pedestrians every n-th frame with the summed dt.
  let pedsFrame = 0, pedsDt = 0;
  /** The frame being closed was a world frame (not paused, no minigame): it goes into the breakdown. */
  let profiled = false;
  engine.runRenderLoop(() => {
    const now = performance.now();
    const rawDt = (now - last) / 1000;
    // The demo runs on a fixed frame time: the same frame, the same world (specs/bench.md v3).
    const demoStep = demoRuns();
    if (demoStep && demoCtl.manual) demoCtl.pending--;
    const dt = demoPilot ? (demoStep ? 1 / tuning.drive.stepHz : 0) : Math.min(rawDt, tuning.drive.maxFrameDtS);
    last = now;
    // The frame that ended now (with its render) goes into the breakdown with the real dt (specs/diag.md v2).
    if (profiled) profile.endFrame(rawDt, drive.stats.steps, quality.current.substeps);
    else profile.discard();
    profiled = false;
    const measuring = !gate.paused && !loop.busy && !document.hidden && !auto;
    quality.frame(rawDt, measuring);
    let pt0 = profile.now();
    // Spolu keeps its socket and the own pose (status "hraje …") during minigames too.
    pausedNow = gate.paused;
    coop.update(now, dt);
    pt0 = profile.lap('coop', pt0);
    // Controller: one module step per frame before the drive step (specs/gamepad.md P1).
    // The result card after a minigame keeps loop.busy but is an overlay; Spolu sheets do not pause
    // yet take the controller (padNav.active).
    const padMode: GamepadMode = padModeOf(overlays.isOpen('minigame'), gate.paused, () => padNav.active);
    gamepad.frame(Math.min(rawDt, tuning.drive.maxFrameDtS), padMode);
    radio.update(dt);
    pt0 = profile.lap('hooks', pt0);
    if (loop.busy) {
      engineAudio.update(0, true);
      return; // minigame up: the world neither steps nor renders (DUALSTACK 6.5)
    }
    profiled = !gate.paused;
    if (firstFrameMs === 0) firstFrameMs = now;
    // The first frame is on screen from the previous iteration on: only now Spolu may connect.
    else coop.firstFrame(now);
    // Paused: no step, no game clock, input dropped; on resume the controls start from zero.
    const stepDt = gate.frame(dt, auto ? null : drive.input, () => {
      scheme = createScheme(scheme.id, tuning.controls);
      keys.clear();
    });
    if (!auto && !gate.paused) {
      const input = drive.input;
      input.reset();
      touchIn.reset();
      scheme.update(touchIn);
      keyIn.reset();
      applyKeys(keys, keyIn);
      // One composition of touch, keyboard and controller (specs/controls.md v5); the controller
      // throttle only while it is the active device (specs/gamepad.md v2 "Plyn").
      composeInput(input, [touchIn, keyIn, gamepad.part], gamepad.pedal);
      // Too many beers (specs/shops.md "Piva"): input ignored, the car brakes to a stop.
      shops.brake();
      // Sprint countdown: the car stands on the start line.
      sprint.brake();
      // Race: the car stands on the grid until the lights go out.
      race?.brake();
    }
    pt0 = profile.lap('input', pt0);
    // Ticks with the game clock; the grip multiplier goes into this frame's drive step.
    weather.update(stepDt, dt);
    pt0 = profile.lap('hooks', pt0);
    drive.update(stepDt);
    // Debug `?racex=N`: a race runs N times faster (whole races checked in the browser).
    for (let i = 1; i < raceX && race?.active && stepDt > 0; i++) drive.update(stepDt);
    fleet.syncPoses();
    engineAudio.update(drive.stats.steps, gate.paused);
    {
      const st = drive.stats;
      profile.add('box2d', st.box2dMs);
      profile.add('traffic', st.trafficMs);
      profile.add('trams', st.tramsMs);
      profile.add('drive', Math.max(0, st.totalMs - st.box2dMs - st.trafficMs - st.tramsMs));
      pt0 = profile.now();
    }
    uturnHud.update(dt);
    if (!auto) {
      const ev = boostHint.step(stepDt, drive.car.speed, drive.input.boost);
      if (ev) writeBoostHint(store, boostHint.shown);
      if (ev === 'show') phone.toast(t(gamepad.active.pad ? 'boostHintPad' : boostHintKey(scheme.id, finePointer)));
      const u = drive.car.uturn;
      const uev = uturnHint.step(stepDt, drive.input.handbrake, drive.car.speed, u.phase === 'spin' || u.turns > 0);
      if (uev) writeUturnHint(store, uturnHint.shown);
      if (uev === 'show') phone.toast(t(gamepad.active.pad ? 'uturnHintPad' : uturnHintKey(scheme.id, finePointer)));
      gamepad.afterDrive(stepDt, drive.car.speed, drive.input);
    }
    // Test drive countdown in game time (specs/testdrive.md "Odpočet").
    carsHud.tick(stepDt);
    pt0 = profile.lap('hooks', pt0);
    police.setShadowsOnly(view.shapesOn);
    police.update(stepDt, dt);
    pt0 = profile.lap('police', pt0);
    phone.update(dt);
    taxi.update(stepDt);
    drift.update(stepDt);
    sprint.update(stepDt);
    race?.update(race.active ? stepDt * raceX : stepDt, dt);
    booths.update(stepDt, dt);
    shops.update(stepDt, dt);
    pt0 = profile.lap('hooks', pt0);
    const c = drive.car;
    // The Camera glides the rig to its framing view and back (specs/photo.md); otherwise it follows.
    const framing = photo.camera(dt);
    // The framing view is a map from above: the chase camera waits until it ends.
    view.chaseSuspended = framing;
    if (!framing) view.rig.follow(c.x, c.y, c.heading, c.speed, dt, tuning, c.forwardSpeed < -0.5);
    // dpr_3d follows the drawn view (specs/quality.md "Klient W").
    if (engine.getHardwareScalingLevel() !== 1 / engineDpr()) resize();
    pt0 = profile.lap('camera', pt0);
    streamer.update(c.x, c.y, c.heading, now);
    pt0 = profile.lap('stream', pt0);
    if (switches.on('peds')) {
      pedsDt += stepDt;
      if (++pedsFrame >= quality.current.pedsEvery) {
        pedsFrame = 0;
        // Pedestrians dodge the player and peer ghosts (specs/pedestrians.md v2).
        pedCars.length = 0;
        pedCars.push(carPose(c));
        coop.pedCars(pedCars);
        // Cars the tank flung (specs/pedestrians.md v3).
        drive.ram.pedCars(pedCars, drive.traffic);
        peds.update(pedsDt, pedCars, view.rig.visibleRadius(size.w, size.h, tuning), night);
        pedsDt = 0;
      }
    }
    pedView.update(peds);
    pt0 = profile.lap('peds', pt0);
    if (trafficView) trafficView.shadowsOnly = view.shapesOn;
    trafficView?.update(view.rig.x, view.rig.y, view.rig.visibleRadius(size.w, size.h, tuning), c.layer);
    tramView?.update(c.layer);
    cockpitBodies.update(view.cockpit, bodySources, c.layer, c.x, c.y, tuning.camera.cockpit.nearWorldM + tuning.camera.cockpit.forwardM, bodyHeight);
    shipView?.update(drive.time, c.x, c.y, view.chase, city.terrain.enabled, c.layer);
    view.render();
    pt0 = profile.lap(view.chase ? 'world3d' : 'world2d', pt0);
    drawOverlay();
    pt0 = profile.lap('overlays', pt0);
    // Frame-by-frame demo: the asked frames are stepped and drawn (or the shot is over).
    if (demoCtl.settled && (demoCtl.pending <= 0 || !demoRuns())) {
      const settled = demoCtl.settled;
      demoCtl.settled = null;
      demoCtl.pending = 0;
      settled();
    }

    frameTimes.push(dt * 1000);
    if (frameTimes.length > 600) frameTimes.shift();
    // The FPS overlay shows the real frame time, not the cut one (specs/diag.md v2); the demo its fixed one.
    const shownDt = demoPilot ? dt : rawDt;
    perf.frames++;
    perf.acc += shownDt;
    perf.worstAcc = Math.max(perf.worstAcc, shownDt * 1000);
    if (perf.acc >= 0.5) {
      perf.fps = perf.frames / perf.acc;
      perf.frameMs = (perf.acc * 1000) / perf.frames;
      perf.worst = perf.worstAcc;
      perf.frames = 0;
      perf.acc = 0;
      perf.worstAcc = 0;
    }
    if (pilot) benchFrame(now, dt);
    pt0 = profile.lap('hooks', pt0);
    perf.hudTimer += dt;
    if (perf.hudTimer >= 0.1) {
      perf.hudTimer = 0;
      hud();
      profile.lap('hud', pt0);
    }
  });

  const streetEl = $('street'), speedEl = $('speed'), perfEl = $('perf'), noticeEl = $('notice'), terrainEl = $('terrain');
  noticeEl.textContent = t('borderNotice');
  function hud(): void {
    booths.hud();
    photo.hud(0.1);
    shops.hud();
    fastTravel.hud(0.1);
    fleet.update();
    carsHud.update();
    hopHud.update(0.1);
    if (!auto) flow.update();
    const c = drive.car;
    const edge = drive.layers.edge;
    const street = edge?.name ? edge.name : t('unnamedRoad');
    const tag = c.layer > 0 ? ` · ${t('bridgeTag')}` : c.layer < 0 ? ` · ${t('tunnelTag')}` : '';
    // Inside a named park the park replaces the district (specs/nature.md "Vykreslení shora").
    const park = c.layer === 0 ? drive.nature.parkAt(c.x, c.y) : '';
    const district = park || city.districtAt(c.x, c.y);
    streetEl.textContent = [street + tag, district].filter(Boolean).join('  ·  ');
    speedEl.textContent = city.imperial
      ? t('speedMph', { speed: Math.round(c.speed * 2.23694) })
      : t('speedKmh', { speed: Math.round(c.speed * 3.6) });
    terrainHud();
    const s = view.stats;
    // Stuck count of the last 10 minutes of driving (specs/flow.md "Měření zaseknutí").
    const stuck = flow.stuckLine();
    perfEl.textContent =
      `${perf.fps.toFixed(0)} fps  ${perf.frameMs.toFixed(1)} ms  max ${perf.worst.toFixed(0)}  ${quality.label}\n` +
      // Most expensive parts and `kroky · těla` (specs/diag.md v2).
      `${perfOverlayLines(t, profile, tuning.diag.perfTop, drive.world.getBodyCount()).join('\n')}\n` +
      `draw ${s.drawCalls}  tri ${(s.triangles / 1000).toFixed(0)}k\n` +
      `chunks ${s.chunks}  cars ${drive.traffic?.cars.length ?? 0}  trams ${drive.trams?.trams.length ?? 0}  ${engine.isWebGPU ? 'WebGPU' : 'WebGL2'}  ${scheme.id.toUpperCase()}\n` +
      stuck.text;
    perfEl.style.color = perf.fps >= 57 && !stuck.over ? tokens.colorUiFpsOk : tokens.colorUiFpsBad;
    const d = drive.borderDistance();
    noticeEl.hidden = !(d !== null && d < tuning.hud.borderNoticeM);
    if (!auto) passport.update(c.x, c.y);
    loop.update(0.1);
  }

  /**
   * Relief HUD (specs/terrain.md "Nápovědy reliéfu shora"): the grade along the direction of
   * travel in % (rounded, only above 2 %) and the approximate elevation z0 + z / exaggeration.
   */
  function terrainHud(): void {
    const ter = city.terrain;
    terrainEl.hidden = !ter.enabled;
    if (!ter.enabled) return;
    const c = drive.car, v = c.body.getLinearVelocity();
    const sp = Math.hypot(v.x, v.y);
    const dx = sp > 0.5 ? v.x / sp : Math.cos(c.heading), dy = sp > 0.5 ? v.y / sp : Math.sin(c.heading);
    const grade = drive.grad.x * dx + drive.grad.y * dy;
    const parts: string[] = [];
    if (Math.abs(grade) > TERRAIN_SPEC.hudMinGrade) parts.push(t('terrainGrade', { pct: Math.round(grade * 100) }));
    parts.push(t('terrainAltitude', { m: Math.round(ter.altitude(drive.jump.z - drive.jump.gap)) }));
    terrainEl.textContent = parts.join('  ·  ');
  }

  // ---------- benchmark (specs/bench.md)
  const bench = { start: 0, times: [] as number[], done: false, flyingMax: 0 };
  function benchFrame(now: number, dt: number): void {
    if (!pilot || bench.done) return;
    if (bench.start === 0) bench.start = now;
    if (pilot instanceof RamBench) {
      // The tank scene measures from the first launch (specs/bench.md v4).
      if (pilot.measuring) bench.times.push(dt * 1000);
      bench.flyingMax = Math.max(bench.flyingMax, drive.ram.flying);
    } else if (now - bench.start >= tuning.bench.warmupS * 1000) bench.times.push(dt * 1000);
    if (!pilot.finished) {
      noticeEl.hidden = false;
      noticeEl.textContent = t('benchRunning', { percent: Math.floor((100 * pilot.s) / pilot.route.length) });
      return;
    }
    bench.done = true;
    const mem = (performance as unknown as { memory?: { usedJSHeapSize: number } }).memory;
    if (pilot instanceof RamBench) console.info('[metro bench ram]', JSON.stringify({ flying_max: bench.flyingMax, placed: pilot.placed, max_frame_ms: Math.max(...bench.times) }));
    showBench(benchResult({
      route: pilot instanceof RamBench ? 'ram' : benchRoute!.id,
      device: navigator.userAgent,
      renderer: engine.isWebGPU ? 'WebGPU' : 'WebGL2',
      durationS: (now - bench.start) / 1000,
      frameMs: bench.times,
      firstFrameMs,
      heapBytes: mem ? mem.usedJSHeapSize : null,
      respawns: pilot.respawns,
      date: new Date().toISOString(),
    }));
  }
  function showBench(r: BenchResult): void {
    const text = JSON.stringify(r, null, 2);
    noticeEl.textContent = t('benchDone');
    $('bench-json').textContent = text;
    const copy = $('bench-copy');
    copy.textContent = t('copy');
    copy.onclick = () => void navigator.clipboard?.writeText(text).then(() => (copy.textContent = t('copied')));
    $('bench').hidden = false;
    overlays.open('bench');
    console.info('[metro bench]', text);
  }

  // ---------- overlay: street labels and control hints (screen space)
  const labelFont = `700 ${tokens.fontLabel}px system-ui, sans-serif`;
  function drawOverlay(): void {
    ctx.clearRect(0, 0, size.w, size.h);
    const c = drive.car, h = tuning.hud, rig = view.rig;
    drawNatureLabels(ctx, drive.nature, rig, size, tuning);
    if (c.speed <= h.streetLabelsBelowMps) {
      const hits = city.graph
        .near(c.x, c.y, h.streetLabelRadiusM)
        .filter((x) => x.edge.kept && x.edge.name !== '' && x.edge.drawLayer === c.layer)
        .sort((a, b) => a.dist - b.dist);
      const shown = new Set<string>();
      ctx.font = labelFont;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillStyle = tokens.colorUiStreetLabel;
      ctx.shadowColor = tokens.colorUiLabelShadow;
      ctx.shadowBlur = 3;
      ctx.letterSpacing = '1.5px';
      for (const hit of hits) {
        if (shown.size >= h.streetLabelsMax || shown.has(hit.edge.name)) continue;
        shown.add(hit.edge.name);
        const p = rig.toScreen(hit.x, hit.y, size.w, size.h, tuning);
        let a = rig.screenAngle(Math.atan2(hit.dirY, hit.dirX));
        while (a > Math.PI / 2) a -= Math.PI;
        while (a < -Math.PI / 2) a += Math.PI;
        ctx.save();
        ctx.translate(p.x, p.y);
        ctx.rotate(a);
        ctx.fillText(hit.edge.name.toUpperCase(), 0, 0);
        ctx.restore();
      }
      ctx.shadowBlur = 0;
    }
    race?.draw(ctx, size.w, size.h);
    booths.draw(ctx, size.w, size.h);
    shops.draw(ctx, size.w, size.h);
    fastTravel.draw(ctx, size.w, size.h);
    phone.draw(ctx, size.w, size.h);
    taxi.draw(ctx, size.w, size.h);
    drift.draw(ctx, size.w, size.h);
    sprint.draw(ctx, size.w, size.h);
    drawPedBubbles(ctx, peds, rig, size, tuning, t('pedestrianBubble'));
    // Peer name tags and edge arrows (specs/coop.md v2 "Kreslení").
    coop.draw(ctx, size.w, size.h);
    // Camera icons, crosshair, frame and flash above the world labels (specs/photo.md).
    photo.draw(ctx, size.w, size.h);
    controlHints();
  }

  function controlHints(): void {
    // Touch pads: after the first touch (v4), not while the controller is active or the HUD hidden (v5).
    if (!touchSeen || gamepad.active.pad || gamepad.hudHidden) return;
    const { w, h } = size;
    if (scheme instanceof SchemeA && scheme.active) {
      ctx.strokeStyle = ctx.fillStyle = tokens.colorUiControlHint;
      ctx.lineWidth = 3;
      ctx.beginPath();
      ctx.arc(scheme.origin.x, scheme.origin.y, 34, 0, 2 * Math.PI);
      ctx.stroke();
      ctx.beginPath();
      ctx.arc(scheme.pos.x, scheme.pos.y, 18, 0, 2 * Math.PI);
      ctx.fill();
    }
    if (scheme instanceof SchemeA) {
      // v3: the handbrake button bottom left (specs/controls.md), a second finger anywhere still works.
      handButton(scheme.handHeld);
    } else if (scheme instanceof SchemeB) {
      ctx.fillStyle = tokens.colorUiControlHalf;
      if (scheme.leftHeld) ctx.fillRect(0, h * 0.6, w / 2, h * 0.4);
      if (scheme.rightHeld) ctx.fillRect(w / 2, h * 0.6, w / 2, h * 0.4);
      boostButton(SchemeB.boostButton(w, h), scheme.boostHeld);
      handButton(scheme.handHeld);
    } else if (scheme instanceof SchemeC) {
      const ctr = SchemeC.wheelCentre(w, h), r = SchemeC.wheelRadius(w, h);
      ctx.strokeStyle = tokens.colorUiControlWheel;
      ctx.lineWidth = r * 0.16;
      ctx.beginPath();
      ctx.arc(ctr.x, ctr.y, r, 0, 2 * Math.PI);
      ctx.stroke();
      ctx.lineWidth = r * 0.1;
      ctx.lineCap = 'round';
      for (const a0 of [-Math.PI / 2, Math.PI / 2, Math.PI]) {
        const a = a0 + scheme.wheelAngle - Math.PI / 2;
        ctx.beginPath();
        ctx.moveTo(ctr.x, ctr.y);
        ctx.lineTo(ctr.x + Math.cos(a) * r, ctr.y + Math.sin(a) * r);
        ctx.stroke();
      }
      const rr = (s: { left: number; top: number; width: number; height: number }, col: string): void => {
        ctx.fillStyle = col;
        ctx.beginPath();
        ctx.roundRect(s.left, s.top, s.width, s.height, 10);
        ctx.fill();
      };
      rr(SchemeC.pedal(w, h), scheme.brakeHeld ? tokens.colorUiControlBrake : tokens.colorUiControlHint);
      handButton(scheme.handHeld);
      boostButton(SchemeC.boostButton(w, h), scheme.boostHeld);
    }
  }

  /** The Boost button of schemes B and C (specs/controls.md v2): a rounded pad with its label. */
  function boostButton(s: { left: number; top: number; width: number; height: number }, held: boolean): void {
    pad(s, held ? tokens.colorUiControlBoost : tokens.colorUiControlHint, t('boostButton'));
  }

  /** The handbrake button of every scheme (specs/controls.md v3), bottom left with its label. */
  function handButton(held: boolean): void {
    pad(handButtonRect(size.w, size.h), held ? tokens.colorUiControlHand : tokens.colorUiControlHint, t('handbrakeButton'));
  }

  function pad(s: { left: number; top: number; width: number; height: number }, fill: string, label: string): void {
    ctx.fillStyle = fill;
    ctx.beginPath();
    ctx.roundRect(s.left, s.top, s.width, s.height, 10);
    ctx.fill();
    ctx.fillStyle = tokens.colorUiText;
    ctx.font = `600 ${Math.round(Math.min(s.width * 0.22, 18))}px system-ui, sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(label, s.left + s.width / 2, s.top + s.height / 2);
  }

  // WebGL context loss (DUALSTACK 6.3): Babylon restores GPU resources itself; keep the loop alive.
  engine.onContextLostObservable.add(() => console.warn('WebGL context lost'));
  engine.onContextRestoredObservable.add(() => console.warn('WebGL context restored'));

  if (params.has('debug')) {
    // Hill tuning (specs/bench.md v2 "Ladění kopců"): live sliders over the client-side keys.
    // Picture quality and "Výkon" (specs/quality.md "Ladicí panel", specs/diag.md v2); the open panel pauses the game.
    profile.radioLoad = radio.load;
    const pp = perfPanel({
      t, quality, switches,
      lines: () => {
        profile.radioLoad = radio.load;
        return perfLines(t, quality.label, profile, drive.world.getBodyCount(), {
          cars: drive.traffic?.cars.length ?? 0, peds: peds.peds.length, trams: drive.trams?.items.length ?? 0,
          parked: fleet.parked.length, chunks: view.stats.chunks, skids: drive.skids.length / 4, trail: drive.flow.trail.length,
        });
      },
    });
    let releaseDebug: (() => void) | null = null;
    // Debug row "Ovladač" (specs/gamepad.md "Ladění"): raw pad, mode, active device, module output.
    const padRow = h('pre.gp-debug', {});
    let padRowTimer = 0;
    engine.onEndFrameObservable.add(() => {
      if (++padRowTimer < 6) return;
      padRowTimer = 0;
      if (!padRow.isConnected || padRow.offsetParent === null) return;
      padRow.textContent = gamepad.debugLines();
    });
    const hp = hillPanel(tuning, { title: t('debugPanel'), copy: t('copyYaml'), copied: t('copied') }, {
      extra: [pp.el, padRow, ...(race ? [race.debugEl()] : [])],
      onToggle: (open) => {
        releaseDebug?.();
        releaseDebug = open ? overlays.open('debug') : null;
        if (open) pp.refresh();
      },
    });
    $('buttons').append(hp.button);
    document.body.append(hp.panel);
  }
  // Demo recording hooks (web/scripts/demo.ts): demo time, phase and the car, read only.
  if (demoPilot) {
    (window as unknown as Record<string, unknown>)['metroDemo'] = {
      state: () => ({ t: demoPilot.t, phase: demoPilot.phase, hopAt: demoPilot.hopAt, landAt: demoPilot.landAt, doneAt: demoPilot.doneAt,
        x: drive.car.x, y: drive.car.y, track: demoPilot.track, running: demoRuns(), firstFrameMs,
        queue: demoPilot.queue.map((c) => ({ x: c.x, y: c.y, speed: c.speed })), tram: demoPilot.tram?.cars.map((c) => ({ x: c.x, y: c.y })) ?? [] }),
      /** Stop the world at the og.png moment (the middle of the hop, or demo.og_at_s). */
      holdForOg: () => (demoCtl.og = true),
      /** Frame-by-frame mode: the world steps only on advance(n), n frames of 1 / drive.step_hz. */
      manual: () => (demoCtl.manual = true),
      advance: (n: number) => new Promise<void>((resolve) => {
        demoCtl.pending = n;
        demoCtl.settled = resolve;
      }),
    };
  }
  if (import.meta.env.DEV || params.has('debug')) {
    (window as unknown as Record<string, unknown>)['metro'] = {
      engine, view, drive, fleet, city, tuning, frameTimes, pilot, quality, gamepad, switches, profile, bench, peds, phone, passport, loop, taxi, drift, sprint, police: police.police, trafficSwitch, race, booths, fastTravel, photo, shops, weather, garage, carsHud, flow, coop, ships: shipView, engineAudio, farScenery,
      timing: () => ({ firstFrameMs, loadMs }),
      setCamera,
      appIcon,
      /** Debug teleport: puts the car at (x, y) heading h (radians) and snaps the camera. */
      teleport: async (x: number, y: number, h = 0) => {
        drive.spawn(x, y, h);
        view.carChanged();
        view.rig.snap(x, y, h, tuning);
        await streamer.preload(x, y, h, 9);
      },
    };
  }
}

main().catch((e: unknown) => {
  loadProgress?.stop();
  const el = document.getElementById('loading');
  if (el) {
    el.hidden = false;
    el.textContent = tr(locale, 'loadFailed', { error: String(e) });
    // The city pack failed (e.g. offline): offer the previous city (specs/cities.md "Edge cases").
    if (backCity !== null) {
      const a = document.createElement('a');
      a.href = cityUrl(location.href, backCity);
      a.textContent = `${tr(locale, 'back')} · ${cityIdNames[backCity]}`;
      a.style.pointerEvents = 'auto';
      el.append(document.createElement('br'), a);
    }
  }
  throw e;
});

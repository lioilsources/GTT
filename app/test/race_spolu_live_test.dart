import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:coop_core/coop_core.dart';
import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show Rot, Vector2;
import 'package:metropole/coop/coop_controller.dart' show nameWordsOf;
import 'package:metropole/coop/coop_env.dart';
import 'package:metropole/game/game_settings.dart';
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/loop/loop_controller.dart';
import 'package:metropole/loop/save_store.dart';
import 'package:metropole/phone/phone_controller.dart';
import 'package:metropole/race/race_controller.dart';
import 'package:world_engine/world_engine.dart';

/// A Spolu race of client F against a LOCAL coop server (specs/raceworld.md v2, F-230), in real
/// time: the game of NYC with a real coop client joins the room's open race on its own (another
/// client announced it, e.g. W `npm run smoke:race -- --external`), stands on grid slot 1, a point
/// car drives the laps, and the order of the results (`RACE_RESULT …`) must match the other
/// client's. Runs only with `RACE_COOP_SERVER=http://127.0.0.1:<port>`; never against a remote server.
///
///   (cd server/coop && COOP_ADDR=127.0.0.1:18091 COOP_ORIGINS='localhost:*' go run ./cmd/coop)
///   RACE_COOP_SERVER=http://127.0.0.1:18091 flutter test test/race_spolu_live_test.dart

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

class _MemStore implements SaveStore {
  final Map<String, Map<String, Object?>> saved = {};
  @override
  Future<Object?> read(String cityId) async => saved[cityId];
  @override
  Future<void> write(String cityId, Map<String, Object?> save) async => saved[cityId] = save;
}

final _server = Platform.environment['RACE_COOP_SERVER'] ?? '';
final _local = RegExp(r'^https?://(127\.0\.0\.1|localhost)(:\d+)?$').hasMatch(_server);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'joins the room race and finishes it with the server',
    () async {
      HttpOverrides.global = null; // the real network (the binding mocks HTTP)
      final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
      final src = _FilePack('../build/packs/nyc/');
      final cars = {
        for (final f in Directory('../content/cars').listSync().whereType<File>())
          for (final s in [parseCarSpec(f.readAsStringSync())]) s.id: s,
      };
      final g = MetropoleGame(
        GameAssets(
          city: await City.load(src),
          source: src,
          tuning: tuning,
          car: cars[tuning.cars.startCar]!,
          cars: cars,
          textures: await FacadeTextures.create(),
        ),
      );
      await g.preload();
      final phone = PhoneController(g, feedSeed: 1)..onToRoad = () {};
      final loop = LoopController(
        g,
        phone,
        store: _MemStore(),
        npc: null,
        saved: null,
        settingsGet: () => (scheme: 'a', night: false),
        settingsSet: (_) {},
      );
      final ct = tuning.coop;
      final client = CoopClient(
        CoopClientEnv(
          url: coopWsUrl(_server),
          tuning: ct,
          city: CityId.values.indexWhere((x) => x.id == 'nyc'),
          identity: IdentityStore(MemoryKeyStore(), secureBytes, nameWordsOf(ct.nameNumMax)),
          socket: ioSocket,
          wall: () => DateTime.now().millisecondsSinceEpoch,
        ),
      );
      final dir = await Directory.systemTemp.createTemp('race_live');
      final race = RaceController(g, phone, loop, settings: GameSettings(dir: () async => dir), coop: () => client)
        ..autoJoin = true;
      race.tracks = await RaceController.loadTracks(g);
      expect(race.tracks, isNotEmpty);

      final clock = Stopwatch()..start();
      final own = OwnPose();
      var last = 0.0, s = 0.0;
      const mps = 32.0;
      client.start(0);
      while (race.results.value == null && clock.elapsed.inMinutes < 15) {
        await Future<void>.delayed(const Duration(milliseconds: 30));
        final now = clock.elapsedMicroseconds / 1000, dt = (now - last) / 1000;
        last = now;
        final car = g.drive.car;
        final ses = race.session, d = race.def;
        if (ses != null && d != null) {
          final geo = d.geom;
          if (ses.hold || ses.race.phase != 'run' || (ses.me?.ms ?? -1) >= 0) {
            s = geo.project(car.x, car.y, car.layer, null, 0).s;
            car.body.linearVelocity = Vector2.zero();
          } else {
            s += mps * dt;
            final p = geo.at(s);
            car.body
              ..setTransform(Vector2(p.x, p.y), Rot.fromAngle(math.atan2(p.dirY, p.dirX)))
              ..linearVelocity = Vector2(p.dirX * mps, p.dirY * mps);
            car.setLayer(p.layer);
          }
        }
        own
          ..x = car.x
          ..y = car.y
          ..heading = car.heading
          ..speed = car.speed
          ..layer = car.layer;
        client.update(now, dt, own);
        race.update(dt, dt);
      }
      client.stop();
      final res = race.results.value;
      expect(res, isNotNull, reason: 'no results within 15 minutes');
      // ignore: avoid_print
      print('RACE_RESULT ${race.lastResult!.join(',')}');
      expect(res!.rows.where((r) => r.ai < 0).length, greaterThanOrEqualTo(2));
    },
    skip: _local ? null : 'set RACE_COOP_SERVER to a local coop server',
    timeout: const Timeout(Duration(minutes: 20)),
  );
}

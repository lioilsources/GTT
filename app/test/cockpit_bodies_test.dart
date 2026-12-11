import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:drive_core/drive_core.dart';
import 'package:flame/game.dart' show Vector2;
import 'package:flutter_test/flutter_test.dart';
import 'package:forge2d/forge2d.dart' show Aabb;
import 'package:metropole/game/metropole_game.dart';
import 'package:metropole/game/scene3d.dart';
import 'package:world_engine/world_engine.dart';

/// D4 (plan 09): from the cockpit every body the player's car can collide with and that stands in
/// the view within `near_world_m` is in the drawn 3D scene. The collision side is read from the
/// physics world (shape filters against the player's mask), the drawn side is the pick the 3D
/// views build their moving boxes from.

class _FilePack implements PackSource {
  _FilePack(this.root);
  final String root;
  @override
  Future<Uint8List> read(String path) async => File('$root$path').readAsBytes();
}

/// Landscape (controller) and portrait phone screens.
const _screens = [Size(852, 393), Size(393, 852)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());

  test('the pick follows the collision layers: a body the player can hit on any layer is drawn', () {
    for (final player in [-1, 0, 1]) {
      final pick = DynamicPick(carX: 0, carY: 0, nearM: tuning.camera.cockpit.nearWorldM, inTunnel: player < 0);
      for (final body in [-1, 0, 1]) {
        // Traffic and trams collide on the same layer (traffic.dart / trams.dart `same`).
        if (body == player) expect(pick.shown(body), isTrue, reason: 'player $player, body $body');
      }
      // Parked cars collide on the ground layer only (car.dart `_mask`).
      if (player == 0) expect(pick.near(10, -10) && !pick.inTunnel, isTrue);
    }
    final pick = DynamicPick(carX: 5, carY: 5, nearM: 300, inTunnel: false);
    expect([pick.near(304, 5), pick.near(306, 5), pick.near(5, -294), pick.near(5, -296)], [true, false, true, false]);
  });

  for (final (city, bench) in [('nyc', 'nyc'), ('prague', 'prague-letna')]) {
    final root = '../build/packs/$city/';
    final has = File('${root}manifest.pb').existsSync();
    test(
      '$bench: every collision body in the cockpit view is drawn',
      () async {
        await initializeForge2D();
        final src = _FilePack(root);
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
        )..onGameResize(Vector2(852, 393));
        await g.preload();
        final def = BenchRoute.fromJson(
          jsonDecode(File('../content/bench/$bench.json').readAsStringSync()) as Map<String, Object?>,
        );
        final pilot = Autopilot(resolveRoute(g.city.graph, def), tuning)..start(g.drive);
        // The autopilot drives through traffic; here everything is solid as in play.
        g.drive.traffic?.solid = true;
        g.drive.trams?.solid = true;
        g.drive.beforeStep = (step) => pilot.step(g.drive, g.drive.input, step);
        await g.streamer.preload(g.drive.car.x, g.drive.car.y, g.drive.car.heading);
        final ter = g.city.terrain;
        final c = tuning.camera.cockpit;
        // Only bodies this close matter for a crash; the query stays cheap.
        const reachM = 120.0;
        final seen = <String, int>{};
        for (var f = 0; f < 60 * 90 && !pilot.finished; f++) {
          // Let the streamer load chunks (file reads) between frames.
          if (f % 10 == 0) await Future<void>.delayed(const Duration(milliseconds: 2));
          g.update(1 / 60);
          if (f % 15 != 0) continue;
          final car = g.drive.car;
          final pick = DynamicPick.of(g, cockpit: true);
          final mask = car.maskBits;
          final shapes = g.drive.world.overlapAabb(
            Aabb(Vector2(car.x - reachM, car.y - reachM), Vector2(car.x + reachM, car.y + reachM)),
          );
          for (final size in _screens) {
            final view = scene3dPose(g, size, cockpit: true);
            for (final sh in shapes) {
              final fl = sh.filter;
              if (fl.categoryBits == catCar) continue; // the player's own car
              if (fl.categoryBits & mask == 0 || fl.maskBits & catCar == 0) continue; // cannot touch it
              // Buildings are the chunks' masses; zone posts are ground marks (specs/camera.md).
              if (fl.categoryBits & (catBuildings | catZone) != 0) continue;
              final b = sh.body.position;
              // A pushed body may be one physics step ahead of the pose its object copies back.
              final tol = 0.5 + sh.body.linearVelocity.length * 2 / tuning.drive.stepHz;
              bool at(double x, double y) => (x - b.x).abs() < tol && (y - b.y).abs() < tol;
              final String kind;
              final bool drawn;
              final int layer;
              if (fl.categoryBits == catTraffic) {
                final o = g.drive.traffic!.cars.where((o) => at(o.x, o.y)).firstOrNull;
                expect(o, isNotNull, reason: 'a traffic body without its car at $b');
                kind = o!.police ? 'police' : 'traffic';
                drawn = pick.traffic(o);
                layer = o.layer;
              } else if (fl.categoryBits == catTram) {
                final o = g.drive.trams!.items.where((o) => at(o.x, o.y)).firstOrNull;
                expect(o, isNotNull, reason: 'a tram body without its tram car at $b');
                kind = 'tram';
                drawn = pick.tram(o!);
                layer = o.layer;
              } else if (fl.categoryBits == catParked) {
                final o = g.fleet.parked.where((o) => at(o.x, o.y)).firstOrNull;
                expect(o, isNotNull, reason: 'a parked body without its car at $b');
                kind = 'parked';
                drawn = pick.parked(o!);
                layer = 0;
              } else if (fl.categoryBits == catFlying) {
                // A rammed traffic or parked car in the air (specs/ram.md) is still drawn as that car.
                final t = g.drive.traffic?.cars.where((o) => at(o.x, o.y)).firstOrNull;
                final p = t == null ? g.fleet.parked.where((o) => at(o.x, o.y)).firstOrNull : null;
                expect(t ?? p, isNotNull, reason: 'a flying body without its car at $b');
                kind = t != null ? (t.police ? 'police' : 'traffic') : 'parked'; // still that car, just rammed
                drawn = t != null ? pick.traffic(t) : pick.parked(p!);
                layer = t?.layer ?? 0;
              } else {
                fail('collision body of category ${fl.categoryBits} that the 3D views do not draw');
              }
              // In the view: a corner of its box (body and cabin height) on screen within near_world_m.
              final a = sh.aabb;
              final zg = ter.enabled ? ter.heightAt(b.x, b.y, layer) : 0.0;
              var inView = false;
              for (final x in [a.lowerBound.x, b.x, a.upperBound.x]) {
                for (final y in [a.lowerBound.y, b.y, a.upperBound.y]) {
                  for (final z in [zg + 0.3, zg + 1.4]) {
                    final p = view.toScreen(x, y, z);
                    if (p == null || view.depth(x, y, z) > c.nearWorldM) continue;
                    if (p.$1 >= 0 && p.$1 <= size.width && p.$2 >= 0 && p.$2 <= size.height) inView = true;
                  }
                }
              }
              if (!inView) continue;
              seen[kind] = (seen[kind] ?? 0) + 1;
              expect(
                drawn,
                isTrue,
                reason: '$kind at $b (layer $layer, player layer ${car.layer}) collides and is in the cockpit view',
              );
            }
          }
        }
        expect(seen['traffic'] ?? 0, greaterThan(0), reason: 'the drive met no traffic: $seen');
        // ignore: avoid_print
        print('$bench: bodies in the cockpit view $seen');
        g.onRemove();
      },
      skip: has ? false : 'no $city pack',
      timeout: const Timeout(Duration(minutes: 4)),
    );
  }
}

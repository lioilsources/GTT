import 'dart:io';

import 'package:feed_hub/feed_hub.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/core.dart';

/// The daily Shortcut and the map by fingers; same cases as web/test/shortcut.test.ts and phone.test.ts.
final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());

void main() {
  final t = tuning.route.shortcut;
  const pair = ShortcutPair(
    NavTarget(id: 'a', name: 'a', edge: 0, parkX: 0, parkY: 0),
    NavTarget(id: 'b', name: 'b', edge: 0, parkX: 10000, parkY: 0),
  );

  test('the clock waits at the start, runs outside it and stops at the goal', () {
    final s = Shortcut(pair, t, tuning.traffic.teleportM)..begin();
    expect(s.step(0.1, -200, 0), isNull);
    expect(s.target.id, 'a');
    expect(s.step(0.1, -t.startM + 1, 0), ShortcutEvent.start);
    expect(s.target.id, 'b');
    for (var i = 0; i < 50; i++) {
      s.step(0.1, 0, 0);
    }
    expect(s.time, 0);
    ShortcutEvent? ev;
    var x = 0.0;
    for (var i = 0; i < 1000 && ev == null; i++) {
      ev = s.step(0.1, x += 5, 0);
    }
    expect(ev, ShortcutEvent.done);
    expect(s.time, inInclusiveRange(17.5, 19));
  });

  test('a taxi or metro ride ends it', () {
    final s = Shortcut(pair, t, tuning.traffic.teleportM)..begin();
    s
      ..step(0.1, 0, 0)
      ..step(0.1, 50, 0);
    expect(s.step(0.1, 900, 0), ShortcutEvent.lost);
  });

  test('time and day', () {
    expect(shortcutTime(61.27), '1:01.2');
    expect(localDay(DateTime(2027, 1, 1, 23, 59)), 20819);
  });

  test('map: the point under the fingers stays there, zoom stays in its range', () {
    final c = MapCamera([0, 0, 20000, 0, 20000, 20000, 0, 20000], 9000, 9000, pad: 10, zoomMax: 12, zoomRate: 3, panPxS: 600)
      ..touch(400, 800, 200, 400, 0, 0, 4);
    expect(c.zoom, 4);
    final a = c.fit(400, 800), x = (220 - a.ox) / a.s, y = -(380 - a.oy) / a.s;
    c.touch(400, 800, 240, 410, 20, 30, 1.5);
    final b = c.fit(400, 800);
    expect(x * b.s + b.ox, closeTo(240, 1e-3));
    expect(-y * b.s + b.oy, closeTo(410, 1e-3));
    c.touch(400, 800, 200, 400, 0, 0, 100);
    expect(c.zoom, 12);
  });
}

import 'dart:io';

import 'package:drive_core/drive_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/core.dart';

// specs/controls.md v3 (handbrake button in A, B, C) and specs/drive.md v4 "Nápověda otočky";
// same cases as web/test/uturnHint.test.ts.
final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
const w = 400.0, h = 860.0;

ScreenPt centre(ScreenRect r) => (x: r.left + r.width / 2, y: r.top + r.height / 2);

ControlInput read(ControlScheme s) {
  final out = ControlInput();
  s.update(out);
  return out;
}

void main() {
  group('handbrake button (controls v3)', () {
    test('C keeps its rect; A and B use the same one', () {
      expect(SchemeC.handButton(w, h), handbrakeButtonRect(w, h));
    });

    test('A: a finger on the button is the handbrake and never steers; the thumb elsewhere steers', () {
      final a = SchemeA(tuning.controls);
      a.down(1, centre(handbrakeButtonRect(w, h)), w, h);
      a.move(1, (x: w, y: 300), w, h);
      var o = read(a);
      expect(o.handbrake, isTrue);
      expect(o.steer, 0);
      a.down(2, (x: 200, y: 600), w, h);
      a.move(2, (x: 300, y: 600), w, h);
      o = read(a);
      expect(o.handbrake, isTrue);
      expect(o.steer, 1);
      a.up(1);
      o = read(a);
      expect(o.handbrake, isFalse);
      expect(o.steer, 1);
      a.down(3, (x: 300, y: 200), w, h);
      expect(read(a).handbrake, isTrue);
    });

    test('B: the button is the handbrake, not the left half; a held half still steers', () {
      final b = SchemeB(tuning.controls);
      b.down(1, (x: 350, y: 500), w, h);
      b.down(2, centre(handbrakeButtonRect(w, h)), w, h);
      final o = read(b);
      expect(o.handbrake, isTrue);
      expect(o.steer, 1);
      expect(o.brake, 0);
      b.up(2);
      expect(read(b).handbrake, isFalse);
    });
  });

  group('U-turn hint (drive v4)', () {
    final u = tuning.drive.uturn;
    const dt = 1 / 60;
    List<BoostHintEvent?> hold(UturnHint hint, double s, double speed, {bool turned = false}) => [
      for (var i = 0; i < (s / dt).round(); i++) hint.step(dt, true, speed, turned),
    ];

    test('a press at U-turn speed held hint_after_s without a turn shows it once per press', () {
      final hint = UturnHint(tuning.drive, 0);
      expect(hold(hint, u.hintAfterS + 0.5, u.minMps + 1).where((e) => e == BoostHintEvent.show), hasLength(1));
      expect(hint.shown, 1);
      expect(hint.step(dt, false, 20, false), isNull);
      expect(hold(hint, u.hintAfterS + 0.1, u.minMps + 1), contains(BoostHintEvent.show));
      expect(hint.shown, 2);
    });

    test('slow presses, short taps and pauses show nothing', () {
      final hint = UturnHint(tuning.drive, 0);
      expect(hold(hint, 2, u.minMps - 1), isNot(contains(BoostHintEvent.show)));
      hint.step(dt, false, 20, false);
      expect(hold(hint, u.hintAfterS * 0.5, 20), isNot(contains(BoostHintEvent.show)));
      hint
        ..step(dt, false, 20, false)
        ..step(dt, true, 20, false);
      for (var i = 0; i < 200; i++) {
        expect(hint.step(0, true, 20, false), isNull);
      }
    });

    test('a turn means the player knows it: used, then never again; hint_max caps it', () {
      final hint = UturnHint(tuning.drive, 0);
      expect(hint.step(dt, true, 20, true), BoostHintEvent.used);
      expect(hint.shown, u.hintMax);
      expect(hold(hint, 2, 20), isNot(contains(BoostHintEvent.show)));
      expect(hold(UturnHint(tuning.drive, u.hintMax), 2, 20), isNot(contains(BoostHintEvent.show)));
    });

    test('text per scheme', () {
      expect(UturnHint.textFor(ControlSchemeId.a, keyboard: false), MessageKey.uturnHintA);
      expect(UturnHint.textFor(ControlSchemeId.b, keyboard: false), MessageKey.uturnHintB);
      expect(UturnHint.textFor(ControlSchemeId.c, keyboard: false), MessageKey.uturnHintC);
      expect(UturnHint.textFor(ControlSchemeId.c, keyboard: true), MessageKey.uturnHintKeys);
    });
  });
}

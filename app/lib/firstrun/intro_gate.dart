import 'dart:async';

import 'package:shared_gen/shared_gen.dart';

import '../game/pause.dart';
import 'intro_store.dart';

/// The intro card's glue (specs/firstrun.md "Úvodní karta"): while open it pauses the game like the
/// overlays of specs/pause.md; closing remembers it on the device and resumes the game.
class IntroGate {
  IntroGate(this.store, this.overlays);

  final IntroStore store;
  final OverlayRegistry overlays;
  bool _open = false;

  bool get isOpen => _open;

  void open() {
    if (_open) return;
    _open = true;
    overlays.register(GameOverlay.intro);
  }

  /// Closes the card once; returns the city to switch to (null = stay), or null when not open.
  CityId? close(CityId? target) {
    if (!_open) return null;
    _open = false;
    unawaited(store.remember());
    overlays.unregister(GameOverlay.intro);
    return target;
  }
}

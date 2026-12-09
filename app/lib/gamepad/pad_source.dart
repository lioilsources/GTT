import 'dart:async';

import 'package:gamepads/gamepads.dart';

/// One raw element change of a controller (the package's `GamepadEvent` without its useless iOS
/// timestamp, plans/M12_GAMEPAD.md J0).
typedef RawPadEvent = ({String id, String key, double value});

/// A controller that connected ([connected]) or disconnected.
typedef PadConnection = ({String id, String name, bool connected});

/// A connected controller.
typedef PadInfo = ({String id, String name});

/// Where controller events come from: the `gamepads` package, or a fake in tests.
abstract class PadSource {
  Stream<RawPadEvent> get events;
  Stream<PadConnection> get connections;

  /// Controllers connected now (those connected before start send no connection event).
  Future<List<PadInfo>> list();
}

/// The `gamepads` package (raw `Gamepads.events`, not `normalizedEvents`: the normaliser drops
/// analog face buttons, plans/M12_GAMEPAD.md J0).
class GamepadsPadSource implements PadSource {
  @override
  Stream<RawPadEvent> get events => Gamepads.events.map((e) => (id: e.gamepadId, key: e.key, value: e.value));

  @override
  Stream<PadConnection> get connections => Gamepads.connectionEvents.map(
    (e) => (id: e.gamepadId, name: e.name, connected: e.type == GamepadConnectionEventType.connected),
  );

  @override
  Future<List<PadInfo>> list() async {
    final pads = await Gamepads.list();
    final out = [for (final p in pads) (id: p.id, name: p.name)];
    // Every listed controller subscribes to the events; only the id and the name are needed here.
    for (final p in pads) {
      p.dispose();
    }
    return out;
  }
}

/// A source driven by hand (tests, and devices without the plugin).
class FakePadSource implements PadSource {
  final _events = StreamController<RawPadEvent>.broadcast(sync: true);
  final _connections = StreamController<PadConnection>.broadcast(sync: true);

  /// What [list] answers.
  final List<PadInfo> pads = [];

  @override
  Stream<RawPadEvent> get events => _events.stream;
  @override
  Stream<PadConnection> get connections => _connections.stream;
  @override
  Future<List<PadInfo>> list() async => List.of(pads);

  void connect(String id, String name, {bool event = true}) {
    pads.add((id: id, name: name));
    if (event) _connections.add((id: id, name: name, connected: true));
  }

  void disconnect(String id) {
    final p = pads.where((p) => p.id == id).firstOrNull;
    pads.removeWhere((p) => p.id == id);
    _connections.add((id: id, name: p?.name ?? '', connected: false));
  }

  void send(String id, String key, double value) => _events.add((id: id, key: key, value: value));
}

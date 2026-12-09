import 'dart:async';

import 'pad_keys.dart';
import 'pad_source.dart';

/// Adapter of client F (specs/gamepad.md "Ve hře"): keeps the last value of every element of the
/// first connected controller from the raw events and hands out its state in per mille once per
/// frame. Other controllers are ignored (a second player is out of scope).
class PadReader {
  PadReader(this.source);

  final PadSource source;
  StreamSubscription<RawPadEvent>? _ev;
  StreamSubscription<PadConnection>? _con;

  /// The controller read, null = none.
  String? id;
  String name = '';
  bool get connected => id != null;

  /// Axes lx, ly, rx, ry (−1000..1000, up positive) and buttons 0..15 (0..1000).
  final List<int> axes = List.filled(4, 0);
  final List<int> buttons = List.filled(16, 0);

  /// The last distinct raw keys with their values (debug row, plans/M12_GAMEPAD.md).
  final Map<String, double> raw = {};
  static const rawKeep = 16;

  /// Called on a change of [connected] (true = a controller is read now).
  void Function(bool connected)? onChange;

  void start() {
    _ev ??= source.events.listen(_event);
    _con ??= source.connections.listen(_connection);
  }

  /// Asks the source which controllers are connected (at start and after a return from the
  /// background: controllers connected before send no event). Errors (no plugin) = none.
  Future<void> refresh() async {
    List<PadInfo> pads;
    try {
      pads = await source.list();
    } catch (_) {
      pads = const [];
    }
    final cur = id;
    if (cur != null && !pads.any((p) => p.id == cur)) {
      _drop();
    }
    if (id == null && pads.isNotEmpty) _adopt(pads.first.id, pads.first.name);
  }

  void _connection(PadConnection c) {
    if (c.connected) {
      if (id == null) _adopt(c.id, c.name);
    } else if (c.id == id) {
      _drop();
      // Another controller may still be there.
      unawaited(refresh());
    }
  }

  void _adopt(String padId, String padName) {
    id = padId;
    name = padName;
    _zero();
    onChange?.call(true);
  }

  void _drop() {
    id = null;
    name = '';
    _zero();
    onChange?.call(false);
  }

  void _zero() {
    axes.fillRange(0, 4, 0);
    buttons.fillRange(0, 16, 0);
  }

  void _event(RawPadEvent e) {
    // An event of an unknown controller while none is read: it was connected before start.
    if (id == null) _adopt(e.id, name);
    if (e.id != id) return;
    raw.remove(e.key);
    raw[e.key] = e.value;
    if (raw.length > rawKeep) raw.remove(raw.keys.first);
    apply(e.key, e.value);
  }

  /// Applies one raw element value (public for tests).
  void apply(String key, double value) {
    switch (padKey(key)) {
      case PadButtonKey(:final index):
        buttons[index] = perMille(value, lo: 0);
      case PadAxisKey(:final axis):
        axes[axis] = perMille(value);
      case PadDpadKey(:final x):
        final neg = perMille(-value, lo: 0), pos = perMille(value, lo: 0);
        if (x) {
          buttons[PadIdx.left] = neg;
          buttons[PadIdx.right] = pos;
        } else {
          buttons[PadIdx.down] = neg;
          buttons[PadIdx.up] = pos;
        }
      case null:
        break;
    }
  }

  void dispose() {
    unawaited(_ev?.cancel());
    unawaited(_con?.cancel());
    _ev = null;
    _con = null;
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_gen/shared_gen.dart' show Tokens;

import 'focus_pick.dart';
import 'input_mix.dart';
import 'pad_drive.dart' show PadAnalog;

/// Overlays driven by the controller (specs/gamepad.md v2 "Překryvy ovladačem"): every open overlay
/// wraps its content in a [PadOverlay]; the newest one in the current route is the top one and gets
/// the overlay actions of the `gamepad` module (`nav_<d>`, `confirm`, `back`, `close`, `tab_prev`,
/// `tab_next`) and the right stick scroll.
class PadOverlayStack {
  final List<_PadOverlayState> _entries = [];
  int _seq = 0;

  /// The active input device (the game sets its controller's); the focus ring is drawn only while
  /// it is the controller or the keyboard.
  final device = ValueNotifier<InputDevice>(InputDevice.touch);

  /// Overlays mounted now (oldest first).
  int get length => _entries.length;

  _PadOverlayState? get _top {
    _PadOverlayState? best;
    for (final e in _entries) {
      if (!e.mounted || !e._inCurrentRoute) continue;
      if (best == null || e._seq > best._seq) best = e;
    }
    return best;
  }

  /// True while some overlay of the current route takes the controller.
  bool get active => _top != null;

  /// Runs an overlay action on the top overlay; false when there is none (the caller falls back).
  bool handle(String action) {
    final t = _top;
    if (t == null) return false;
    switch (action) {
      case 'nav_up' || 'nav_down' || 'nav_left' || 'nav_right':
        t.move(action.substring(4));
      case 'confirm':
        t.activateFocused();
      case 'back':
        t.back();
      case 'close':
        t.close();
      case 'tab_prev' || 'tab_next':
        t.tab(action == 'tab_next' ? 1 : -1);
      default:
        return false;
    }
    return true;
  }

  /// The focus ring of the top overlay in its local coordinates (tests); null = not drawn.
  @visibleForTesting
  Rect? get debugRing => _top?._ring.value;

  /// Scrolls the list with the focus, or the first vertical list of the top overlay, by [dy]
  /// logical px (positive = down); false when nothing scrolled.
  bool scroll(double dy) => _top?.scroll(dy) ?? false;

  (BuildContext, bool Function(PadAnalog a))? _analog;

  /// The widget at [c] (the Map) takes the analog controls while its overlay is the top one; null
  /// [f] gives them back.
  void setAnalog(BuildContext c, bool Function(PadAnalog a)? f) {
    if (f != null) {
      _analog = (c, f);
    } else if (_analog?.$1 == c) {
      _analog = null;
    }
  }

  bool analog(PadAnalog a) {
    final h = _analog, t = _top;
    if (h == null || t == null || !h.$1.mounted) return false;
    return h.$1.findAncestorStateOfType<_PadOverlayState>() == t && h.$2(a);
  }

  void _add(_PadOverlayState s) {
    s._seq = ++_seq;
    _entries.add(s);
  }

  void _remove(_PadOverlayState s) {
    _entries.remove(s);
    // The overlay below takes the focus back (after this frame's tree changes).
    SchedulerBinding.instance.addPostFrameCallback((_) => _top?._ensureFocus());
  }
}

/// The scrollable around [c] (no inherited dependency: the overlay looks up outside of build).
ScrollableState? _scrollableOf(BuildContext c) => c.findAncestorStateOfType<ScrollableState>();

/// The app's overlay stack (one per app, like [gamepad]).
final padOverlays = PadOverlayStack();

/// An overlay whose only way out is [close] (the NPC dialogue's `DialogueView.padWrap`); a new
/// [step] focuses the main element again.
Widget padWrapClose(Widget view, {required VoidCallback close, required Object step}) =>
    PadOverlay(onClose: close, focusKey: step, child: view);

/// Marks the main element of an overlay: on open and after an app or tab switch the focus goes to
/// the most deeply marked focusable element (a mark inside a marked area wins), among equals the
/// first filled button, then the first in reading order.
class PadPrimary extends StatelessWidget {
  const PadPrimary({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Makes a plain tap target (a [GestureDetector]) focusable and activatable by `confirm`.
class PadFocusable extends StatelessWidget {
  const PadFocusable({super.key, required this.onActivate, required this.child});
  final VoidCallback? onActivate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final f = onActivate;
    return FocusableActionDetector(
      enabled: f != null,
      actions: {if (f != null) ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => f())},
      child: child,
    );
  }
}

/// One overlay taking the controller (specs/gamepad.md v2 "Překryvy ovladačem").
///
/// - [onClose]: the overlay's Close button (`close` ≡, and `back` B at the top level). Without it
///   `close` goes to the enclosing [PadOverlay] (a sub-page of the phone closes the phone), and at
///   the top `back` activates the main element (a card without close, e.g. the result).
/// - [onBack]: one level back (phone app → home, sub-page → list); returns true when it went back.
/// - [onTab]: L1 / R1 tab switch; without it a [TabBar] inside the overlay is switched; nested
///   overlays without tabs pass it to the enclosing one.
/// - [onNav]: `nav_<d>` with no element in that direction (the feed pages its cards); returns
///   true when it did something.
/// - [focusKey]: a new value (another app or tab) moves the focus to the main element again.
class PadOverlay extends StatefulWidget {
  const PadOverlay({
    super.key,
    required this.child,
    this.onClose,
    this.onBack,
    this.onTab,
    this.onNav,
    this.focusKey,
    this.stack,
  });

  final Widget child;
  final VoidCallback? onClose;
  final bool Function()? onBack;
  final void Function(int delta)? onTab;
  final bool Function(String dir)? onNav;
  final Object? focusKey;

  /// Defaults to [padOverlays].
  final PadOverlayStack? stack;

  @override
  State<PadOverlay> createState() => _PadOverlayState();
}

class _PadOverlayState extends State<PadOverlay> {
  final _scope = FocusScopeNode(debugLabel: 'PadOverlay');
  final _ring = ValueNotifier<Rect?>(null);
  late PadOverlayStack _stack;
  int _seq = 0;
  bool _ringPending = false;

  @override
  void initState() {
    super.initState();
    _stack = widget.stack ?? padOverlays;
    _stack._add(this);
    FocusManager.instance.addListener(_focusChanged);
    _stack.device.addListener(_scheduleRing);
    SchedulerBinding.instance.addPostFrameCallback((_) => focusMain());
  }

  @override
  void didUpdateWidget(PadOverlay old) {
    super.didUpdateWidget(old);
    if (old.focusKey != widget.focusKey) {
      SchedulerBinding.instance.addPostFrameCallback((_) => focusMain());
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusChanged);
    _stack.device.removeListener(_scheduleRing);
    _stack._remove(this);
    _scope.dispose();
    _ring.dispose();
    super.dispose();
  }

  ModalRoute<Object?>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  bool get _inCurrentRoute => _route?.isCurrent ?? true;

  bool get _isTop => identical(_stack._top, this);

  _PadOverlayState? get _parent => context.findAncestorStateOfType<_PadOverlayState>();

  // --- focus candidates ---

  /// The focusable elements of this overlay the controller can reach now, with their global rects.
  List<(FocusNode, Rect)> _candidates() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return const [];
    final bounds = box.localToGlobal(Offset.zero) & box.size;
    final out = <(FocusNode, Rect)>[];
    for (final n in _scope.traversalDescendants) {
      final c = n.context;
      if (c == null || !c.mounted || n is FocusScopeNode) continue;
      final r = c.findRenderObject();
      if (r is! RenderBox || !r.attached || !r.hasSize) continue;
      final rect = n.rect;
      if (rect.isEmpty || !_reachable(c, rect.center, bounds)) continue;
      out.add((n, rect));
    }
    return out;
  }

  /// A point the controller can reach: inside the overlay, or beyond it only along a list that can
  /// scroll it into view; elements on other pages of a page view (tabs) are not reachable.
  static bool _reachable(BuildContext c, Offset p, Rect bounds) {
    var scrollsX = false, scrollsY = false;
    ScrollableState? s = _scrollableOf(c);
    while (s != null) {
      final r = s.context.findRenderObject();
      if (r is RenderBox && r.attached && r.hasSize) {
        final vp = r.localToGlobal(Offset.zero) & r.size;
        // A list that is itself out of sight (a neighbouring page of a pager) is not reachable.
        if (!vp.overlaps(bounds)) return false;
        final vertical = s.axisDirection == AxisDirection.down || s.axisDirection == AxisDirection.up;
        final paged = s.position is PageMetrics || s.widget.physics is PageScrollPhysics;
        if (vertical) {
          if (p.dx < vp.left || p.dx > vp.right) return false;
          if (paged && (p.dy < vp.top || p.dy > vp.bottom)) return false;
          if (!paged) scrollsY = true;
        } else {
          if (p.dy < vp.top || p.dy > vp.bottom) return false;
          if (paged && (p.dx < vp.left || p.dx > vp.right)) return false;
          if (!paged) scrollsX = true;
        }
      }
      s = _scrollableOf(s.context);
    }
    if (!scrollsX && (p.dx < bounds.left || p.dx > bounds.right)) return false;
    if (!scrollsY && (p.dy < bounds.top || p.dy > bounds.bottom)) return false;
    return true;
  }

  bool _within(FocusNode? n) => n != null && n != _scope && n.ancestors.contains(_scope);

  /// The main element: the first in reading order inside the first [PadPrimary], else the first
  /// filled button, else the first element.
  FocusNode? _main(List<(FocusNode, Rect)> cs) {
    if (cs.isEmpty) return null;
    final order = readingOrder([for (final (_, r) in cs) (x: r.center.dx, y: r.center.dy)]);
    final sorted = [for (final i in order) cs[i].$1];
    // Marks between the element and this overlay: the most deeply marked elements win (a mark
    // inside a marked area, e.g. the main button of a phone app), then filled buttons.
    final self = context as Element;
    (int, bool) marks(FocusNode n) {
      var depth = 0, filled = false;
      n.context!.visitAncestorElements((e) {
        if (identical(e, self)) return false;
        final w = e.widget;
        if (w is PadPrimary) depth++;
        if (w is FilledButton) filled = true;
        return true;
      });
      return (depth, filled);
    }

    final m = [for (final n in sorted) marks(n)];
    var best = 0;
    for (var i = 1; i < sorted.length; i++) {
      final (d, f) = m[i];
      final (bd, bf) = m[best];
      if (d > bd || (d == bd && f && !bf)) best = i;
    }
    return sorted[best];
  }

  void _focus(FocusNode n, {String dir = 'up'}) {
    n.requestFocus();
    final c = n.context;
    if (c == null) return;
    Scrollable.ensureVisible(
      c,
      alignmentPolicy: dir == 'down' || dir == 'right'
          ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
          : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
    _scheduleRing();
  }

  /// Focuses the main element (on open, after an app or tab switch).
  void focusMain() {
    if (!mounted || !_isTop) return;
    final m = _main(_candidates());
    if (m != null) {
      _focus(m);
    } else if (!_scope.hasFocus) {
      _scope.requestFocus();
    }
  }

  void _ensureFocus() {
    if (mounted && !_within(FocusManager.instance.primaryFocus)) focusMain();
  }

  // --- actions ---

  void move(String dir) {
    final cur = FocusManager.instance.primaryFocus;
    final cs = _candidates();
    final i = _within(cur) ? cs.indexWhere((e) => e.$1 == cur) : -1;
    if (i < 0) {
      final m = _main(cs);
      if (m != null) {
        _focus(m);
      } else if (widget.onNav?.call(dir) ?? false) {
        _refocusSoon();
      }
      return;
    }
    final from = cs[i].$2.center;
    final others = [
      for (var j = 0; j < cs.length; j++)
        if (j != i) cs[j],
    ];
    final k = pickFocus((x: from.dx, y: from.dy), [for (final (_, r) in others) (x: r.center.dx, y: r.center.dy)], dir);
    if (k != null) {
      _focus(others[k].$1, dir: dir);
    } else if (widget.onNav?.call(dir) ?? false) {
      _refocusSoon();
    }
  }

  void activateFocused() {
    final cur = FocusManager.instance.primaryFocus;
    if (!_within(cur)) {
      focusMain();
      return;
    }
    final c = cur!.context;
    if (c != null) Actions.maybeInvoke(c, const ActivateIntent());
  }

  void back() {
    if (widget.onBack?.call() ?? false) {
      _refocusSoon();
      return;
    }
    final close = widget.onClose;
    if (close != null) {
      close();
      return;
    }
    final p = _parent;
    if (p != null) {
      p.back();
      return;
    }
    // A card without close is confirmed with its main element.
    final m = _main(_candidates());
    final c = m?.context;
    if (c != null) Actions.maybeInvoke(c, const ActivateIntent());
  }

  void close() {
    final close = widget.onClose;
    if (close != null) {
      close();
      return;
    }
    final p = _parent;
    if (p != null) {
      p.close();
      return;
    }
    back();
  }

  void tab(int delta) {
    final f = widget.onTab;
    if (f != null) {
      f(delta);
      _refocusSoon();
      return;
    }
    final tc = _tabController();
    if (tc != null) {
      final n = (tc.index + delta).clamp(0, tc.length - 1);
      if (n == tc.index) return;
      void done() {
        if (tc.indexIsChanging) return;
        tc.removeListener(done);
        _refocusSoon();
      }

      tc.addListener(done);
      tc.animateTo(n);
      return;
    }
    _parent?.tab(delta);
  }

  void _refocusSoon() {
    SchedulerBinding.instance.addPostFrameCallback((_) => focusMain());
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// The controller of the first [TabBar] inside this overlay.
  TabController? _tabController() {
    TabController? found;
    void visit(Element e) {
      if (found != null) return;
      final w = e.widget;
      if (w is TabBar) {
        found = w.controller ?? DefaultTabController.maybeOf(e);
        if (found != null) return;
      }
      e.visitChildElements(visit);
    }

    (context as Element).visitChildElements(visit);
    return found;
  }

  bool scroll(double dy) {
    final cur = FocusManager.instance.primaryFocus;
    ScrollableState? s;
    if (_within(cur) && cur!.context != null) {
      s = _scrollableOf(cur.context!);
      while (s != null && !_vertical(s)) {
        s = _scrollableOf(s.context);
      }
    }
    s ??= _firstVertical();
    if (s == null) return false;
    final p = s.position;
    if (!p.hasContentDimensions) return false;
    final sign = s.axisDirection == AxisDirection.up ? -1 : 1;
    final to = (p.pixels + sign * dy).clamp(p.minScrollExtent, p.maxScrollExtent);
    if (to == p.pixels) return false;
    p.jumpTo(to);
    return true;
  }

  static bool _vertical(ScrollableState s) =>
      (s.axisDirection == AxisDirection.down || s.axisDirection == AxisDirection.up) &&
      s.position.hasContentDimensions &&
      s.position.maxScrollExtent > s.position.minScrollExtent;

  ScrollableState? _firstVertical() {
    ScrollableState? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is ScrollableState && _vertical(e.state as ScrollableState)) {
        found = e.state as ScrollableState;
        return;
      }
      e.visitChildElements(visit);
    }

    (context as Element).visitChildElements(visit);
    return found;
  }

  // --- focus ring ---

  void _focusChanged() {
    if (!mounted) return;
    // The focused element went away (the content changed): the main element takes it.
    if (_isTop && FocusManager.instance.primaryFocus == _scope) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && FocusManager.instance.primaryFocus == _scope) focusMain();
      });
    }
    _scheduleRing();
  }

  void _scheduleRing() {
    if (_ringPending || !mounted) return;
    _ringPending = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _ringPending = false;
      _updateRing();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _updateRing() {
    if (!mounted) return;
    final d = _stack.device.value;
    final cur = FocusManager.instance.primaryFocus;
    Rect? r;
    if (d != InputDevice.touch && _isTop && _within(cur) && cur!.context != null && cur.context!.mounted) {
      final box = context.findRenderObject();
      final ro = cur.context!.findRenderObject();
      if (box is RenderBox && box.attached && ro is RenderBox && ro.attached && ro.hasSize) {
        final g = cur.rect;
        r = Rect.fromPoints(box.globalToLocal(g.topLeft), box.globalToLocal(g.bottomRight));
      }
    }
    // A moving element (a sliding card) is followed until it stands still.
    final moved = r != null && r != _ring.value;
    _ring.value = r;
    if (moved) _scheduleRing();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollNotification>(
    onNotification: (_) {
      _scheduleRing();
      return false;
    },
    child: FocusScope(
      node: _scope,
      child: FocusTraversalGroup(
        child: CustomPaint(foregroundPainter: _RingPainter(_ring), child: widget.child),
      ),
    ),
  );
}

/// The focus ring (`color.gamepad.focus` with a `focusGlow` halo).
class _RingPainter extends CustomPainter {
  _RingPainter(this.rect) : super(repaint: rect);
  final ValueNotifier<Rect?> rect;

  static const _width = 2.0, _glow = 6.0, _radius = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final r = rect.value;
    if (r == null) return;
    final rr = RRect.fromRectAndRadius(r.inflate(_width), const Radius.circular(_radius));
    canvas
      ..drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _glow
          ..color = const Color(Tokens.colorGamepadFocusGlow),
      )
      ..drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _width
          ..color = const Color(Tokens.colorGamepadFocus),
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.rect != rect;
}

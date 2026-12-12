import 'dart:math' as math;

import 'package:feed_hub/feed_hub.dart' hide Navigator;
import 'package:flutter/material.dart';
import 'package:game_loop/game_loop.dart' show opponentIndex;
import 'package:mg_api/mg_api.dart';
import 'package:npc_dialogue/npc_dialogue.dart';
import 'package:shared_gen/shared_gen.dart';

import '../gamepad/pad_overlay.dart';
import 'phone_controller.dart';
import 'phone_sheet.dart';

/// The Feed app (specs/phone.md v10 "Gesta karty"): a [FeedPager] of host cards in a ring; gestures
/// map to feed rules actions (specs/feed.md v3).
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key, required this.phone});
  final PhoneController phone;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> with SingleTickerProviderStateMixin {
  late final _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phone = widget.phone;
    String tx(MessageKey k, [Map<String, Object> a = const {}]) => phoneText(context, k, a);
    final top = [
      for (final f in [...phone.feedTop]) ?f(context),
    ];
    final pager = LayoutBuilder(
      builder: (context, box) => FeedPager(
        state: phone.deck,
        tuning: phone.tuning.phone,
        onAction: phone.act,
        goLabel: tx(MessageKey.feedGo),
        lessLabel: tx(MessageKey.feedLess),
        card: (s, at) => _card(context, s, at, box.biggest),
        done: () => _done(context),
      ),
    );
    // The controller (specs/gamepad.md v2 "Překryvy ovladačem"): "Jedu" has the focus; down and up
    // page the cards like a swipe, left is "Méně"; B and ≡ go to the phone.
    return PadOverlay(
      onNav: (d) {
        final op = switch (d) {
          'down' => FeedOp.next,
          'up' => FeedOp.prev,
          'left' => FeedOp.less,
          _ => null,
        };
        if (op == null || !phone.rules.legalActions(phone.deck).contains(op)) return false;
        phone.act(op);
        return true;
      },
      focusKey: phone.deck.at,
      child: top.isEmpty
          ? pager
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...top,
                Expanded(child: pager),
              ],
            ),
    );
  }

  Widget _done(BuildContext context) {
    String tx(MessageKey k) => phoneText(context, k);
    return ColoredBox(
      color: const Color(Tokens.colorPhoneScreen),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tx(MessageKey.feedDone),
              style: const TextStyle(
                color: Color(Tokens.colorUiText),
                fontSize: Tokens.fontSpeed,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: Tokens.spaceSm),
            Text(tx(MessageKey.feedDoneHint), style: const TextStyle(color: Color(Tokens.colorUiTextMuted))),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, FeedState s, int at, Size size) {
    final phone = widget.phone;
    final c = s.deck[at];
    String tx(MessageKey k, [Map<String, Object> a = const {}]) => phoneText(context, k, a);
    final d = formatDistance(c.distDm / 10, phone.game.city.imperial, phone.tuning.nav);
    final name = c.game == 'challenge' ? tx(MessageKey.feedChallenge) : tx(messageKey('mg_${c.game}'));
    final liked = s.liked.contains(c.spot);
    final tags = [
      (tx(messageKey('engine_${c.engine}')), false),
      if (c.local) (tx(MessageKey.feedLocal), true),
      ([phone.spotName(c.spot), if (c.district.isNotEmpty) c.district].join(' · '), false),
      ('${tx(d.key, d.args)} · ${tx(MessageKey.feedDriveMin, {'min': driveMinutes(c.driveS)})}', false),
      (tx(MessageKey.feedReward, {'cash': c.reward}), false),
      (tx(MessageKey.difficulty, {'level': c.difficulty}), false),
    ];
    final chars = dialogueSession?.pack.characters ?? const [];
    // Host = characters[fnv1a(spotId) mod n], as the minigame rival and the booth host.
    final hi = opponentIndex(c.spot, chars.length);
    final hostId = hi < 0 ? null : chars[hi].id;
    final ph = phone.tuning.phone;
    Widget portrait(double bustHeight) => AnimatedBuilder(
      animation: _bob,
      builder: (context, child) =>
          Transform.translate(offset: Offset(0, -5 * Curves.easeInOut.transform(_bob.value)), child: child),
      child: _HostPortrait(id: hostId, height: bustHeight),
    );
    final info = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tx(messageKey('feedHost${c.host + 1}')),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(Tokens.colorUiText),
            fontSize: Tokens.fontHud,
            fontStyle: FontStyle.italic,
          ),
        ),
        const SizedBox(height: Tokens.spaceXs),
        Text.rich(
          TextSpan(
            text: name,
            children: [
              if (liked)
                TextSpan(
                  text: '  ♥ ${tx(MessageKey.feedLiked)}',
                  style: const TextStyle(color: Color(Tokens.colorPhoneLiked), fontSize: Tokens.fontHudSmall),
                ),
            ],
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(Tokens.colorUiText),
            fontSize: Tokens.fontSpeed,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: Tokens.spaceSm),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Tokens.spaceXs,
          runSpacing: Tokens.spaceXs,
          children: [for (final (text, local) in tags) _Tag(text: text, local: local)],
        ),
        const SizedBox(height: Tokens.spaceMd),
        FractionallySizedBox(
          widthFactor: 0.7,
          // "Jedu" never starts a drag (specs/phone.md v5).
          child: FeedNoDrag(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(Tokens.colorPhoneGo),
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () {
                if (phone.deck.at == at && !phone.deck.over) phone.act(FeedOp.accept);
              },
              child: Text(
                tx(MessageKey.feedGo),
                style: const TextStyle(
                  color: Color(Tokens.colorUiText),
                  fontSize: Tokens.fontHud,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: Tokens.spaceSm),
        Text(
          '${tx(MessageKey.feedCount, {'n': at + 1, 'total': s.deck.length})} · ${tx(MessageKey.feedHint)}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(Tokens.colorUiTextFaint), fontSize: Tokens.fontHudSmall),
        ),
      ],
    );
    return FeedCardLayout(size: size, tuning: ph, portrait: portrait, info: info);
  }
}

/// Card layout (specs/phone.md v10 "Rozvržení karty"): a narrow card has the portrait on top with at
/// least `feed_host_min_pct` of the height; a wide card (landscape) has the portrait column on the left
/// (`feed_wide_host_pct` of the width, full height) and the text on the right. The text never pushes
/// the portrait out: it is scaled down as a whole.
class FeedCardLayout extends StatelessWidget {
  const FeedCardLayout({
    super.key,
    required this.size,
    required this.tuning,
    required this.portrait,
    required this.info,
  });

  /// The feed area (one page).
  final Size size;
  final TuningPhone tuning;

  /// The host portrait for a bust at most `bustHeight` tall.
  final Widget Function(double bustHeight) portrait;
  final Widget info;

  @override
  Widget build(BuildContext context) {
    const pad = Tokens.spaceLg;
    final ph = tuning;
    final wide = feedWideCard(size.width, size.height);
    Widget fit(double width) => FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(width: width, child: info),
    );
    final inner = Size(math.max(0, size.width - 2 * pad), math.max(0, size.height - 2 * pad));
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(Tokens.colorPhoneCardTop), Color(Tokens.colorPhoneCard)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(pad),
        child: wide
            // Wide card (landscape, v10): the portrait column on the left over the full height, text on the right.
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: inner.width * ph.feedWideHostPct / 100, child: portrait(inner.height)),
                  const SizedBox(width: Tokens.spaceMd),
                  Expanded(
                    child: LayoutBuilder(builder: (context, box) => Center(child: fit(box.maxWidth))),
                  ),
                ],
              )
            // Narrow card: the portrait on top keeps at least feed_host_min_pct of the card height.
            : Column(
                children: [
                  Expanded(child: portrait(size.height * hostBustHeight)),
                  const SizedBox(height: Tokens.spaceSm),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: math.max(0, inner.height * (100 - ph.feedHostMinPct) / 100 - Tokens.spaceSm),
                    ),
                    child: fit(inner.width),
                  ),
                ],
              ),
      ),
    );
  }
}

// ---------- pure gesture maths (specs/phone.md v5, unit-tested)

enum FeedAxis { vertical, horizontal }

/// Axis lock: none until the finger moves `lockPx` in either axis, then the larger component wins.
FeedAxis? feedLockAxis(double dx, double dy, double lockPx) {
  if (math.max(dx.abs(), dy.abs()) < lockPx) return null;
  return dy.abs() >= dx.abs() ? FeedAxis.vertical : FeedAxis.horizontal;
}

/// Release velocity (px/s): travel from the oldest sample within `windowMs` of the last one to the last.
double feedReleaseVelocity(List<({double t, double p})> samples, int windowMs) {
  if (samples.isEmpty) return 0;
  final last = samples.last;
  final first = samples.firstWhere((x) => x.t >= last.t - windowMs);
  final dt = last.t - first.t;
  return dt > 0 ? (last.p - first.p) * 1000 / dt : 0;
}

/// Strip offset for a vertical drag: 1:1 towards an existing page, rubber band otherwise.
double feedStripOffset(double dy, bool hasPrev, bool hasNext, TuningPhone ph) {
  final exists = dy < 0 ? hasNext : (dy > 0 ? hasPrev : true);
  return exists ? dy : dy * ph.feedRubber;
}

/// Vertical release: the action to commit ([FeedOp.next] up, [FeedOp.prev] down) or null.
FeedOp? feedVerticalRelease(double dy, double v, double h, bool hasPrev, bool hasNext, TuningPhone ph) {
  if (dy == 0 || !(dy < 0 ? hasNext : hasPrev)) return null;
  final along = dy < 0 ? -v : v;
  final far = dy.abs() > h * ph.feedCommitPct / 100;
  return far || along > ph.feedFlickPxS ? (dy < 0 ? FeedOp.next : FeedOp.prev) : null;
}

/// Sideways release: [FeedOp.accept] (right), [FeedOp.less] (left) or null to return.
FeedOp? feedSideRelease(double dx, double v, TuningPhone ph) {
  if (dx == 0) return null;
  final along = dx < 0 ? -v : v;
  return dx.abs() > ph.swipePx || along > ph.feedFlickPxS ? (dx > 0 ? FeedOp.accept : FeedOp.less) : null;
}

/// Card tilt (degrees) around its bottom edge centre for a sideways drag over a `w` wide feed.
double feedTiltDeg(double dx, double w, TuningPhone ph) => w > 0 ? ph.feedTiltDeg * dx / w : 0;

/// Card layout (v10): wide (portrait left) when the feed is at least as wide as tall.
bool feedWideCard(double w, double h) => w > 0 && h > 0 && w >= h;

/// Page pitch (v10): card height plus the gap between pages.
double feedPagePitch(double h, TuningPhone ph) => h + ph.feedGapPx;

/// Outgoing card (v10) at strip offset `y`: scale towards feed_scale_pct and dim overlay opacity.
({double scale, double dim}) feedOutgoing(double y, double pitch, TuningPhone ph) {
  final q = pitch > 0 ? math.min(1.0, y.abs() / pitch) : 0.0;
  return (scale: 1 - q * (100 - ph.feedScalePct) / 100, dim: q);
}

/// Ring neighbours (specs/feed.md v3): previous and next index, null in a deck of one.
({int prev, int next})? feedRingNeighbours(int at, int n) =>
    n > 1 ? (prev: (at - 1 + n) % n, next: (at + 1) % n) : null;

/// Opacity of the sideways action hint.
double feedHintOpacity(double dx, TuningPhone ph) => math.min(1, dx.abs() / ph.swipePx);

// ---------- pager

/// Marks a child (the "Jedu" button) whose touches never start a feed drag.
class FeedNoDrag extends StatelessWidget {
  const FeedNoDrag({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    // Child listeners see the pointer before the pager's own listener.
    onPointerDown: (e) => context.findAncestorStateOfType<_FeedPagerState>()?._ignored.add(e.pointer),
    child: child,
  );
}

/// TikTok-like vertical ring of pages (previous card, current card, next card; feedDone only after
/// `over`, specs/phone.md v10): dragging only changes transforms; the pages are rebuilt only when
/// [state] changes.
class FeedPager extends StatefulWidget {
  const FeedPager({
    super.key,
    required this.state,
    required this.tuning,
    required this.onAction,
    required this.card,
    required this.done,
    required this.goLabel,
    required this.lessLabel,
  });

  final FeedState state;
  final TuningPhone tuning;
  final void Function(FeedOp op) onAction;
  final Widget Function(FeedState s, int at) card;
  final Widget Function() done;
  final String goLabel, lessLabel;

  @override
  State<FeedPager> createState() => _FeedPagerState();
}

class _FeedPagerState extends State<FeedPager> with SingleTickerProviderStateMixin {
  late final _snap = AnimationController(vsync: this);

  /// Strip offset (y) and sideways card offset (x).
  final _offset = ValueNotifier(Offset.zero);
  final _ignored = <int>{};
  int? _pointer;
  Offset _start = Offset.zero;
  FeedAxis? _axis;
  double _d = 0;
  final _samples = <({double t, double p})>[];
  Duration _lastTap = const Duration(days: -1);
  FeedState? _builtFor;
  Size _builtSize = Size.zero;
  List<Widget> _pages = const [];
  Size _size = Size.zero;

  TuningPhone get _ph => widget.tuning;

  /// Paging needs a second card (specs/feed.md v3 ring); a deck of one and feedDone rubber-band.
  bool get _ring => !widget.state.over && widget.state.card != null && widget.state.deck.length > 1;
  bool get _hasNext => _ring;
  bool get _hasPrev => _ring;
  bool get _hasCard => !widget.state.over && widget.state.card != null;
  double get _pitch => feedPagePitch(_size.height, _ph);
  bool get _busy => _snap.isAnimating;

  @override
  void didUpdateWidget(FeedPager old) {
    super.didUpdateWidget(old);
    if (!identical(old.state, widget.state)) {
      // The committed page is now the current one: re-centre without a jump.
      _snap.stop();
      _offset.value = Offset.zero;
    }
  }

  @override
  void dispose() {
    _snap.dispose();
    _offset.dispose();
    super.dispose();
  }

  void _tween(Offset to, [VoidCallback? done]) {
    final from = _offset.value;
    final ms = _ph.feedSnapMs;
    if (ms <= 0) {
      _offset.value = to;
      done?.call();
      return;
    }
    final anim = CurvedAnimation(parent: _snap, curve: Curves.easeOutCubic);
    void tick() => _offset.value = Offset.lerp(from, to, anim.value)!;
    _snap
      ..duration = Duration(milliseconds: ms)
      ..value = 0;
    _snap.addListener(tick);
    _snap.forward().whenCompleteOrCancel(() {
      _snap.removeListener(tick);
      anim.dispose();
      // Stopped by a new state (didUpdateWidget) or dispose: no action.
      if (!mounted || _snap.status != AnimationStatus.completed) return;
      final before = widget.state;
      done?.call();
      // An action that changed nothing (should not happen) must not leave the strip off-centre.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(before, widget.state) && done != null) _offset.value = Offset.zero;
      });
    });
  }

  void _down(PointerDownEvent e) {
    if (_ignored.remove(e.pointer) || _busy || _pointer != null) return;
    _pointer = e.pointer;
    _start = e.localPosition;
    _axis = null;
    _d = 0;
    _samples.clear();
  }

  void _track(PointerEvent e) {
    final dx = e.localPosition.dx - _start.dx, dy = e.localPosition.dy - _start.dy;
    _axis ??= feedLockAxis(dx, dy, _ph.feedAxisLockPx);
    final axis = _axis;
    if (axis == null) return;
    _d = axis == FeedAxis.vertical ? dy : dx;
    final t = e.timeStamp.inMicroseconds / 1000;
    _samples.add((t: t, p: _d));
    while (_samples.length > 2 && _samples[1].t < t - _ph.feedVelocityMs) {
      _samples.removeAt(0);
    }
    if (axis == FeedAxis.vertical) {
      _offset.value = Offset(0, feedStripOffset(_d, _hasPrev, _hasNext, _ph));
    } else if (_hasCard) {
      _offset.value = Offset(_d, 0);
    }
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer == _pointer) _track(e);
  }

  void _up(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    _track(e);
    _pointer = null;
    final axis = _axis;
    if (axis == null) {
      // A tap: two within double_tap_ms = like.
      if (_hasCard && (e.timeStamp - _lastTap).inMilliseconds <= _ph.doubleTapMs) {
        _lastTap = const Duration(days: -1);
        widget.onAction(FeedOp.like);
      } else {
        _lastTap = e.timeStamp;
      }
      return;
    }
    final v = feedReleaseVelocity(_samples, _ph.feedVelocityMs);
    if (axis == FeedAxis.vertical) {
      final op = feedVerticalRelease(_d, v, _size.height, _hasPrev, _hasNext, _ph);
      if (op == null) return _tween(Offset.zero);
      _tween(Offset(0, op == FeedOp.next ? -_pitch : _pitch), () => widget.onAction(op));
      return;
    }
    if (!_hasCard) return;
    final op = feedSideRelease(_d, v, _ph);
    if (op == null) return _tween(Offset.zero);
    _tween(Offset((op == FeedOp.accept ? 1 : -1) * _size.width * 1.5, 0), () => widget.onAction(op));
  }

  void _cancel(PointerCancelEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (_axis != null) _tween(Offset.zero);
  }

  /// The three neighbouring pages (k = −1, 0, +1), rebuilt only for a new state or a new size: a
  /// card picks the narrow or the wide layout by its size, so a rotated phone needs new cards.
  List<Widget> _buildPages() {
    final s = widget.state;
    if (identical(_builtFor, s) && _builtSize == _size) return _pages;
    _builtFor = s;
    _builtSize = _size;
    final c = s.card;
    if (s.over || c == null) return _pages = [_Page(k: 0, key: const ValueKey('done'), child: widget.done())];
    // A ring (specs/feed.md v3): the first card's previous is the last one, the last card's next the
    // first. Pages are keyed by spot, so the incoming page is reused as the new current one; in a deck
    // of two the card above and below is the same, the one above gets its own key.
    final ring = feedRingNeighbours(s.at, s.deck.length);
    Key key(int i, String role) => ValueKey('$role${s.deck[i].spot}');
    return _pages = [
      if (ring != null)
        _Page(k: -1, key: key(ring.prev, ring.prev == ring.next ? 'above:' : ''), child: widget.card(s, ring.prev)),
      if (ring != null) _Page(k: 1, key: key(ring.next, ''), child: widget.card(s, ring.next)),
      // The current page last: on top of its neighbours while it shrinks.
      _Page(
        k: 0,
        key: key(s.at, ''),
        current: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            widget.card(s, s.at),
            _Hint(label: widget.goLabel, go: true),
            _Hint(label: widget.lessLabel, go: false),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _size = box.biggest;
      final pages = _buildPages();
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _cancel,
        child: ClipRect(
          // The gap between pages shows the phone screen (v10).
          child: _FeedOffset(
            offset: _offset,
            size: _size,
            tuning: _ph,
            child: ColoredBox(
              color: const Color(Tokens.colorPhoneScreen),
              child: Stack(fit: StackFit.expand, children: pages),
            ),
          ),
        ),
      );
    },
  );
}

/// Shares the drag offset with the pages without rebuilding them.
class _FeedOffset extends InheritedWidget {
  const _FeedOffset({required this.offset, required this.size, required this.tuning, required super.child});
  final ValueNotifier<Offset> offset;
  final Size size;
  final TuningPhone tuning;

  static _FeedOffset of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_FeedOffset>()!;

  @override
  bool updateShouldNotify(_FeedOffset old) => old.offset != offset || old.size != size || old.tuning != tuning;
}

/// One page of the strip at k × pitch (height + gap); the current page also follows sideways drags
/// and shrinks and dims while it leaves (v10).
class _Page extends StatelessWidget {
  const _Page({super.key, required this.k, required this.child, this.current = false});
  final int k;
  final bool current;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final f = _FeedOffset.of(context);
    final content = RepaintBoundary(child: child);
    return ValueListenableBuilder<Offset>(
      valueListenable: f.offset,
      child: content,
      builder: (context, o, content) {
        final pitch = feedPagePitch(f.size.height, f.tuning);
        final y = k * pitch + o.dy;
        Widget w = content!;
        if (current && o.dy != 0) {
          final out = feedOutgoing(o.dy, pitch, f.tuning);
          w = Transform.scale(
            scale: out.scale,
            child: Stack(
              fit: StackFit.expand,
              children: [
                w,
                IgnorePointer(
                  child: Opacity(
                    opacity: out.dim,
                    child: const ColoredBox(color: Color(Tokens.colorPhoneFeedDim)),
                  ),
                ),
              ],
            ),
          );
        }
        if (current && o.dx != 0) {
          w = Transform.translate(
            offset: Offset(o.dx, 0),
            child: Transform.rotate(
              angle: feedTiltDeg(o.dx, f.size.width, f.tuning) * math.pi / 180,
              alignment: Alignment.bottomCenter,
              child: w,
            ),
          );
        }
        return Transform.translate(offset: Offset(0, y), child: w);
      },
    );
  }
}

/// Sideways action hint on the current card, faded in by the drag.
class _Hint extends StatelessWidget {
  const _Hint({required this.label, required this.go});
  final String label;
  final bool go;

  @override
  Widget build(BuildContext context) {
    final f = _FeedOffset.of(context);
    return Positioned(
      top: Tokens.spaceXl,
      left: go ? Tokens.spaceLg : null,
      right: go ? null : Tokens.spaceLg,
      child: IgnorePointer(
        child: ValueListenableBuilder<Offset>(
          valueListenable: f.offset,
          builder: (context, o, child) =>
              Opacity(opacity: (go ? o.dx > 0 : o.dx < 0) ? feedHintOpacity(o.dx, f.tuning) : 0, child: child),
          child: Transform.rotate(
            angle: (go ? -12 : 12) * math.pi / 180,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceMd, vertical: Tokens.spaceXs),
              decoration: BoxDecoration(
                color: Color(go ? Tokens.colorPhoneGo : Tokens.colorPhoneAppOff),
                borderRadius: BorderRadius.circular(Tokens.radiusPill),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(Tokens.colorUiText),
                  fontSize: Tokens.fontSpeed,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.local});
  final String text;
  final bool local;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceSm, vertical: Tokens.spaceXs),
    decoration: BoxDecoration(
      color: Color(local ? Tokens.colorPhoneTagLocal : Tokens.colorPhoneTag),
      borderRadius: BorderRadius.circular(Tokens.radiusPill),
    ),
    child: Text(
      text,
      style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontFaint),
    ),
  );
}

/// The host (specs/phone.md, specs/art.md): the bust `<id>_bust.png` of the current city (v4:
/// `npc/<city>/` first, then the shared `npc/`) anchored at the bottom, [height] tall at most (about
/// [hostBustHeight] of a narrow card, the full column of a wide one); without the file a soft
/// silhouette (head and shoulders).
class _HostPortrait extends StatelessWidget {
  const _HostPortrait({required this.id, required this.height});
  final String? id;
  final double height;

  @override
  Widget build(BuildContext context) {
    final silhouette = CustomPaint(painter: _HostPainter(), child: const SizedBox.expand());
    final path = id == null ? null : artIndex.bust(id!);
    if (path == null) return silhouette;
    return HostBust(path: path, height: height, fallback: silhouette);
  }
}

class _HostPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height.clamp(0.0, 260.0), w = h * 0.5, cx = size.width / 2, top = (size.height - h) / 2;
    final body = Paint()..color = const Color(Tokens.colorPhoneHost);
    final shade = Paint()..color = const Color(Tokens.colorPhoneHostShade);
    final head = Rect.fromCenter(center: Offset(cx, top + h * 0.3), width: w * 0.5, height: h * 0.32);
    final torso = RRect.fromRectAndCorners(
      Rect.fromLTWH(cx - w / 2, top + h * 0.48, w, h * 0.52),
      topLeft: Radius.circular(w * 0.45),
      topRight: Radius.circular(w * 0.45),
      bottomLeft: const Radius.circular(12),
      bottomRight: const Radius.circular(12),
    );
    canvas
      ..drawRRect(torso, body)
      ..drawRRect(torso.shift(Offset(w * 0.06, 0)).deflate(w * 0.06), shade)
      ..drawOval(head, body)
      ..drawOval(head.deflate(head.width * 0.1).shift(Offset(head.width * 0.08, 0)), shade);
  }

  @override
  bool shouldRepaint(_HostPainter old) => false;
}

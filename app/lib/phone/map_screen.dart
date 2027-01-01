import 'dart:async';

import 'package:feed_hub/feed_hub.dart' hide Navigator;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:shared_gen/shared_gen.dart';

import '../gamepad/pad_drive.dart' show PadAnalog;
import '../gamepad/pad_overlay.dart';
import 'map_nature.dart';
import 'phone_controller.dart';
import 'phone_sheet.dart' show phoneText;

/// The Map app (specs/phone.md "Mapa"): north-up overview of kept roads, spots, player and route.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.phone});
  final PhoneController phone;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late final Timer _timer;
  final _tick = ValueNotifier<int>(0);
  /// Zoom and centre of the view (read by tests).
  late final MapCamera camera = () {
    final p = widget.phone, t = p.tuning.phone, car = p.game.drive.car;
    return MapCamera(
      p.game.city.area,
      car.x,
      car.y,
      pad: t.mapPaddingPx,
      zoomMax: t.mapZoomMax,
      zoomRate: t.mapZoomRate,
      panPxS: t.mapPanPxS,
    );
  }();
  late final _painter = _MapPainter(widget.phone, camera, _tick);

  /// Triggers zoom, the sticks pan (specs/phone.md v11); the Map takes them all the time it is open.
  bool _pad(PadAnalog a) {
    final s = _painter._size;
    if (camera.step(a.dt, s.width, s.height, zoomIn: a.zoomIn, zoomOut: a.zoomOut, px: a.x, py: a.y)) _tick.value++;
    return true;
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick.value++);
    widget.phone.game.mapNature.start();
    padOverlays.setAnalog(context, _pad);
  }

  @override
  void dispose() {
    padOverlays.setAnalog(context, null);
    _timer.cancel();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapUp: (d) => _tap(d.localPosition),
    // Fingers (specs/phone.md "Přiblížení a posun prstem"): one drags, two zoom round their middle.
    onScaleStart: (_) => _pinch = 1,
    onScaleUpdate: (d) {
      final s = _painter._size, p = d.localFocalPoint, m = d.focalPointDelta;
      camera.touch(s.width, s.height, p.dx, p.dy, m.dx, m.dy, d.scale / _pinch);
      _pinch = d.scale;
      _tick.value++;
    },
    child: Stack(
      children: [
        ClipRect(child: CustomPaint(painter: _painter, child: const SizedBox.expand())),
        if (_routes case final r?)
          Positioned(
            left: 0,
            right: 0,
            bottom: 12,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                _routeButton(context, false, phoneText(context, MessageKey.routeFast, {'min': '${r.fast}'})),
                _routeButton(context, true, phoneText(context, MessageKey.routeShort, {'min': '${r.short}'})),
              ],
            ),
          )
        else if (widget.phone.shortcutOffer case final o?)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Center(
              child: _button(
                phoneText(context, MessageKey.shortcutOffer, {'from': o.from, 'to': o.to}) +
                    (o.best == null ? '' : ' · ${phoneText(context, MessageKey.shortcutBest, {'time': o.best!})}'),
                on: true,
                onTap: widget.phone.startShortcut,
              ),
            ),
          ),
      ],
    ),
  );

  /// Scale of the running pinch at its last update.
  double _pinch = 1;

  /// The faster and the shorter way to the target (specs/artery.md v2); the game stands still under
  /// the phone, so once per opening is enough.
  late final ({int fast, int short})? _routes = () {
    final p = widget.phone, d = p.game.drive;
    return p.nav.choices(d.car.x, d.car.y, d.car.heading, d.layers.hit);
  }();

  Widget _routeButton(BuildContext context, bool shorter, String text) {
    final nav = widget.phone.nav, on = nav.shorter == shorter;
    return _button(text, on: on, onTap: () {
      final d = widget.phone.game.drive;
      setState(() => nav.setShorter(shorter, d.car.x, d.car.y, d.car.heading, d.layers.hit));
      _tick.value++;
    });
  }

  Widget _button(String text, {required bool on, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color(on ? Tokens.colorPhoneMapArtery : Tokens.colorPhoneScreen),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            text,
            style: TextStyle(
              color: Color(on ? Tokens.colorPhoneMapLand : Tokens.colorUiText),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  /// A tap goes to the modules' map taps (a race start, specs/raceworld.md "Mapa") at its world point.
  void _tap(Offset o) {
    final f = _painter._fit;
    if (f.s <= 0) return;
    final x = (o.dx - f.ox) / f.s, y = -(o.dy - f.oy) / f.s;
    final r = widget.phone.tuning.phone.mapSpotPx * 2 / f.s;
    for (final h in widget.phone.mapTaps) {
      if (h(x, y, r, f.s)) return;
    }
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.phone, this.camera, Listenable tick) : super(repaint: tick);
  final PhoneController phone;
  final MapCamera camera;
  Path? _roads;
  Path? _arteries;
  Size _size = Size.zero;

  // Water and parks (specs/nature.md "mapa v telefonu"), rebuilt per layout and data version.
  ui.Picture? _fill;
  int _fillVersion = -1;
  final Map<(String, bool), TextPainter> _labels = {};
  /// The transform of this frame, and the whole-city one [_roads] and [_fill] are built in.
  ({double s, double ox, double oy}) _fit = (s: 1, ox: 0, oy: 0);
  ({double s, double ox, double oy}) _base = (s: 1, ox: 0, oy: 0);

  Offset _p(double x, double y) => Offset(x * _fit.s + _fit.ox, -y * _fit.s + _fit.oy);

  @override
  void paint(Canvas canvas, Size size) {
    final city = phone.game.city, t = phone.tuning.phone;
    _fit = _base;
    if (size != _size || _roads == null) {
      _size = size;
      _fit = _base = mapFit(city.area, size.width, size.height, t.mapPaddingPx);
      final roads = Path(), arteries = Path();
      for (final e in city.graph.edges) {
        if (!e.kept) continue;
        for (var i = 0; i < e.pointCount; i++) {
          final p = _p(e.pts[2 * i], e.pts[2 * i + 1]);
          final to = e.artery ? arteries : roads;
          i == 0 ? to.moveTo(p.dx, p.dy) : to.lineTo(p.dx, p.dy);
        }
      }
      _roads = roads;
      _arteries = arteries;
      _fillVersion = -1;
    }
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(Tokens.colorPhoneMapLand));
    final nature = phone.game.mapNature;
    if (nature.version != _fillVersion) {
      _fillVersion = nature.version;
      _fill?.dispose();
      _fill = _natureFill(nature);
    }
    final fill = _fill;
    // The cached layers are scaled from the whole city to the zoomed view.
    _fit = camera.fit(size.width, size.height);
    final k = _fit.s / _base.s;
    canvas
      ..save()
      ..translate(_fit.ox - _base.ox * k, _fit.oy - _base.oy * k)
      ..scale(k);
    if (fill != null) canvas.drawPicture(fill);
    canvas.drawPath(
      _roads!,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 / k
        ..color = const Color(Tokens.colorPhoneMapRoad),
    );
    canvas.drawPath(
      _arteries!,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = t.mapArteryPx / k
        ..color = const Color(Tokens.colorPhoneMapArtery),
    );
    canvas.restore();
    final route = phone.nav.ahead();
    if (route.length >= 4) {
      final path = Path();
      for (var i = 0; i + 1 < route.length; i += 2) {
        final p = _p(route[i], route[i + 1]);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = t.mapRoutePx
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(Tokens.colorUiRouteArrow),
      );
    }
    // Extra lines of the modules (race tracks, specs/raceworld.md "Mapa").
    for (final f in phone.mapLines) {
      for (final l in f()) {
        final path = Path();
        for (var i = 0; i + 1 < l.pts.length; i += 2) {
          final p = _p(l.pts[i], l.pts[i + 1]);
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = l.widthPx
            ..strokeJoin = StrokeJoin.round
            ..color = Color(l.color),
        );
      }
    }
    _natureLabels(canvas, size, nature);
    final target = phone.nav.target?.id;
    for (final s in city.spots.items) {
      // Only a ringing booth shows, as an extra point (specs/booths.md); photo spots are extra points
      // in their colour (specs/photo.md).
      if (s.kind == 'booth' || s.kind == 'photo') continue;
      final game = s.minigame.isNotEmpty;
      final r = t.mapSpotPx * (s.id == target ? 1.6 : 1) * (game ? 1 : 0.7);
      canvas.drawCircle(
        _p(s.x / 10, s.y / 10),
        r,
        Paint()..color = Color(game ? Tokens.colorPhoneMapGame : Tokens.colorPhoneMapSpot),
      );
    }
    for (final f in phone.mapPoints) {
      for (final e in f()) {
        canvas.drawCircle(_p(e.x, e.y), t.mapSpotPx * 1.6, Paint()..color = Color(e.color));
      }
    }
    // Labels next to extra points (Spolu people and the meetup, specs/coop.md "Mapa").
    for (final f in phone.mapLabels) {
      for (final e in f()) {
        final tp = TextPainter(
          text: TextSpan(
            text: e.label,
            style: const TextStyle(color: Color(Tokens.colorCoopTagInk), fontSize: Tokens.fontFaint),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final p = _p(e.x, e.y);
        tp.paint(canvas, Offset(p.dx + t.mapSpotPx * 2, p.dy - tp.height / 2));
      }
    }
    final car = phone.game.drive.car, pr = t.mapPlayerPx;
    canvas
      ..save()
      ..translate(_p(car.x, car.y).dx, _p(car.x, car.y).dy)
      ..rotate(-car.heading)
      ..drawPath(
        Path()
          ..moveTo(pr * 1.4, 0)
          ..lineTo(-pr, pr)
          ..lineTo(-pr * 0.4, 0)
          ..lineTo(-pr, -pr)
          ..close(),
        Paint()..color = const Color(Tokens.colorPhoneMapPlayer),
      )
      ..restore();
  }

  ui.Picture? _natureFill(MapNatureSource n) {
    if (n.version == 0) return null;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    void masses(List<({Float32List xy, List<int> ends})> list, int color) {
      final p = Path()..fillType = PathFillType.evenOdd;
      for (final m in list) {
        var start = 0;
        for (final end in m.ends) {
          for (var i = start; i < end; i++) {
            final o = _p(m.xy[2 * i], m.xy[2 * i + 1]);
            i == start ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
          }
          p.close();
          start = end;
        }
      }
      c.drawPath(p, Paint()..color = Color(color));
    }

    masses(n.park, Tokens.colorGreenParkland);
    masses(n.wood, Tokens.colorGreenWood);
    final w = Path();
    for (final t in n.water) {
      for (var i = 0; i + 5 < t.length; i += 6) {
        final a = _p(t[i], t[i + 1]), b = _p(t[i + 2], t[i + 3]), d = _p(t[i + 4], t[i + 5]);
        w
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy)
          ..lineTo(d.dx, d.dy)
          ..close();
      }
    }
    const blue = Color(Tokens.colorWaterRiver);
    c.drawPath(w, Paint()..color = blue);
    // A thin stroke closes the hairline gaps between triangles.
    c.drawPath(
      w,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = blue,
    );
    return rec.endRecording();
  }

  /// Names by area, biggest first; a name that would overlap one already drawn is skipped.
  void _natureLabels(Canvas canvas, Size size, MapNatureSource n) {
    final boxes = <Rect>[];
    for (final l in n.labels) {
      final o = _p(l.x, l.y);
      if (o.dx < 0 || o.dy < 0 || o.dx > size.width || o.dy > size.height) continue;
      final tp = _labels.putIfAbsent(
        (l.name, l.water),
        () => TextPainter(
          text: TextSpan(
            text: l.name,
            style: TextStyle(
              fontSize: mapLabelPx(l.area),
              fontWeight: FontWeight.w600,
              fontStyle: l.water ? FontStyle.italic : FontStyle.normal,
              color: Color(l.water ? Tokens.colorWaterLine : Tokens.colorGreenWood),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
      );
      final box = Rect.fromCenter(center: o, width: tp.width + 4, height: tp.height + 2);
      if (box.left < 0 || box.right > size.width) continue;
      if (boxes.any((b) => b.overlaps(box))) continue;
      boxes.add(box);
      tp.paint(canvas, Offset(o.dx - tp.width / 2, o.dy - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.phone != phone;
}

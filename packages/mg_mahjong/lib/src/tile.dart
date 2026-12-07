import 'package:flutter/material.dart';
import 'package:shared_gen/shared_gen.dart';

import 'rules.dart';

/// Character-suit numerals and honour glyphs: the tiles' faces like shogi kanji, not UI text.
const _numerals = ['一', '二', '三', '四', '五', '六', '七', '八', '九'];
const _winds = ['東', '南', '西', '北'];

/// Dot positions (0–1 box) for 1–9 dots.
const _dots = <List<List<double>>>[
  [
    [0.5, 0.5],
  ],
  [
    [0.5, 0.27],
    [0.5, 0.73],
  ],
  [
    [0.25, 0.22],
    [0.5, 0.5],
    [0.75, 0.78],
  ],
  [
    [0.28, 0.27],
    [0.72, 0.27],
    [0.28, 0.73],
    [0.72, 0.73],
  ],
  [
    [0.28, 0.24],
    [0.72, 0.24],
    [0.5, 0.5],
    [0.28, 0.76],
    [0.72, 0.76],
  ],
  [
    [0.3, 0.2],
    [0.7, 0.2],
    [0.3, 0.5],
    [0.7, 0.5],
    [0.3, 0.8],
    [0.7, 0.8],
  ],
  [
    [0.22, 0.16],
    [0.5, 0.24],
    [0.78, 0.32],
    [0.3, 0.58],
    [0.7, 0.58],
    [0.3, 0.84],
    [0.7, 0.84],
  ],
  [
    [0.3, 0.14],
    [0.7, 0.14],
    [0.3, 0.38],
    [0.7, 0.38],
    [0.3, 0.62],
    [0.7, 0.62],
    [0.3, 0.86],
    [0.7, 0.86],
  ],
  [
    [0.2, 0.2],
    [0.5, 0.2],
    [0.8, 0.2],
    [0.2, 0.5],
    [0.5, 0.5],
    [0.8, 0.5],
    [0.2, 0.8],
    [0.5, 0.8],
    [0.8, 0.8],
  ],
];

/// Tile width to height.
const mahjongTileAspect = 0.72;

/// One mahjong tile drawn procedurally: an ivory plate with its face, or the back ([tile] −1 or [back]).
/// [sel] lifts it with an accent frame, [last] frames it in the highlight colour.
class MahjongTile extends StatelessWidget {
  const MahjongTile(
    this.tile, {
    super.key,
    required this.width,
    this.sel = false,
    this.last = false,
    this.back = false,
  });

  final int tile;
  final double width;
  final bool sel, last, back;

  @override
  Widget build(BuildContext context) {
    final h = width / mahjongTileAspect;
    final frame = sel
        ? Tokens.colorBrandAccent
        : last
        ? Tokens.colorMahjongHighlight
        : null;
    return Transform.translate(
      offset: Offset(0, sel ? -8 : 0),
      child: Container(
        width: width,
        height: h,
        decoration: frame == null
            ? null
            : BoxDecoration(
                border: Border.all(color: Color(frame), width: 2),
                borderRadius: BorderRadius.circular(width * 0.14),
              ),
        child: CustomPaint(size: Size(width, h), painter: _TilePainter(back || tile < 0 ? -1 : mahjongKind(tile))),
      ),
    );
  }
}

class _TilePainter extends CustomPainter {
  const _TilePainter(this.kind);

  /// Tile kind 0–33, or −1 for the back.
  final int kind;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final r = Radius.circular(w * 0.12);
    final edge = (w * 0.08).clamp(2.0, 3.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = Color(kind < 0 ? Tokens.colorMahjongTileBack : Tokens.colorMahjongTileEdge),
    );
    if (kind < 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h - edge), r),
      Paint()..color = const Color(Tokens.colorMahjongTile),
    );
    // Faces are drawn in a 60 × 84 box like the web client.
    canvas.save();
    canvas.scale(w / 60, (h - edge) / 84);
    _face(canvas);
    canvas.restore();
  }

  void _glyph(Canvas canvas, String text, int color, double size, double y) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: size, height: 1, fontWeight: FontWeight.w700, color: Color(color)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(30 - tp.width / 2, y - tp.height / 2));
  }

  void _face(Canvas canvas) {
    final suit = mahjongSuit(kind);
    if (suit == 0) {
      final n = mahjongNumber(kind);
      final r = n <= 2
          ? 11.0
          : n <= 6
          ? 8.0
          : 6.0;
      final ring = Paint()
        ..color = const Color(Tokens.colorMahjongDots)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      final core = Paint()..color = Color(n == 1 || n == 5 ? Tokens.colorMahjongRed : Tokens.colorMahjongDots);
      for (final p in _dots[n - 1]) {
        final c = Offset(6 + p[0] * 48, 6 + p[1] * 72);
        canvas.drawCircle(c, r, ring);
        canvas.drawCircle(c, r * 0.35, core);
      }
    } else if (suit == 1) {
      final n = mahjongNumber(kind);
      final rows = n <= 3
          ? 1
          : n <= 6
          ? 2
          : 3;
      final per = (n + rows - 1) ~/ rows;
      final h0 = 72 / rows;
      final line = Paint()
        ..color = const Color(Tokens.colorMahjongTile)
        ..strokeWidth = 1.2;
      var i = 0;
      for (var row = 0; row < rows; row++) {
        final here = per < n - i ? per : n - i;
        for (var c = 0; c < here; c++, i++) {
          final x = 30 + (c - (here - 1) / 2) * 13;
          final y = 6 + row * h0 + 3;
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(x - 3.5, y, 7, h0 - 6), const Radius.circular(3)),
            Paint()..color = Color(i == 0 && n == 1 ? Tokens.colorMahjongRed : Tokens.colorMahjongBamboo),
          );
          canvas.drawLine(Offset(x - 3.5, y + (h0 - 6) / 2), Offset(x + 3.5, y + (h0 - 6) / 2), line);
        }
      }
    } else if (suit == 2) {
      _glyph(canvas, _numerals[mahjongNumber(kind) - 1], Tokens.colorMahjongInk, 26, 26);
      _glyph(canvas, '萬', Tokens.colorMahjongChars, 30, 60);
    } else if (kind < 31) {
      _glyph(canvas, _winds[kind - 27], Tokens.colorMahjongInk, 40, 44);
    } else if (kind == 31) {
      _glyph(canvas, '中', Tokens.colorMahjongRed, 42, 44);
    } else if (kind == 32) {
      _glyph(canvas, '發', Tokens.colorMahjongGreen, 40, 44);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(10, 12, 40, 60), const Radius.circular(3)),
        Paint()
          ..color = const Color(Tokens.colorMahjongDots)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
    }
  }

  @override
  bool shouldRepaint(_TilePainter old) => old.kind != kind;
}

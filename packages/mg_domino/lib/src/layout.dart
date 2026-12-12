import 'dart:math' as math;

/// Where one tile of the line lies, in half-tile units; a vertical tile shows [a] on top.
class DominoPiece {
  const DominoPiece(this.x, this.y, this.vertical, this.a, this.b);

  final double x, y;
  final bool vertical;
  final int a, b;

  double get width => vertical ? 1 : 2;
  double get height => vertical ? 2 : 1;
}

/// UI-only layout of the line (specs/minigames/domino.md "UI"), the same as in client W: the first
/// tile in the middle, the right arm runs right and turns down, the left arm runs left and turns up;
/// doubles lie across. [width] is the widest row in half tiles.
List<DominoPiece> layoutLine(List<List<int>> line, int first, int width) {
  if (line.isEmpty) return const [];
  final a = line[first][0], b = line[first][1];
  final half = a == b ? 0.5 : 1.0;
  final out = List<DominoPiece>.filled(
    line.length,
    a == b ? DominoPiece(-0.5, -1, true, a, b) : DominoPiece(-1, -0.5, false, a, b),
  );

  // s = 1 the right arm (right, then down), −1 the left arm (left, then up).
  void arm(int s) {
    var dir = s;
    var x = half * s; // the free edge of the last tile
    var y = 0.0; // centre of the row
    var corner = 0;
    for (var i = first + s; i >= 0 && i < line.length; i += s) {
      // `near` touches the line before, `far` is the open half.
      final near = line[i][s > 0 ? 0 : 1], far = line[i][s > 0 ? 1 : 0];
      final len = near == far ? 1 : 2;
      if (corner == 0 && (x + len * dir).abs() > width / 2 - 1 && x * dir > 0) corner = 1;
      if (corner > 0) {
        // Two upright tiles make the turn; the second one starts the next row with its far half.
        final top = s > 0 ? y - 0.5 + (corner - 1) * 2 : y + 0.5 - corner * 2;
        out[i] = DominoPiece(dir > 0 ? x : x - 1, top, true, s > 0 ? near : far, s > 0 ? far : near);
        if (corner == 2) {
          y += 3 * s;
          dir = -dir;
          corner = 0;
        } else {
          corner = 2;
        }
        continue;
      }
      out[i] = len == 1
          ? DominoPiece(dir > 0 ? x : x - 1, y - 1, true, near, far)
          : DominoPiece(dir > 0 ? x : x - 2, y - 0.5, false, dir > 0 ? near : far, dir > 0 ? far : near);
      x += len * dir;
    }
  }

  arm(1);
  arm(-1);
  return out;
}

/// Bounding box of the pieces: (x0, y0, x1, y1).
(double, double, double, double) lineBounds(List<DominoPiece> p) {
  var (x0, y0, x1, y1) = (-1.0, -1.0, 1.0, 1.0);
  for (final t in p) {
    x0 = math.min(x0, t.x);
    y0 = math.min(y0, t.y);
    x1 = math.max(x1, t.x + t.width);
    y1 = math.max(y1, t.y + t.height);
  }
  return (x0, y0, x1, y1);
}

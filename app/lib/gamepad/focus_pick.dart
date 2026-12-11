/// Pure focus picker of the overlays (specs/gamepad.md v2 "Překryvy ovladačem"): no Flutter.
library;

/// The centre of a focusable element in screen coordinates (y grows down).
typedef FocusPoint = ({double x, double y});

/// The index of the element in [points] that `nav_<dir>` moves the focus to from [from]: the
/// nearest one in direction [dir] (`up`, `down`, `left`, `right`) by score = distance along the
/// direction + 2 × cross offset. Elements not in that direction (distance along ≤ 0) are ignored;
/// null when none is left (the focus stays). Ties keep the first index.
int? pickFocus(FocusPoint from, List<FocusPoint> points, String dir) {
  int? best;
  var bestScore = double.infinity;
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    final dx = p.x - from.x, dy = p.y - from.y;
    final (along, cross) = switch (dir) {
      'up' => (-dy, dx.abs()),
      'down' => (dy, dx.abs()),
      'left' => (-dx, dy.abs()),
      'right' => (dx, dy.abs()),
      _ => (0.0, 0.0),
    };
    if (along <= 0) continue;
    final score = along + 2 * cross;
    if (score < bestScore) {
      bestScore = score;
      best = i;
    }
  }
  return best;
}

/// Indexes of [points] in reading order (rows top to bottom, then left to right); a row is
/// elements whose centres lie within [rowPx] of each other vertically.
List<int> readingOrder(List<FocusPoint> points, {double rowPx = 8}) {
  final idx = [for (var i = 0; i < points.length; i++) i];
  idx.sort((a, b) {
    final pa = points[a], pb = points[b];
    if ((pa.y - pb.y).abs() > rowPx) return pa.y.compareTo(pb.y);
    final c = pa.x.compareTo(pb.x);
    return c != 0 ? c : a.compareTo(b);
  });
  return idx;
}

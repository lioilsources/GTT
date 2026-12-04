import 'rules.dart';

/// UI-only rack layout (specs/minigames/okey.md "UI"): slots[i] = tile or −1, two rows of [cols].

/// Keeps the player's arrangement: drops tiles that left the rack, puts new ones in the first gap.
List<int> okeySyncSlots(List<int> slots, List<int> rack, int cols) {
  final out = slots.length == 2 * cols
      ? [for (final t in slots) rack.contains(t) ? t : -1]
      : List<int>.filled(2 * cols, -1);
  for (final t in rack) {
    if (out.contains(t)) continue;
    final free = out.indexOf(-1);
    if (free >= 0) out[free] = t;
  }
  return out;
}

/// Moves a tile to a slot, swapping with the tile there.
List<int> okeyMoveTile(List<int> slots, int tile, int to) {
  final out = List<int>.of(slots);
  final from = out.indexOf(tile);
  if (from < 0 || to < 0 || to >= out.length || from == to) return out;
  out[from] = out[to];
  out[to] = tile;
  return out;
}

/// "Sort runs" (colour, then number) or "Sort groups" (number, then colour): blocks of two or more
/// tiles that belong together, a gap between blocks, then the single tiles, then the wild tiles; a block
/// that would break over the row end starts the second row. Without room the tiles go in order.
List<int> okeySortSlots(List<int> rack, int okey, {required bool runs, required int cols}) {
  final wild = [
    for (final t in rack)
      if (okeyIsWild(t, okey)) t,
  ];
  final real = [
    for (final t in rack)
      if (!okeyIsWild(t, okey)) t,
  ];
  int key(int t) {
    final k = okeyEffKind(t, okey);
    return runs ? k * 256 + t : ((k % 13) * 4 + okeyColor(k)) * 256 + t;
  }

  real.sort((a, b) => key(a) - key(b));
  final blocks = <List<int>>[];
  for (final t in real) {
    final k = okeyEffKind(t, okey);
    var joined = false;
    if (blocks.isNotEmpty) {
      final pk = okeyEffKind(blocks.last.last, okey);
      joined = runs ? okeyColor(k) == okeyColor(pk) && k - pk == 1 : k % 13 == pk % 13 && k != pk;
    }
    if (joined) {
      blocks.last.add(t);
    } else {
      blocks.add([t]);
    }
  }
  final singles = [
    for (final b in blocks)
      if (b.length == 1) b.first,
  ];
  final ordered = [
    for (final b in blocks)
      if (b.length > 1) b,
    if (singles.isNotEmpty) singles,
    if (wild.isNotEmpty) wild,
  ];
  final out = List<int>.filled(2 * cols, -1);
  var at = 0;
  for (final b in ordered) {
    if (at > 0 && at % cols != 0) at++;
    if (at < cols && at + b.length > cols && b.length <= cols) at = cols;
    if (at + b.length > 2 * cols) {
      final flat = [...real, ...wild];
      return [for (var i = 0; i < 2 * cols; i++) i < flat.length ? flat[i] : -1];
    }
    for (final t in b) {
      out[at++] = t;
    }
  }
  return out;
}

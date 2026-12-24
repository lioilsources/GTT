import 'dart:math' as math;
import 'dart:ui';

import 'package:shared_gen/shared_gen.dart';

/// Tree shapes per city (specs/citylook.md v4 "Zeleň"), port of web/src/render/treeShapes.ts: which
/// shape a tree has and the rim of its crown. Only drawing; crown_r and the trunk of the game stay.
enum TreeKind {
  round(0.35, 0.6425, 1, 1),
  palm(0.96, 0.8, 1, 0.85, star: 7, notch: 0.34),
  umbrella(0.78, 0.86, 1, 1.1),
  column(0.08, 0.35, 1.15, 0.38),
  conifer(0.12, 0.2, 1.15, 0.72, star: 8, notch: 0.62),
  wide(0.35, 0.6, 0.85, 1.2),
  blossom(0.35, 0.6425, 1, 1);

  const TreeKind(this.bot, this.mid, this.top, this.r, {this.star = 0, this.notch = 1});

  /// Shares of the displayed tree height and of crown_r.
  final double bot, mid, top, r;

  /// Tips from above (0 = a plain crown) and the radius between them, share of [r].
  final int star;
  final double notch;

  /// Points of the rim of a crown with [segs] sides when plain.
  int rimCount(int segs) => star == 0 ? segs : 2 * star;

  /// Rim point [k]: angle, radius (m) and height (share of the tree).
  ({double a, double r, double z}) rim(int k, double crownR, int segs) {
    final n = rimCount(segs), tip = star == 0 || k.isEven;
    return (
      a: k * 2 * math.pi / n,
      r: r * crownR * (tip ? 1 : notch),
      // Between palm leaves the rim is up at the trunk, so the leaves hang.
      z: this == palm && !tip ? 0.97 : mid,
    );
  }
}

/// Trees of a city: shares of the kinds in percent, pale trunks and colours.
class TreeLook {
  const TreeLook({required this.shares, required this.pale, this.crown, this.blossom});

  final List<int> shares;
  final int pale;
  final Color? crown, blossom;

  /// Null when the look or its trees are off, or for an unknown city: round crowns everywhere.
  static TreeLook? of(String cityId, TuningLook look) {
    final t = look.trees, s = t.shapes.toJson()[cityId];
    if (!look.enabled || !t.enabled || s is! List) return null;
    return TreeLook(
      shares: s.cast<int>(),
      pale: (t.paleTrunk.toJson()[cityId] as num?)?.toInt() ?? 0,
      crown: cityId == 'sydney' ? const Color(Tokens.colorCitySydneyCrown) : null,
      blossom: switch (_blossom[cityId]) {
        final c? => Color(c),
        null => null,
      },
    );
  }

  /// The kind of a tree from its colour jitter (0..63) and size: always the same for one tree.
  static TreeKind kindOf(TreeLook? l, int jitter, int size) {
    if (l == null) return TreeKind.round;
    var p = (jitter * 37 + size * 11) % 64 * 100 / 64;
    for (final k in TreeKind.values) {
      final s = l.shares[k.index];
      if (p < s) return k;
      p -= s;
    }
    return TreeKind.round;
  }

  static bool paleTrunk(TreeLook? l, int jitter) => l != null && (jitter * 29 + 7) % 64 * 100 / 64 < l.pale;

  /// Crown colour by day: blossom, the city's own green or the shared one.
  static Color crownColor(TreeLook? l, TreeKind k) =>
      (k == TreeKind.blossom ? l?.blossom : l?.crown) ?? const Color(Tokens.colorGreenCrown);
}

const _blossom = <String, int>{
  'tokyo': Tokens.colorCityTokyoBlossom,
  'istanbul': Tokens.colorCityIstanbulBlossom,
  'havana': Tokens.colorCityHavanaBlossom,
  'buenosaires': Tokens.colorCityBuenosairesBlossom,
  'mexicocity': Tokens.colorCityMexicocityBlossom,
  'bangkok': Tokens.colorCityBangkokBlossom,
  'mumbai': Tokens.colorCityMumbaiBlossom,
  'cairo': Tokens.colorCityCairoBlossom,
  'seoul': Tokens.colorCitySeoulBlossom,
};

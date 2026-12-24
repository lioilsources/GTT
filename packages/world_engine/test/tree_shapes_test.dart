import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:world_engine/world_engine.dart';

/// specs/citylook.md v4 "Zeleň" (F-242); the same examples as web/test/treeShapes.test.ts.
void main() {
  Tuning load() => Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
  final look = load().look;

  test('every city: shares add up to 100, at most 20 % blossom and only with a colour', () {
    for (final c in CityId.values) {
      final l = TreeLook.of(c.id, look)!;
      expect(l.shares.length, TreeKind.values.length, reason: c.id);
      expect(l.shares.reduce((a, b) => a + b), 100, reason: c.id);
      expect(l.shares.last, lessThanOrEqualTo(20), reason: c.id);
      expect(l.blossom != null, l.shares.last > 0, reason: c.id);
    }
  });

  test('the kind is drawn from the jitter and size, in the shares of the city', () {
    final m = TreeLook.of('miami', look);
    expect([for (var j = 0; j < 6; j++) TreeLook.kindOf(m, j, 1).name], ['round', 'palm', 'palm', 'wide', 'palm', 'round']);
    final n = [for (var j = 0; j < 64; j++) j].where((j) => TreeLook.kindOf(m, j, 0) == TreeKind.palm).length;
    expect(n / 64, closeTo(0.6, 0.05));
    expect(TreeLook.kindOf(null, 5, 2), TreeKind.round);
    final off = load().look..trees.enabled = false;
    expect(TreeLook.of('miami', off), isNull);
  });

  test('pale trunks: all in Sydney, a quarter in Moscow, none elsewhere', () {
    int n(String c) => [for (var j = 0; j < 64; j++) j].where((j) => TreeLook.paleTrunk(TreeLook.of(c, look), j)).length;
    expect([n('sydney'), n('moscow'), n('paris')], [64, 16, 0]);
  });

  test('rims: a palm has seven hanging leaves, a column is slim', () {
    expect(TreeKind.palm.rimCount(6), 14);
    final tip = TreeKind.palm.rim(0, 6, 6), notch = TreeKind.palm.rim(1, 6, 6);
    expect(tip.r, closeTo(5.1, 1e-9));
    expect(tip.z, lessThan(notch.z));
    expect(TreeKind.column.rim(3, 6, 6).r, closeTo(2.28, 1e-9));
    expect(TreeKind.round.rimCount(9), 9);
  });
}

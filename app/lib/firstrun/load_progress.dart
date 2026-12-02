import 'dart:math' as math;
import 'dart:typed_data';

import 'package:world_engine/core.dart' show PackSource, chunkPath;

/// Loading progress before the first frame (specs/firstrun.md "Postup stahování"), client F.
///
/// F reads the city from bundled assets, so there are no response headers: a file's size is known
/// once its read completes. The total is the sum of the pack files read ([packFiles]) plus the
/// `ChunkRef.bytes` of the chunks of the first preload (own chunk and its ring, 9), announced from
/// the manifest as soon as the start position is known ([announceChunks]). Until then the total is
/// not known and the percent is 0; after it `pct = floor(99 · read / total)`, never going down.
/// Other reads (models, the rest of the streaming window) do not count. Pure Dart.
class LoadProgress {
  LoadProgress({this.onChange});

  /// Pack files read before the first frame that count (trams.pb is optional).
  static const packFiles = {'manifest.pb', 'graph.pb', 'landmarks.pb', 'spots.pb', 'trams.pb'};

  /// How many chunks of the first preload count (own chunk and its ring).
  static const firstChunks = 9;

  /// Called whenever the shown percent rises.
  final void Function(int pct)? onChange;
  final Map<String, int> _sizes = {};
  final Set<String> _read = {};
  int _loaded = 0;
  int _shown = 0;
  bool _known = false;
  bool _stopped = false;

  /// The percent shown: monotonic, 0..99.
  int get percent => _shown;

  /// Whether the total is complete (the first chunks were announced).
  bool get totalKnown => _known;

  /// Announces the first chunks of [wanted] (window order) with their manifest sizes; the total is
  /// complete from now on.
  void announceChunks(Iterable<(int, int)> wanted, Map<String, int> sizes) {
    for (final (x, y) in wanted.take(firstChunks)) {
      final p = chunkPath(x, y);
      _sizes.putIfAbsent(p, () => sizes[p] ?? 0);
    }
    _known = true;
    _emit();
  }

  /// A read of [path] completed with [bytes]; counts once, only for tracked files.
  void read(String path, int bytes) {
    final tracked = packFiles.contains(path) || _sizes.containsKey(path);
    if (!tracked || !_read.add(path)) return;
    _sizes.putIfAbsent(path, () => bytes);
    _loaded += bytes;
    _emit();
  }

  /// After the first frame: later reads (streaming) no longer change the percent.
  void stop() => _stopped = true;

  void _emit() {
    if (_stopped || !_known) return;
    final total = _sizes.values.fold(0, (a, b) => a + b);
    if (total <= 0) return;
    final pct = math.min(99, (99 * _loaded) ~/ total);
    if (pct > _shown) {
      _shown = pct;
      onChange?.call(pct);
    }
  }
}

/// Wraps a pack source so every completed read reports its size to [progress].
class ProgressSource implements PackSource {
  ProgressSource(this.inner, this.progress);

  final PackSource inner;
  final LoadProgress progress;

  @override
  Future<Uint8List> read(String path) async {
    final b = await inner.read(path);
    progress.read(path, b.length);
    return b;
  }
}


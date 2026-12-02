import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_gen/shared_gen.dart' show MessageKey;

/// Camera views of client F in switch order (specs/camera.md): F has no 3D camera, so only the
/// top-down view and the high one (the same view, `camera.high.view_scale` times wider).
enum CameraView { topdown, high }

/// The next view of the cycle (HUD button).
CameraView nextCameraView(CameraView v) => CameraView.values[(v.index + 1) % CameraView.values.length];

/// i18n key of a camera view's name (specs/camera.md).
MessageKey cameraViewKey(CameraView v) => switch (v) {
  CameraView.topdown => MessageKey.cameraTopdown,
  CameraView.high => MessageKey.cameraHigh,
};

/// The view in a `camera.json` text (`{"mode": "<id>"}`); top-down for anything else, also for
/// the web-only ids `chase` and `cockpit`.
CameraView parseCameraView(String text) {
  try {
    final j = jsonDecode(text);
    final id = j is Map ? j['mode'] : null;
    return CameraView.values.firstWhere((v) => v.name == id, orElse: () => CameraView.topdown);
  } catch (_) {
    return CameraView.topdown;
  }
}

/// The chosen view on this device: a device setting outside the save (specs/camera.md "Uložení
/// volby"), F: `camera.json` in the documents dir.
abstract class CameraViewStore {
  Future<CameraView> read();
  Future<void> write(CameraView view);
}

class FileCameraViewStore implements CameraViewStore {
  FileCameraViewStore([Future<Directory> Function()? dir]) : _dir = dir ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _dir;

  Future<File> _file() async => File('${(await _dir()).path}/camera.json');

  @override
  Future<CameraView> read() async {
    try {
      final f = await _file();
      if (!await f.exists()) return CameraView.topdown;
      return parseCameraView(await f.readAsString());
    } catch (_) {
      return CameraView.topdown;
    }
  }

  @override
  Future<void> write(CameraView view) async {
    try {
      final f = await _file();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode({'mode': view.name}), flush: true);
      await tmp.rename(f.path);
    } catch (_) {}
  }
}

/// In-memory store for tests.
class MemoryCameraViewStore implements CameraViewStore {
  MemoryCameraViewStore([this.view = CameraView.topdown]);
  CameraView view;

  @override
  Future<CameraView> read() async => view;

  @override
  Future<void> write(CameraView view) async => this.view = view;
}

/// The current view for the HUD button and the Settings app; [pick] and [next] change and store it.
class CameraViewController extends ChangeNotifier {
  CameraViewController({CameraViewStore? store}) : _store = store ?? FileCameraViewStore();

  final CameraViewStore _store;

  CameraView get view => _view;
  CameraView _view = CameraView.topdown;

  /// App start: the stored view.
  Future<void> load() async {
    _view = await _store.read();
    notifyListeners();
  }

  Future<void> pick(CameraView view) async {
    if (view == _view) return;
    _view = view;
    notifyListeners();
    await _store.write(view);
  }

  Future<void> next() => pick(nextCameraView(_view));
}

/// The app's camera view (one per app; a city switch keeps it). main() loads it at start.
final CameraViewController cameraViews = CameraViewController();

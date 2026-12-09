import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_gen/shared_gen.dart' show MessageKey;
import 'package:world_engine/world_engine.dart' show World3D;

/// Camera views in switch order (specs/camera.md v2): top-down, high (the same view,
/// `camera.high.view_scale` times wider), chase and cockpit (3D, drawn by Flutter GPU).
enum CameraView { topdown, high, chase, cockpit }

/// The 3D views (chase, cockpit) draw through a perspective camera; the others from above.
bool isPerspective(CameraView v) => v == CameraView.chase || v == CameraView.cockpit;

/// The views of this device: without Flutter GPU only top-down and high (specs/camera.md v2
/// "Klient F (3D)").
List<CameraView> cameraViewsOf({required bool has3d}) =>
    has3d ? CameraView.values : const [CameraView.topdown, CameraView.high];

/// The next view of the cycle (HUD button); [has3d]: the device draws the 3D views.
CameraView nextCameraView(CameraView v, {bool has3d = true}) {
  final list = cameraViewsOf(has3d: has3d);
  final i = list.indexOf(v);
  return list[(i + 1) % list.length];
}

/// The previous view of the cycle (specs/camera.md v4: the d-pad down of a controller).
CameraView prevCameraView(CameraView v, {bool has3d = true}) {
  final list = cameraViewsOf(has3d: has3d);
  final i = list.indexOf(v);
  return list[(i - 1 + list.length) % list.length];
}

/// i18n key of a camera view's name (specs/camera.md).
MessageKey cameraViewKey(CameraView v) => switch (v) {
  CameraView.topdown => MessageKey.cameraTopdown,
  CameraView.high => MessageKey.cameraHigh,
  CameraView.chase => MessageKey.cameraChase,
  CameraView.cockpit => MessageKey.cameraCockpit,
};

/// The view in a `camera.json` text (`{"mode": "<id>"}`); top-down for anything else.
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

  /// The device draws the 3D views (Flutter GPU, specs/camera.md v2); set once at start.
  bool has3d = false;

  /// The views of the cycle and the Settings app on this device.
  List<CameraView> get views => cameraViewsOf(has3d: has3d);

  /// The view drawn: a stored 3D view on a device without Flutter GPU is drawn from above.
  CameraView get shown => !has3d && isPerspective(_view) ? CameraView.topdown : _view;

  /// App start: the stored view (debug builds: `--dart-define=CAMERA=<id>` first).
  Future<void> load() async {
    const forced = String.fromEnvironment('CAMERA');
    _view = forced.isEmpty ? await _store.read() : parseCameraView('{"mode":"$forced"}');
    notifyListeners();
  }

  Future<void> pick(CameraView view) async {
    if (view == _view) return;
    _view = view;
    notifyListeners();
    await _store.write(view);
  }

  Future<void> next() => pick(nextCameraView(shown, has3d: has3d));

  Future<void> prev() => pick(prevCameraView(shown, has3d: has3d));
}

/// The app's camera view (one per app; a city switch keeps it). main() loads it at start.
final CameraViewController cameraViews = CameraViewController();

/// Flutter GPU renderer of the 3D views, loaded once at start (null: the device draws from above).
World3D? world3d;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_gen/shared_gen.dart';

/// Downloadable cities (specs/cities.md v5 "Města ke stažení"): the app carries only the free
/// cities, the others are one archive each, pinned by version in `content/city_bundles.json`.

/// One downloadable city of `content/city_bundles.json` (written by `metro sync`).
class CityBundleInfo {
  const CityBundleInfo({required this.version, required this.url, required this.sha256, required this.bytes});

  factory CityBundleInfo.fromJson(Map<String, Object?> j) => CityBundleInfo(
    version: j['version']! as String,
    url: j['url']! as String,
    sha256: j['sha256']! as String,
    bytes: j['bytes']! as int,
  );

  final String version;
  final String url;
  final String sha256;
  final int bytes;

  /// Size shown to the player, rounded up.
  int get mb => (bytes / 1e6).ceil();
}

enum CityState {
  /// Inside the app.
  free,
  installed,

  /// Not on the phone, can be downloaded.
  available,

  /// Another version is on the phone; it is not playable with this app.
  outdated,
  queued,
  downloading,
  installing,
  failed,

  /// Failed because the phone is full.
  noSpace,

  /// Neither in the app nor in its bundle list.
  missing,
}

/// The downloaded archive does not match the app's list, or tries to write outside its folder.
class BadBundle implements Exception {
  const BadBundle(this.why);
  final String why;
  @override
  String toString() => 'BadBundle: $why';
}

class _Cancelled implements Exception {
  const _Cancelled();
}

/// Where the cities live: app support, outside the backups (they can be downloaded again).
/// Android's `no_backup` is `Context.getNoBackupFilesDir()`; on iOS the folder is flagged.
Future<Directory> defaultCitiesDir() async {
  final support = await getApplicationSupportDirectory();
  if (Platform.isAndroid) return Directory('${support.parent.path}/no_backup/cities').create(recursive: true);
  final dir = await Directory('${support.path}/cities').create(recursive: true);
  if (Platform.isIOS) {
    try {
      await const MethodChannel('metropole/storage').invokeMethod<void>('excludeFromBackup', dir.path);
    } catch (e) {
      debugPrint('cities: backup flag ($e)');
    }
  }
  return dir;
}

class CityLibrary extends ChangeNotifier {
  /// Without [load] every city counts as part of the app (tests, measuring builds).
  CityLibrary({Future<Directory> Function()? dir, HttpClient Function()? client})
    : _dir = dir ?? defaultCitiesDir,
      _client = client ?? HttpClient.new;

  final Future<Directory> Function() _dir;
  final HttpClient Function() _client;

  Directory? _root;
  Set<String>? _free;
  Map<String, CityBundleInfo> _bundles = const {};
  final _installed = <String, Directory>{};
  final _outdated = <String>{};
  final _state = <String, CityState>{}; // only queued … noSpace
  final _queue = <CityId>[];
  CityId? _active;
  HttpClient? _http;
  bool _cancel = false;
  int _pct = 0;

  Duration connectTimeout = const Duration(seconds: 15);
  Duration stallTimeout = const Duration(seconds: 30);

  void configure(TuningCityBundles t) {
    connectTimeout = Duration(milliseconds: (t.connectTimeoutS * 1000).round());
    stallTimeout = Duration(milliseconds: (t.stallTimeoutS * 1000).round());
  }

  /// Reads the bundle list [json] and what is on the phone; drops leftovers of broken installs.
  Future<void> load(String json) async {
    final j = jsonDecode(json) as Map<String, Object?>;
    _free = (j['free']! as List).cast<String>().toSet();
    _bundles = {
      for (final e in (j['cities']! as Map<String, Object?>).entries)
        e.key: CityBundleInfo.fromJson(e.value! as Map<String, Object?>),
    };
    _installed.clear();
    _outdated.clear();
    try {
      final root = _root = await _dir();
      await for (final d in root.list()) {
        final id = _name(d);
        if (d is! Directory || id.startsWith('.')) {
          await d.delete(recursive: true);
          continue;
        }
        await for (final v in d.list()) {
          if (v is Directory && _name(v) == _bundles[id]?.version) {
            _installed[id] = v;
          } else {
            _outdated.add(id);
          }
        }
        if (_installed.containsKey(id) && _outdated.remove(id)) await _dropOld(id);
      }
    } catch (e) {
      debugPrint('cities: library ($e)'); // the free cities always work
    }
    notifyListeners();
  }

  static String _name(FileSystemEntity e) => e.uri.pathSegments.lastWhere((s) => s.isNotEmpty);

  CityBundleInfo? info(CityId c) => _bundles[c.id];

  /// Percent of the running download.
  int get percent => _pct;

  CityState state(CityId c) {
    final free = _free;
    if (free == null || free.contains(c.id)) return CityState.free;
    if (_state[c.id] case final s?) return s;
    if (_installed.containsKey(c.id)) return CityState.installed;
    if (!_bundles.containsKey(c.id)) return CityState.missing;
    return _outdated.contains(c.id) ? CityState.outdated : CityState.available;
  }

  bool playable(CityId c) => switch (state(c)) {
    CityState.free || CityState.installed => true,
    _ => false,
  };

  List<CityId> get playableCities => [
    for (final c in CityId.values)
      if (playable(c)) c,
  ];

  void _set(CityId c, CityState? s) {
    if (s == null) {
      _state.remove(c.id);
    } else {
      _state[c.id] = s;
    }
    notifyListeners();
  }

  /// Queues the download; one city at a time.
  void download(CityId c) {
    switch (state(c)) {
      case CityState.available || CityState.outdated || CityState.failed || CityState.noSpace:
        _queue.add(c);
        _set(c, CityState.queued);
        if (_active == null) unawaited(_run());
      default:
    }
  }

  void cancel(CityId c) {
    if (_queue.remove(c)) {
      _set(c, null);
    } else if (_active == c && state(c) == CityState.downloading) {
      _cancel = true;
      _http?.close(force: true);
    }
  }

  Future<void> _run() async {
    while (_queue.isNotEmpty) {
      final c = _active = _queue.removeAt(0);
      _cancel = false;
      _pct = 0;
      _set(c, CityState.downloading);
      CityState? end;
      try {
        await _install(c);
      } on _Cancelled {
        end = null;
      } catch (e) {
        debugPrint('cities: ${c.id} ($e)');
        end = _cancel
            ? null
            : e is FileSystemException &&
                  e.osError?.errorCode ==
                      28 // ENOSPC
            ? CityState.noSpace
            : CityState.failed;
      }
      _active = null;
      _set(c, end);
    }
  }

  Future<void> _install(CityId c) async {
    final root = _root ??= await _dir();
    final info = _bundles[c.id]!;
    final file = File('${root.path}/.${c.id}.tar.gz');
    final tmp = Directory('${root.path}/.${c.id}');
    try {
      await _fetch(info, file);
      if (_cancel) throw const _Cancelled();
      _set(c, CityState.installing);
      final (from, to, sum) = (file.path, tmp.path, info.sha256);
      await Isolate.run(() => unpackBundle(from, to, sum));
      final dst = Directory('${root.path}/${c.id}/${info.version}');
      if (await dst.exists()) await dst.delete(recursive: true);
      await dst.parent.create(recursive: true);
      _installed[c.id] = await tmp.rename(dst.path);
      _outdated.remove(c.id);
      await _dropOld(c.id);
    } finally {
      if (await file.exists()) await file.delete();
      if (await tmp.exists()) await tmp.delete(recursive: true);
    }
  }

  Future<void> _fetch(CityBundleInfo info, File to) async {
    final http = _http = _client()
      ..connectionTimeout = connectTimeout
      ..autoUncompress = false;
    try {
      final req = await http.getUrl(Uri.parse(info.url)).timeout(stallTimeout);
      final res = await req.close().timeout(stallTimeout);
      if (res.statusCode != HttpStatus.ok) throw HttpException('status ${res.statusCode}', uri: Uri.parse(info.url));
      final out = await to.open(mode: FileMode.write);
      try {
        var n = 0;
        await for (final b in res.timeout(stallTimeout)) {
          if (_cancel) throw const _Cancelled();
          await out.writeFrom(b);
          n += b.length;
          if (n > info.bytes) throw const BadBundle('longer than listed');
          final pct = (99 * n) ~/ info.bytes;
          if (pct > _pct) {
            _pct = pct;
            notifyListeners();
          }
        }
      } finally {
        await out.close();
      }
    } finally {
      http.close(force: true);
      _http = null;
    }
  }

  Future<void> _dropOld(String id) async {
    final keep = _installed[id];
    try {
      await for (final v in Directory('${_root!.path}/$id').list()) {
        if (keep == null || _name(v) != _name(keep)) await v.delete(recursive: true);
      }
    } catch (e) {
      debugPrint('cities: cleanup of $id ($e)');
    }
  }

  /// Deletes the city's files; its save stays (specs/cities.md "Smazání").
  Future<void> remove(CityId c) async {
    if (state(c) != CityState.installed) return;
    final dir = _installed.remove(c.id)!;
    notifyListeners();
    try {
      await dir.parent.delete(recursive: true);
    } catch (e) {
      debugPrint('cities: remove ${c.id} ($e)');
    }
  }

  static final _cityIds = {for (final c in CityId.values) c.id};
  static const _cityFolders = {'packs': 1, 'npc': 1, 'postcards': 1, 'cities': 1};

  /// The city a shared file belongs to by its folder ([rel] without `assets/shared/`), or null.
  static String? cityOf(String rel) {
    final p = rel.split('/');
    final i = p.first == 'assets' ? 1 : 0;
    if (p.length < i + 3 || !_cityFolders.containsKey(p[i]) || !_cityIds.contains(p[i + 1])) return null;
    return p[i + 1];
  }

  /// The downloaded file of [rel], or null when the app's own assets have it.
  File? resolve(String rel) {
    if (_installed.isEmpty) return null;
    if (cityOf(rel) case final id?) {
      final d = _installed[id];
      return d == null ? null : File('${d.path}/$rel');
    }
    // The first cities keep their clips in language folders, so the folder does not name the city.
    if (rel.startsWith('assets/radio/')) {
      for (final d in _installed.values) {
        final f = File('${d.path}/$rel');
        if (f.existsSync()) return f;
      }
    }
    return null;
  }

  /// Whether a generated image (path relative to `assets/`) is on the phone (specs/art.md).
  bool hasArt(String path) {
    final id = cityOf('assets/$path');
    return id == null || _free == null || _free!.contains(id) || _installed.containsKey(id);
  }
}

/// Checks [archive] against [sha] and unpacks it into [dir]. Runs in its own isolate.
void unpackBundle(String archive, String dir, String sha) {
  final bytes = File(archive).readAsBytesSync();
  if (sha256.convert(bytes).toString() != sha) throw const BadBundle('checksum');
  final out = Directory(dir);
  if (out.existsSync()) out.deleteSync(recursive: true);
  out.createSync(recursive: true);
  for (final f in TarDecoder().decodeBytes(gzip.decode(bytes))) {
    if (!f.isFile) continue;
    if (f.name.startsWith('/') || f.name.contains(r'\') || f.name.split('/').contains('..')) {
      throw BadBundle('path ${f.name}');
    }
    File('$dir/${f.name}')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(f.content);
  }
}

/// The app's assets plus the files of the downloaded cities under the same names.
class CityAssetBundle extends CachingAssetBundle {
  CityAssetBundle(this.library, {AssetBundle? app}) : _app = app ?? rootBundle;

  static const _shared = 'assets/shared/';
  final CityLibrary library;
  final AssetBundle _app;

  @override
  Future<ByteData> load(String key) async {
    final f = key.startsWith(_shared) ? library.resolve(key.substring(_shared.length)) : null;
    if (f == null) return _app.load(key);
    return ByteData.sublistView(await f.readAsBytes());
  }
}

/// The app-wide library and bundle; `main` loads the list before the first city.
final CityLibrary cityLibrary = CityLibrary();
final CityAssetBundle cityAssets = CityAssetBundle(cityLibrary);

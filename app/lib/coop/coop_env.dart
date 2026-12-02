import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:coop_core/coop_core.dart';
import 'package:path_provider/path_provider.dart';

/// Build configuration and device plumbing of Spolu in client F (specs/coop.md "Klient", C12):
/// the server address comes from the build (`--dart-define=COOP_SERVER=https://…`, the release
/// workflows read the repository variable), never from tuning; a build without it has Spolu off.

/// The server base of this build ('' = none, Spolu off).
const coopServerDefine = String.fromEnvironment('COOP_SERVER');

String coopServer([String raw = coopServerDefine]) => raw.trim().replaceFirst(RegExp(r'/+$'), '');

/// https://host → wss://host/v1/ws (http → ws for a local server).
String coopWsUrl(String base) => '${base.replaceFirst(RegExp('^http'), 'ws')}/v1/ws';

String coopCitiesUrl(String base) => '${base.replaceFirst(RegExp('^ws'), 'http')}/v1/cities';

/// Spolu may run in this build at all (the settings switch comes on top).
bool coopAllowed(String server, bool enabled) => enabled && server.isNotEmpty;

/// The device storage of Spolu: one JSON object in `coop.json` of the app documents, outside the
/// city save (identity, lists, switches). Read once before the game, written behind every change.
class FileKeyStore implements KeyStore {
  FileKeyStore._(this._file, this._map);

  final File? _file;
  final Map<String, String> _map;
  Timer? _flush;

  static Future<FileKeyStore> load([Future<Directory> Function()? dir]) async {
    try {
      final f = File('${(await (dir ?? getApplicationDocumentsDirectory)()).path}/coop.json');
      final map = <String, String>{};
      if (await f.exists()) {
        final j = jsonDecode(await f.readAsString());
        if (j is Map) {
          for (final e in j.entries) {
            if (e.key is String && e.value is String) map[e.key as String] = e.value as String;
          }
        }
      }
      return FileKeyStore._(f, map);
    } catch (_) {
      return FileKeyStore._(null, {});
    }
  }

  /// A store without a file (tests).
  factory FileKeyStore.memory() => FileKeyStore._(null, {});

  @override
  String? getItem(String key) => _map[key];

  @override
  void setItem(String key, String value) {
    if (_map[key] == value) return;
    _map[key] = value;
    _flush ??= Timer(const Duration(milliseconds: 300), () {
      _flush = null;
      unawaited(_write());
    });
  }

  Future<void> _write() async {
    final f = _file;
    if (f == null) return;
    try {
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(_map), flush: true);
      await tmp.rename(f.path);
    } catch (_) {}
  }
}

/// A WebSocket of dart:io for [CoopClient] (binary frames only; failures end in onClose, never
/// in the log).
CoopSocket ioSocket(
  String url, {
  required void Function() onOpen,
  required void Function(Uint8List data) onMessage,
  required void Function() onClose,
}) => _IoSocket(url, onOpen, onMessage, onClose);

class _IoSocket implements CoopSocket {
  _IoSocket(String url, void Function() onOpen, void Function(Uint8List) onMessage, this._onClose) {
    WebSocket.connect(url)
        .timeout(const Duration(seconds: 10))
        .then(
          (ws) {
            if (_closed) {
              ws.close();
              return;
            }
            _ws = ws;
            ws.listen(
              (d) {
                if (d is Uint8List) {
                  onMessage(d);
                } else if (d is List<int>) {
                  onMessage(Uint8List.fromList(d));
                }
              },
              onDone: _done,
              onError: (_) => _done(),
              cancelOnError: true,
            );
            onOpen();
          },
          onError: (_) => _done(),
        );
  }

  final void Function() _onClose;
  WebSocket? _ws;
  bool _closed = false;
  bool _reported = false;

  void _done() {
    if (_reported || _closed) return;
    _reported = true;
    _onClose();
  }

  @override
  void send(Uint8List b) => _ws?.add(b);

  @override
  void close() {
    _closed = true;
    try {
      _ws?.close();
    } catch (_) {}
  }
}

/// GET /v1/cities (specs/coop.md): JSON with people per city, the city of the day and meetups;
/// null on any failure (no log).
Future<Map<String, Object?>?> fetchCities(String server, Duration timeout) async {
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final req = await client.getUrl(Uri.parse(coopCitiesUrl(server))).timeout(timeout);
    final res = await req.close().timeout(timeout);
    if (res.statusCode != 200) return null;
    final body = await res.transform(utf8.decoder).join().timeout(timeout);
    final j = jsonDecode(body);
    return j is Map<String, Object?> ? j : null;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

/// Base of invitation links (the web game; S6 app links use the same address): `COOP_LINK_BASE`
/// of the build, else the public web game.
const coopLinkDefine = String.fromEnvironment('COOP_LINK_BASE', defaultValue: 'https://lioilsources.github.io/GTT/');

String coopLinkBase([String raw = coopLinkDefine]) {
  final b = raw.trim();
  return b.endsWith('/') ? b : '$b/';
}

/// The App Links / Universal Links host of crew links (`--dart-define=COOP_LINK_HOST=…`, docs/coop-links.md);
/// '' = links go to the web game with `?party=`.
const coopLinkHost = String.fromEnvironment('COOP_LINK_HOST');

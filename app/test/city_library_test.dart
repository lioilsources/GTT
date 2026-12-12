import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/cities/cities.dart';
import 'package:metropole/cities/city_library.dart';
import 'package:shared_gen/shared_gen.dart';

/// specs/cities.md v5 "Města ke stažení", against a local server.

Uint8List _bundle(Map<String, String> files) {
  final a = Archive();
  for (final e in files.entries) {
    a.addFile(ArchiveFile.bytes(e.key, utf8.encode(e.value)));
  }
  return Uint8List.fromList(gzip.encode(TarEncoder().encodeBytes(a)));
}

final _tokyo = {
  'packs/tokyo/manifest.pb': 'map',
  'assets/npc/tokyo/maya.png': 'portrait',
  'assets/radio/ja/i1.mp3': 'clip',
};

class _AppBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(utf8.encode('app:$key'));
}

void main() {
  late Directory tmp;
  late HttpServer server;
  late Uint8List body;
  late Future<void> Function(HttpResponse r) serve;

  setUp(() async {
    HttpOverrides.global = null;
    tmp = await Directory.systemTemp.createTemp('cities');
    body = _bundle(_tokyo);
    serve = (r) async {
      r.add(body);
      await r.close();
    };
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((q) async {
      try {
        await serve(q.response);
      } catch (_) {} // the client went away
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await tmp.delete(recursive: true);
  });

  String list({String version = 'v1', String? sha}) => jsonEncode({
    'free': ['nyc', 'prague'],
    'cities': {
      for (final c in ['tokyo', 'rio'])
        c: {
          'version': version,
          'url': 'http://${server.address.host}:${server.port}/$c',
          'sha256': sha ?? sha256.convert(body).toString(),
          'bytes': body.length,
        },
    },
  });

  Future<CityLibrary> open({String version = 'v1', String? sha}) async {
    final l = CityLibrary(dir: () async => tmp);
    await l.load(list(version: version, sha: sha));
    return l;
  }

  Future<void> until(CityLibrary l, bool Function() ok) async {
    if (ok()) return;
    final done = Completer<void>();
    void check() {
      if (ok() && !done.isCompleted) done.complete();
    }

    l.addListener(check);
    await done.future.timeout(const Duration(seconds: 20));
    l.removeListener(check);
  }

  bool idle(CityLibrary l, CityId c) => switch (l.state(c)) {
    CityState.queued || CityState.downloading || CityState.installing => false,
    _ => true,
  };

  test('free cities are always playable, the others after a download that survives a restart', () async {
    final l = await open();
    expect(l.playableCities, [CityId.nyc, CityId.prague]);
    expect(l.state(CityId.tokyo), CityState.available);
    expect(l.state(CityId.moscow), CityState.missing);
    expect(l.hasArt('npc/tokyo/maya.png'), isFalse);
    expect(l.hasArt('npc/maya.png'), isTrue);

    final seen = <int>[];
    l.addListener(() => seen.add(l.percent));
    l.download(CityId.tokyo);
    await until(l, () => idle(l, CityId.tokyo));
    expect(l.state(CityId.tokyo), CityState.installed);
    expect(seen, orderedEquals([...seen]..sort()));
    expect(l.hasArt('npc/tokyo/maya.png'), isTrue);

    final again = await open();
    expect(again.playableCities, [CityId.nyc, CityId.prague, CityId.tokyo]);
    final b = CityAssetBundle(again, app: _AppBundle());
    Future<String> read(String k) async => utf8.decode(Uint8List.sublistView(await b.load(k)));
    expect(await read('assets/shared/packs/tokyo/manifest.pb'), 'map');
    expect(await read('assets/shared/assets/npc/tokyo/maya.png'), 'portrait');
    expect(await read('assets/shared/assets/radio/ja/i1.mp3'), 'clip');
    expect(await read('assets/shared/assets/npc/maya.png'), 'app:assets/shared/assets/npc/maya.png');
    expect(await read('assets/shared/assets/radio/en/i1.mp3'), 'app:assets/shared/assets/radio/en/i1.mp3');
    expect(tmp.listSync().map((e) => e.uri.pathSegments.lastWhere((s) => s.isNotEmpty)), ['tokyo']);
  });

  test('a wrong checksum and a path outside the folder install nothing', () async {
    final l = await open(sha: '0' * 64);
    l.download(CityId.tokyo);
    await until(l, () => idle(l, CityId.tokyo));
    expect(l.state(CityId.tokyo), CityState.failed);
    expect(tmp.listSync(), isEmpty);

    body = _bundle({'../evil': 'x'});
    final m = await open();
    m.download(CityId.tokyo);
    await until(m, () => idle(m, CityId.tokyo));
    expect(m.state(CityId.tokyo), CityState.failed);
    expect(File('${tmp.parent.path}/evil').existsSync(), isFalse);
    expect(tmp.listSync(), isEmpty);
  });

  test('a server error and a stalled connection fail, the next try works', () async {
    final l = await open();
    final ok = serve;
    serve = (r) async {
      r.statusCode = 404;
      await r.close();
    };
    l.download(CityId.tokyo);
    await until(l, () => idle(l, CityId.tokyo));
    expect(l.state(CityId.tokyo), CityState.failed);

    l.stallTimeout = const Duration(milliseconds: 200);
    serve = (r) async {
      r.add(body.sublist(0, 10));
      await r.flush(); // and never closes
    };
    l.download(CityId.tokyo);
    await until(l, () => idle(l, CityId.tokyo));
    expect(l.state(CityId.tokyo), CityState.failed);

    l.stallTimeout = const Duration(seconds: 10);
    serve = ok;
    l.download(CityId.tokyo);
    await until(l, () => idle(l, CityId.tokyo));
    expect(l.state(CityId.tokyo), CityState.installed);
  });

  test('cancel stops the running download and the queue goes on', () async {
    final l = await open();
    final ok = serve;
    final started = Completer<void>();
    serve = (r) async {
      r.add(body.sublist(0, 10));
      await r.flush();
      if (!started.isCompleted) started.complete();
    };
    l.download(CityId.tokyo);
    l.download(CityId.rio);
    expect(l.state(CityId.rio), CityState.queued);
    await started.future;
    serve = ok;
    l.cancel(CityId.tokyo);
    await until(l, () => idle(l, CityId.tokyo) && idle(l, CityId.rio));
    expect(l.state(CityId.tokyo), CityState.available);
    expect(l.state(CityId.rio), CityState.installed);
  });

  test('a new app version asks for the new bundle and drops the old one after it', () async {
    final l = await open();
    l.download(CityId.tokyo);
    await until(l, () => idle(l, CityId.tokyo));
    final n = await open(version: 'v2');
    expect(n.state(CityId.tokyo), CityState.outdated);
    expect(pickStartCity(null, 'tokyo', n.playableCities), CityId.nyc);
    n.download(CityId.tokyo);
    await until(n, () => idle(n, CityId.tokyo));
    expect(n.state(CityId.tokyo), CityState.installed);
    expect(Directory('${tmp.path}/tokyo').listSync(), hasLength(1));
  });

  test('remove deletes the files; a free city stays', () async {
    final l = await open();
    l.download(CityId.tokyo);
    await until(l, () => idle(l, CityId.tokyo));
    await l.remove(CityId.tokyo);
    await l.remove(CityId.nyc);
    expect(l.state(CityId.tokyo), CityState.available);
    expect(l.state(CityId.nyc), CityState.free);
    expect(tmp.listSync(), isEmpty);
  });

  test('pubspec.yaml bundles exactly the free cities of metro.yaml', () {
    final free = RegExp(
      r'^free_cities: \[(.*)\]',
      multiLine: true,
    ).firstMatch(File('../metro.yaml').readAsStringSync())!.group(1)!.split(',').map((s) => s.trim());
    final shared = RegExp(
      r'^\s+- assets/shared/(.*)$',
      multiLine: true,
    ).allMatches(File('pubspec.yaml').readAsStringSync()).map((m) => m.group(1)!);
    expect({for (final p in shared) ?CityLibrary.cityOf('$p.')}, free.toSet());
  });
}

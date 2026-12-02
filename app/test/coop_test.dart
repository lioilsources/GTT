import 'dart:io';

import 'package:coop_core/coop_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/coop/coop_controller.dart';
import 'package:metropole/coop/coop_env.dart';
import 'package:metropole/coop/coop_paint.dart';

void main() {
  test('server address is build configuration (C12): none = Spolu off', () {
    expect(coopServer(''), '');
    expect(coopAllowed(coopServer(''), true), isFalse);
    expect(coopAllowed(coopServer('https://example.test/'), false), isFalse);
    expect(coopServer('https://example.test/'), 'https://example.test');
    expect(coopWsUrl('https://example.test'), 'wss://example.test/v1/ws');
    expect(coopWsUrl('http://127.0.0.1:8080'), 'ws://127.0.0.1:8080/v1/ws');
    expect(coopCitiesUrl('https://example.test'), 'https://example.test/v1/cities');
  });

  test('names: word lists from i18n, composed in the player language', () {
    final w = nameWordsOf(99);
    expect(w.adjectives, greaterThan(8));
    expect(w.nouns, greaterThan(8));
    expect(coopNameText('cs', const Name(0, 0, 42)), endsWith(' 42'));
  });

  test('file store keeps the identity across loads', () async {
    final dir = await Directory.systemTemp.createTemp('coop');
    final a = await FileKeyStore.load(() async => dir);
    final id = IdentityStore(a, secureBytes, nameWordsOf(99)).get().id;
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final b = await FileKeyStore.load(() async => dir);
    expect(IdentityStore(b, secureBytes, nameWordsOf(99)).get().id, id);
    await dir.delete(recursive: true);
  });

  test('edge arrows sit on the inset screen border', () {
    final p = edgePoint(100, 300, 0, 400, 800, 20);
    expect(p.dx, 380);
    expect(p.dy, 300);
  });
}

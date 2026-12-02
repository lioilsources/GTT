import 'dart:io';

import 'package:coop_core/coop_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/coop/coop_controller.dart';
import 'package:metropole/coop/coop_env.dart';
import 'package:metropole/coop/coop_links.dart';
import 'package:metropole/coop/coop_paint.dart';
import 'package:metropole/coop/table_link.dart';
import 'package:mg_api/mg_api.dart' show TableOutcome;
import 'package:shared_gen/shared_gen.dart' show Tuning;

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

  test('two table links (host and guest) play draughts to the same fingerprint', () {
    final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
    late TableLink host, guest;
    final hostIo = _Io((ply, a, fp, next) => guest.incoming(ply, a));
    final guestIo = _Io((ply, a, fp, next) => host.incoming(ply, a));
    host = TableLink('dama', 1, 'B', 99, tuning, hostIo);
    guest = TableLink('dama', 2, 'A', 99, tuning, guestIo);
    expect(host.initialFp(), guest.initialFp());
    var i = 0;
    while (!host.over && i++ < 400) {
      final mover = host.legal().isNotEmpty ? host : guest;
      final legal = mover.legal();
      if (legal.isEmpty) break;
      mover.played(legal[i % legal.length], mover.stateJson, null);
      expect(host.fp, guest.fp, reason: 'ply ${host.plies}');
    }
    expect(host.plies, greaterThan(10));
    // A server-side reconnect replays the moves to the same state.
    final again = TableLink('dama', 2, 'A', 99, tuning, guestIo, [for (final _ in []) <int>[]]);
    again.resync(unflatten([for (final m in host.history) ...?() {
      final n = moveNumbers('dama', m);
      return n == null ? null : [n.length, ...n];
    }()]));
    expect(again.fp, host.fp);
    expect(host.outcome('draw').outcome, TableOutcome.draw);
  });

  test('crew codes from invitation links', () {
    expect(partyCodeFromLink('https://links.example/m/ABCDEFGHIJ'), 'ABCDEFGHIJ');
    expect(partyCodeFromLink('/m/ABCDEFGHIJ/'), 'ABCDEFGHIJ');
    expect(partyCodeFromLink('https://example.test/GTT/?party=abcdefghij'), 'abcdefghij');
    expect(partyCodeFromLink('/?join=X2'), 'X2');
    expect(partyCodeFromLink('/'), isNull);
  });

  test('edge arrows sit on the inset screen border', () {
    final p = edgePoint(100, 300, 0, 400, 800, 20);
    expect(p.dx, 380);
    expect(p.dy, 300);
  });
}

class _Io implements TableIo {
  _Io(this.onMove);
  final void Function(int ply, List<int> a, int fp, int next) onMove;
  @override
  void move(int ply, List<int> a, int fp, int next) => onMove(ply, a, fp, next);
  @override
  void ack(int ply, int fp, int next) {}
  @override
  void leaveMatch() {}
  @override
  double? moveLeftS() => null;
  @override
  String note(String end, TableOutcome outcome) => end;
}

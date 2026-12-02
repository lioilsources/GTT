import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:coop_core/coop_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metropole/coop/coop_controller.dart';
import 'package:metropole/coop/coop_env.dart';
import 'package:metropole/coop/table_link.dart';
import 'package:mg_api/mg_api.dart' show TableOutcome;
import 'package:shared_gen/coop_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';

/// Cross-client smoke of Spolu S6 (plan 07 kap. 10: "Web a appka v jedné místnosti, partie dámy mezi
/// nimi se shodným otiskem"). The client F side runs here without UI: the real coop_core client over
/// dart:io and the app's [TableLink] with the Dart rules; the web side is web/scripts/coopCross.ts.
/// Skipped unless COOP_SMOKE_SERVER (https://…) and COOP_SMOKE_DIR (a folder both sides share) are set.
/// The guest accepts a table invitation, plays random legal moves and writes its end to f_end.json.
void main() {
  final server = Platform.environment['COOP_SMOKE_SERVER'] ?? '';
  final dir = Platform.environment['COOP_SMOKE_DIR'] ?? '';
  test('F at one table with W: draughts end with the same fingerprint', () async {
    HttpOverrides.global = null; // flutter_test blocks the network; this test talks to the real server
    final tuning = Tuning.fromYaml(File('../content/tuning.yaml').readAsStringSync());
    final ct = tuning.coop;
    final log = File('$dir/f_log.txt')..writeAsStringSync('');
    void say(String s) => log.writeAsStringSync('${DateTime.now().toIso8601String()} $s\n', mode: FileMode.append);
    final identity = IdentityStore(MemoryKeyStore(), secureBytes, nameWordsOf(ct.nameNumMax));
    final client = CoopClient(
      CoopClientEnv(
        url: coopWsUrl(coopServer(server)),
        tuning: ct,
        city: CityId.values.indexOf(CityId.prague),
        identity: identity,
        socket: ioSocket,
        wall: () => DateTime.now().millisecondsSinceEpoch,
      ),
    );
    final clock = Stopwatch()..start();
    double now() => clock.elapsedMicroseconds / 1000;
    final own = OwnPose();
    final rnd = math.Random(7);
    TableLink? link;
    pb.Match? match;
    double moveDeadline = -1;
    final done = Completer<Map<String, Object?>>();
    var started = false;

    final io = _Io.make(
      move: (ply, a, fp, next) => client.move(match!.match, ply, a, fp, next),
      ack: (ply, fp, next) => client.moveAck(match!.match, ply, fp, next),
      leaveMatch: () => client.matchLeave(match!.match),
      left: () => moveDeadline < 0 ? null : (moveDeadline - now()) / 1000,
    );

    client.listeners.add((e) {
      switch (e) {
        case CoopEvent.room:
          say('room slot ${client.slot} peers ${client.peers.length}');
          File('$dir/f_ready.json').writeAsStringSync(jsonEncode({'slot': client.slot, 'name': client.name.toList()}));
        case CoopEvent.signal:
          for (final s in [...client.inbox]) {
            say('signal ${s.kind} from ${s.from} mode ${s.mode}');
            if (s.kind == pb.SignalKind.SIGNAL_INVITE_GAME && s.mode == pb.MatchMode.MATCH_TABLE) {
              client.signal(pb.SignalKind.SIGNAL_ACCEPT, s.from, null);
            }
          }
          client.inbox.clear();
        case CoopEvent.match:
          final m = match = client.match!;
          if (link == null) {
            link = TableLink(
              MinigameId.values[m.game].id,
              m.seat == 2 ? 2 : 1,
              'W',
              m.seed,
              tuning,
              io,
              unflatten(m.moves),
            );
            say('match ${m.match} game ${MinigameId.values[m.game].id} seat ${m.seat} seed ${m.seed}');
            client.matchReady(m.match, link!.initialFp());
          } else {
            link!.resync(unflatten(m.moves));
          }
        case CoopEvent.matchGo:
          started = true;
          moveDeadline = now() + ct.tableMoveS * 1000;
          say('go ${match?.startMs}');
        case CoopEvent.moveIn:
          for (final x in [...client.moveIns]) {
            moveDeadline = now() + ct.tableMoveS * 1000;
            link?.incoming(x.ply, x.a);
          }
          client.moveIns.clear();
        case CoopEvent.matchPeer:
          for (final p in [...client.matchPeers]) {
            if (p.state == pb.PeerState.PEER_PROGRESS) link?.confirmed(p.step);
          }
          client.matchPeers.clear();
        case CoopEvent.matchEnd:
          for (final x in [...client.matchEnds]) {
            final l = link;
            if (l == null || done.isCompleted) continue;
            final end = l.end(x.reason, x.loser);
            final out = {
              'reason': x.reason.name,
              'outcome': end.outcome.id,
              'plies': l.plies,
              'fp': l.fp,
              'state': l.stateJson,
            };
            say('end $out');
            done.complete(out);
          }
          client.matchEnds.clear();
        default:
          break;
      }
    });

    // Where to stand: the web side writes its car position next to the draughts spot.
    var lastT = now();
    final timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      final n = now();
      final f = File('$dir/w_pos.json');
      if (f.existsSync()) {
        try {
          final j = jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
          own
            ..x = (j['x'] as num).toDouble() + 6
            ..y = (j['y'] as num).toDouble() + 6;
        } catch (_) {}
      }
      client.update(n, (n - lastT) / 1000, own);
      lastT = n;
      final l = link;
      if (l != null && started) {
        l.tick(n, ct.tableResendS * 1000);
        final legal = l.legal();
        if (legal.isNotEmpty && client.state == CoopState.joined) {
          final a = legal[rnd.nextInt(legal.length)];
          l.played(a, l.stateJson, null);
          moveDeadline = n + ct.tableMoveS * 1000;
        }
      }
    });
    client.start(now());
    final out = await done.future.timeout(const Duration(minutes: 12));
    timer.cancel();
    File('$dir/f_end.json').writeAsStringSync(jsonEncode(out));
    client.stop();
    expect(out['outcome'], isNot(TableOutcome.voided.id));
  }, skip: server.isEmpty || dir.isEmpty ? 'COOP_SMOKE_SERVER and COOP_SMOKE_DIR not set' : null, timeout: const Timeout(Duration(minutes: 15)));
}

class _Io implements TableIo {
  _Io({required this.move_, required this.ack_, required this.leaveMatch_, required this.left});
  factory _Io.make({
    required void Function(int, List<int>, int, int) move,
    required void Function(int, int, int) ack,
    required void Function() leaveMatch,
    required double? Function() left,
  }) => _Io(move_: move, ack_: ack, leaveMatch_: leaveMatch, left: left);
  final void Function(int, List<int>, int, int) move_;
  final void Function(int, int, int) ack_;
  final void Function() leaveMatch_;
  final double? Function() left;
  @override
  void move(int ply, List<int> a, int fp, int next) => move_(ply, a, fp, next);
  @override
  void ack(int ply, int fp, int next) => ack_(ply, fp, next);
  @override
  void leaveMatch() => leaveMatch_();
  @override
  double? moveLeftS() => left();
  @override
  String note(String end, TableOutcome outcome) => end;
}

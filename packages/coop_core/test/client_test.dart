import 'dart:io';
import 'dart:typed_data';

import 'package:coop_core/coop_core.dart';
import 'package:fixnum/fixnum.dart';
import 'package:shared_gen/coop_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';
import 'package:test/test.dart';

final tuning = Tuning.fromYaml(File('../../content/tuning.yaml').readAsStringSync());
final ct = tuning.coop;
const words = NameWords(32, 32, 99);

/// Deterministic "random" bytes.
RandomBytes counter([int start = 1]) {
  var c = start;
  return (n) => Uint8List.fromList(List.generate(n, (_) => c++ & 255));
}

class FakeSocket implements CoopSocket {
  FakeSocket(this.onOpen, this.onMessage, this.onClose);
  final void Function() onOpen;
  final void Function(Uint8List) onMessage;
  final void Function() onClose;
  final List<pb.ClientMsg> sent = [];
  bool closed = false;
  @override
  void send(Uint8List b) => sent.add(pb.ClientMsg.fromBuffer(b));
  @override
  void close() => closed = true;
  void server(pb.ServerMsg m) => onMessage(m.writeToBuffer());
}

class Rig {
  Rig({KeyStore? store}) : store = store ?? MemoryKeyStore() {
    identity = IdentityStore(this.store, counter(), words);
    client = CoopClient(
      CoopClientEnv(
        url: 'ws://test/v1/ws',
        tuning: ct,
        city: 1,
        identity: identity,
        wall: () => wall,
        socket: (url, {required onOpen, required onMessage, required onClose}) {
          final s = FakeSocket(onOpen, onMessage, onClose);
          sockets.add(s);
          return s;
        },
      ),
    );
  }
  final KeyStore store;
  late final IdentityStore identity;
  late final CoopClient client;
  final List<FakeSocket> sockets = [];
  int wall = 1700000000000;
  FakeSocket get ws => sockets.last;

  void join({List<pb.PeerJoin> peers = const []}) {
    client.start(0);
    ws.onOpen();
    ws.server(pb.ServerMsg(welcome: pb.Welcome(protocol: ct.protocol, serverMs: Int64(wall + 5000))));
    ws.server(pb.ServerMsg(room: pb.Room(city: 1, slot: 3, peers: peers)));
  }
}

pb.PeerJoin peer(int slot, int b) => pb.PeerJoin(
  slot: slot,
  id: List.filled(16, b),
  name: pb.Name(adj: 1, noun: 2, num: 3),
  look: pb.Look(car: 4),
  color: slot % 8,
);

void main() {
  test('Hello with the stored identity, Join after Welcome, joined after Room', () {
    final r = Rig();
    r.join(peers: [peer(1, 7)]);
    final hello = r.ws.sent.first.hello;
    expect(hello.protocol, ct.protocol);
    expect(hello.id.length, 16);
    expect(hello.key.length, 32);
    expect(r.ws.sent[1].join.city, 1);
    expect(r.client.state, CoopState.joined);
    expect(r.client.slot, 3);
    expect(r.client.peers.keys, [1]);
    expect(r.client.serverOffset, 5000);
    // The identity survives a restart through the store.
    final again = IdentityStore(r.store, counter(100), words).get();
    expect(again.id, hello.id);
  });

  test('poses: send_hz while moving, idle_send_hz standing, status changes go at once', () {
    final r = Rig();
    r.join();
    final own = OwnPose()
      ..x = 12.34
      ..y = -5
      ..speed = 10;
    var t = 0.0;
    for (var i = 0; i < 60; i++) {
      r.client.update(t, 1 / 60, own);
      t += 1000 / 60;
    }
    final poses = r.ws.sent.where((m) => m.hasPose()).toList();
    expect(poses.length, inInclusiveRange(ct.sendHz - 1, ct.sendHz + 1));
    expect(poses.first.pose.xDm, 123);
    expect(poses.first.pose.yDm, -50);
    own.paused = true;
    r.client.update(t, 1 / 60, own);
    expect(r.ws.sent.last.pose.status, pb.Status.STATUS_PHONE);
  });

  test('peer poses are interpolated, PeerLeave removes', () {
    final r = Rig();
    r.join(peers: [peer(2, 9)]);
    for (var i = 0; i < 10; i++) {
      r.client.receive(
        pb.ServerMsg(
          poses: pb.Poses(
            poses: [
              pb.PeerPose(
                slot: 2,
                pose: pb.Pose(tMs: i * 125, xDm: i * 10, yDm: 0, heading: 256, speedCms: 800),
              ),
            ],
          ),
        ).writeToBuffer(),
      );
      r.client.update(i * 125.0, 0.125, null);
    }
    final p = r.client.peers[2]!;
    expect(p.track.visible, isTrue);
    expect(p.track.x, greaterThan(0));
    r.client.receive(pb.ServerMsg(peerLeave: pb.PeerLeave(slot: 2)).writeToBuffer());
    expect(r.client.peers, isEmpty);
  });

  test('outage: reconnect after reconnect_min_s, doubling; REFUSE_UPDATE stops for good', () {
    final r = Rig();
    r.client.start(0);
    r.ws.onClose();
    expect(r.client.state, CoopState.waiting);
    expect(r.client.retryInMs, ct.reconnectMinS * 1000);
    r.client.update(ct.reconnectMinS * 1000, 0, null);
    expect(r.sockets.length, 2);
    r.ws.onClose();
    expect(r.client.retryInMs, closeTo(ct.reconnectMinS * 2000, 1e-6));
    r.client.update(ct.reconnectMinS * 3000, 0, null);
    r.ws.onOpen();
    var updated = false;
    r.client.listeners.add((e) => updated |= e == CoopEvent.update);
    r.ws.server(pb.ServerMsg(refused: pb.Refused(reason: pb.RefuseReason.REFUSE_UPDATE)));
    expect(r.client.state, CoopState.off);
    expect(updated, isTrue);
  });

  test('REFUSE_BAD_KEY draws a new identity', () {
    final r = Rig();
    r.client.start(0);
    r.ws.onOpen();
    final before = r.identity.get().id;
    r.ws.server(pb.ServerMsg(refused: pb.Refused(reason: pb.RefuseReason.REFUSE_BAD_KEY)));
    expect(r.identity.get().id, isNot(before));
  });

  test('signals: limit of one per signal_min_ms; match messages', () {
    final r = Rig();
    r.join(peers: [peer(1, 7)]);
    expect(r.client.signal(pb.SignalKind.SIGNAL_HELLO, 1, null), isTrue);
    expect(r.client.signal(pb.SignalKind.SIGNAL_HELLO, 1, null), isFalse);
    r.client.update(ct.signalMinMs + 1.0, 0, null);
    expect(r.client.signal(pb.SignalKind.SIGNAL_NICE, 0, null), isTrue);
    r.ws.server(pb.ServerMsg(match: pb.Match(match: 5, mode: pb.MatchMode.MATCH_TABLE, seat: 2, seed: 77)));
    expect(r.client.match?.seat, 2);
    r.ws.server(pb.ServerMsg(moveIn: pb.MoveIn(match: 5, ply: 1, a: [-1, 3])));
    expect(r.client.moveIns.single.a, [-1, 3]);
    r.ws.server(pb.ServerMsg(matchEnd: pb.MatchEnd(match: 5, reason: pb.EndReason.END_DONE)));
    expect(r.client.match, isNull);
  });

  test('a throwing store still gives an identity', () {
    final r = Rig(store: _Throwing());
    expect(r.identity.get().id.length, 16);
  });

  test('device lists: block, people, crew', () {
    final s = MemoryKeyStore();
    final l = DeviceLists(s, ct.partyCodeBytes);
    l.setBlocked('00' * 16, const Name(1, 2, 3), true);
    expect(DeviceLists(s, ct.partyCodeBytes).blockedIds().single.length, 16);
    expect(l.meet('ab', const Name(1, 1, 1), 5), isTrue);
    expect(l.meet('ab', const Name(1, 1, 1), 6), isFalse);
    l.setParty([1, 2, 3, 4, 5, 6]);
    expect(DeviceLists(s, ct.partyCodeBytes).party(), [1, 2, 3, 4, 5, 6]);
  });

  test('encounters: a high five once per cooldown, a convoy tick after convoy_tick_s', () {
    final e = Encounters(ct);
    final own = Mover(0, 0, ct.highfiveMinMps, 0, 0);
    final out = e.update(0, 0.1, own, [Mover(ct.highfiveM / 2, 0, -1, 0, 0, 'a')]);
    expect(out.map((x) => x.kind), ['highfive']);
    expect(e.update(0.1, 0.1, own, [Mover(ct.highfiveM / 2, 0, -1, 0, 0, 'a')]), isEmpty);
    final e2 = Encounters(ct);
    final v = ct.convoyMinMps + 1;
    var ticks = 0;
    for (double t = 0; t < ct.convoyTickS + 0.5; t += 0.1) {
      ticks += e2
          .update(t, 0.1, Mover(0, 0, v, 0, 0), [Mover(ct.convoyM / 2, ct.highfiveM * 2, v, 0, 0, 'b')])
          .where((x) => x.kind == 'convoy')
          .length;
    }
    expect(ticks, 1);
  });

  test('v8: queues race messages and keeps the room race', () {
    final r = Rig();
    r.join();
    expect(r.client.serverProtocol, ct.protocol);
    expect(r.client.racesOn, isTrue);
    expect(r.client.sendRace(pb.ClientMsg(raceReady: pb.RaceReady(race: 3))), isTrue);
    expect(r.ws.sent.last.hasRaceReady(), isTrue);
    r.ws.server(
      pb.ServerMsg(
        raceOpen: pb.RaceOpen(race: 3, track: 1, startMs: Int64(5000), from: 4, laps: 2, phase: pb.RacePhase.RACE_OPEN, people: 1),
      ),
    );
    r.ws.server(pb.ServerMsg(raceState: pb.RaceState(race: 3, rows: [pb.RaceRow(i: 0, lap: 1, ms: -1, best: -1)])));
    expect(r.client.raceOpen?.race, 3);
    expect([for (final m in r.client.raceIn) m.whichBody()], [pb.ServerMsg_Body.raceOpen, pb.ServerMsg_Body.raceState]);
    r.ws.server(pb.ServerMsg(raceOpen: pb.RaceOpen(race: 3, phase: pb.RacePhase.RACE_NONE)));
    expect(r.client.raceOpen, isNull);
  });

  test('v8: races stay local on an older server', () {
    final r = Rig();
    r.client.start(0);
    r.ws.onOpen();
    r.ws.server(pb.ServerMsg(welcome: pb.Welcome(protocol: 5, serverMs: Int64(r.wall))));
    r.ws.server(pb.ServerMsg(room: pb.Room(city: 1, slot: 3)));
    expect(r.client.racesOn, isFalse);
    final n = r.ws.sent.length;
    expect(r.client.sendRace(pb.ClientMsg(raceReady: pb.RaceReady(race: 3))), isFalse);
    expect(r.ws.sent, hasLength(n));
  });

  test('signal and note keys exist', () {
    expect(signalKey(pb.SignalKind.SIGNAL_FOLLOW_ME).key, 'coopSig_followMe');
    expect(noteKey(pb.NoteKind.NOTE_SHORTCUT).key, 'coopNote_shortcut');
  });
}

class _Throwing implements KeyStore {
  @override
  String? getItem(String key) => throw StateError('blocked');
  @override
  void setItem(String key, String value) => throw StateError('blocked');
}

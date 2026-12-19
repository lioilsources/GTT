import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fixnum/fixnum.dart';
import 'package:shared_gen/coop_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart' show TuningCoop;

import 'identity.dart';
import 'interp.dart';
import 'rules.dart';

/// The Spolu connection of one client (specs/coop.md v7 "Klient"): one WebSocket opened only after
/// the first frame, reconnect with a doubling delay, Hello → Join → Room, own poses at send_hz /
/// idle_send_hz, peers with interpolated tracks, S2–S5 messages. Pure apart from the injected
/// socket and clocks: no timers, everything advances in update(); errors never reach the log.
/// Port of web/src/coop/client.ts.

/// The part of a WebSocket the client uses (dart:io in the app, a fake in tests).
abstract interface class CoopSocket {
  void send(Uint8List b);
  void close();
}

/// Opens a socket; the callbacks come later (asynchronously), onClose also after a failed open.
typedef SocketFactory =
    CoopSocket Function(
      String url, {
      required void Function() onOpen,
      required void Function(Uint8List data) onMessage,
      required void Function() onClose,
    });

enum CoopState { idle, connecting, joined, waiting, off }

enum CoopEvent {
  update,
  renameLimit,
  name,
  peers,
  signal,
  offer,
  contacts,
  partyCode,
  room,
  partyBad,
  board,
  notes,
  thanks,
  traces,
  match,
  matchPeer,
  matchGo,
  moveIn,
  matchEnd,
  matchLost,
  meetShot,
  partyWeek,

  /// v8: a race message came (drain [CoopClient.raceIn]).
  race,
}

class LookIdx {
  const LookIdx(this.car, this.paint, this.wheels, this.decal);
  final int car, paint, wheels, decal;
  String get key => '$car,$paint,$wheels,$decal';
}

/// Own car for the pose (game units).
class OwnPose {
  double x = 0, y = 0, heading = 0, speed = 0;
  int layer = 0;
  bool braking = false, lights = false, airborne = false, paused = false, horn = false;

  /// Catalog index of the minigame being played, or -1.
  int minigame = -1;
}

class Incoming {
  Incoming(this.from, this.kind, this.thing, this.to, this.at, this.mode);
  final int from, to;
  final pb.SignalKind kind;
  final pb.Thing? thing;
  final double at;
  final pb.MatchMode mode;
}

class Peer {
  Peer(this.slot, this.id, this.name, this.look, this.color, this.party, this.track);
  final int slot;
  final Uint8List id;
  Name name;
  LookIdx look;
  int color;
  bool party;
  pb.Status status = pb.Status.STATUS_DRIVING;
  int minigame = 0;
  final PeerTrack track;

  /// Last map dot (metres) and when it came (local ms), or null.
  ({double x, double y, double at})? dot;
  double hornAt = double.negativeInfinity;
  late final String idHex = hex(id);
}

class CoopClientEnv {
  CoopClientEnv({
    required this.url,
    required this.tuning,
    required this.city,
    required this.identity,
    required this.socket,
    required this.wall,
    this.party,
    this.blocked,
  });
  final String url;
  final TuningCoop tuning;

  /// City index in CityId order.
  final int city;
  final IdentityStore identity;
  final SocketFactory socket;

  /// Wall clock, ms since 1970.
  final int Function() wall;

  /// The crew code sent in every Join, or null.
  final Uint8List? Function()? party;

  /// Blocked ids, sent again after every Room.
  final List<Uint8List> Function()? blocked;
}

Name _name(pb.Name? n) => n == null ? const Name(0, 0, 1) : Name(n.adj, n.noun, n.num);
pb.Name _pbName(Name n) => pb.Name(adj: n.adj, noun: n.noun, num: n.num);
pb.Look _pbLook(LookIdx l) => pb.Look(car: l.car, paint: l.paint, wheels: l.wheels, decal: l.decal);

class CoopClient {
  CoopClient(this.env) : _interp = InterpTuning.of(env.tuning);

  final CoopClientEnv env;
  final InterpTuning _interp;
  CoopState state = CoopState.idle;
  final Map<int, Peer> peers = {};

  /// Own slot in the room (0 = none).
  int slot = 0;

  /// Server minus wall clock (ms) once known.
  int? serverOffset;

  /// Counters for the data budget (payload bytes).
  int msgsIn = 0, msgsOut = 0, bytesIn = 0, bytesOut = 0, connects = 0;
  final List<void Function(CoopEvent e)> listeners = [];
  final List<Incoming> inbox = [];
  final List<({int from, Uint8List id})> offers = [];
  List<pb.ContactInfo>? contacts;
  Uint8List? partyCode;
  Uint8List roomParty = Uint8List(0);
  pb.Board? board;
  List<pb.Note>? notes;
  final List<pb.Thank> thanks = [];
  List<pb.Trace> traces = [];
  pb.Match? match;
  final List<pb.MatchPeer> matchPeers = [];
  final List<({int match, int ply, List<int> a})> moveIns = [];
  final List<pb.MatchEnd> matchEnds = [];
  final List<({int from, int landmark, int atMs})> meetShots = [];
  ({int week, int dm, int goalDm})? partyWeek;

  /// v8: protocol of the server (Welcome), 0 until known.
  int serverProtocol = 0;

  /// v8: the race of the room (last RaceOpen; null = none or RACE_NONE).
  pb.RaceOpen? raceOpen;

  /// v8: race messages not yet taken by the race UI (drained on [CoopEvent.race]).
  final List<pb.ServerMsg> raceIn = [];

  double _matchCheck = -1;
  double _lastSignal = double.negativeInfinity;
  int _district = -1;
  CoopSocket? _ws;
  int _attempt = 0;
  double _nextTry = 0;
  double _now = 0;
  int _seq = 0;
  double _lastPose = double.negativeInfinity;
  double _lastPing = 0;
  pb.Status? _lastStatus;
  LookIdx _look = const LookIdx(0, 0, 0, 0);
  String _sentLook = '';
  Identity? _me;
  Uint8List? _sentParty;

  void _emit(CoopEvent e) {
    for (final l in [...listeners]) {
      l(e);
    }
  }

  /// Allowed to connect from now on (after the first frame).
  void start(double nowMs) {
    if (state != CoopState.idle) return;
    _now = nowMs;
    _open();
  }

  /// Stops for good (settings switch off, REFUSE_UPDATE).
  void stop() {
    state = CoopState.off;
    _drop();
  }

  /// Back on after stop().
  void resume(double nowMs) {
    if (state != CoopState.off) return;
    state = CoopState.idle;
    _attempt = 0;
    start(nowMs);
  }

  /// Network or app came back: try now instead of waiting.
  void retryNow() {
    if (state == CoopState.waiting) _nextTry = _now;
  }

  void setLook(LookIdx l) => _look = l;

  bool rename() {
    if (state != CoopState.joined) return false;
    _send(pb.ClientMsg(rename: pb.Rename(name: _pbName(env.identity.drawNew()))));
    return true;
  }

  /// Server ms now (wall clock with the server offset).
  int serverNowMs() => env.wall() + (serverOffset ?? 0);

  /// Wall-clock seconds, from the server clock once known (city of the day, meetups).
  int nowS() => (serverNowMs() / 1000).floor();

  /// One frame: reconnects, sends the own pose and pings, samples peer tracks.
  void update(double nowMs, double dt, OwnPose? own) {
    _now = nowMs;
    final t = env.tuning;
    if (state == CoopState.waiting && nowMs >= _nextTry) _open();
    if (state == CoopState.joined) {
      if (own != null) _sendPose(own, nowMs);
      if (nowMs - _lastPing >= t.pingS * 1000) {
        _lastPing = nowMs;
        _send(pb.ClientMsg(ping: pb.Ping(tMs: nowMs.round() % 65536)));
      }
    }
    for (final p in peers.values) {
      p.track.sample(nowMs, dt);
    }
    if (_matchCheck >= 0 && nowMs > _matchCheck) {
      _matchCheck = -1;
      if (match != null) {
        match = null;
        _emit(CoopEvent.matchLost);
      }
    }
  }

  void _sendPose(OwnPose o, double nowMs) {
    final t = env.tuning;
    final moving = o.speed.abs() >= t.movingMps;
    final status = o.paused
        ? pb.Status.STATUS_PHONE
        : (o.minigame >= 0 ? pb.Status.STATUS_MINIGAME : (moving ? pb.Status.STATUS_DRIVING : pb.Status.STATUS_STOPPED));
    final changed = status != _lastStatus;
    final every = 1000 / (moving ? t.sendHz : t.idleSendHz);
    if (_look.key != _sentLook) {
      _sentLook = _look.key;
      _send(pb.ClientMsg(look: _pbLook(_look)));
    }
    if (!changed && nowMs - _lastPose < every - 4) return;
    _lastPose = nowMs;
    _lastStatus = status;
    _seq = (_seq + 1) & 0xFFFFFFFF;
    var flags = 0;
    if (o.braking) flags |= pb.PoseFlag.POSE_FLAG_BRAKE.value;
    if (o.lights) flags |= pb.PoseFlag.POSE_FLAG_LIGHTS.value;
    if (o.airborne) flags |= pb.PoseFlag.POSE_FLAG_JUMP.value;
    if (o.horn) flags |= pb.PoseFlag.POSE_FLAG_HORN.value;
    _send(
      pb.ClientMsg(
        pose: pb.Pose(
          seq: _seq,
          tMs: nowMs.round() % 65536,
          xDm: (o.x * 10).round(),
          yDm: (o.y * 10).round(),
          heading: headingUnits(o.heading),
          speedCms: (o.speed * 100).round(),
          layer: o.layer,
          flags: flags,
          status: status,
          minigame: status == pb.Status.STATUS_MINIGAME ? o.minigame : 0,
        ),
      ),
    );
  }

  void _open() {
    _drop();
    state = CoopState.connecting;
    connects++;
    late final CoopSocket ws;
    try {
      ws = env.socket(
        env.url,
        onOpen: () {
          if (!identical(_ws, ws)) return;
          final me = _me = env.identity.get();
          _send(
            pb.ClientMsg(
              hello: pb.Hello(
                protocol: env.tuning.protocol,
                id: me.id,
                key: me.key,
                name: _pbName(me.name),
                look: _pbLook(_look),
              ),
            ),
          );
          _sentLook = _look.key;
        },
        onMessage: (d) {
          if (identical(_ws, ws)) receive(d);
        },
        onClose: () {
          if (!identical(_ws, ws)) return;
          _ws = null;
          _lost();
        },
      );
    } catch (_) {
      _lost();
      return;
    }
    _ws = ws;
  }

  void _drop() {
    final ws = _ws;
    _ws = null;
    if (ws != null) {
      try {
        ws.close();
      } catch (_) {}
    }
    slot = 0;
    if (peers.isNotEmpty) {
      peers.clear();
      _emit(CoopEvent.peers);
    }
  }

  void _lost() {
    slot = 0;
    if (peers.isNotEmpty) {
      peers.clear();
      _emit(CoopEvent.peers);
    }
    if (state == CoopState.off) return;
    final t = env.tuning;
    final delay = math.min(t.reconnectMinS * math.pow(2, _attempt), t.reconnectMaxS) * 1000;
    _attempt = math.min(_attempt + 1, 30);
    _nextTry = _now + delay;
    state = CoopState.waiting;
  }

  /// Delay of the next attempt in ms.
  double get retryInMs => state == CoopState.waiting ? math.max(0, _nextTry - _now) : 0;

  void _send(pb.ClientMsg m) {
    final ws = _ws;
    if (ws == null) return;
    final b = normalized(m).writeToBuffer();
    try {
      ws.send(b);
    } catch (_) {
      return;
    }
    msgsOut++;
    bytesOut += b.length;
  }

  /// One server frame. Unreadable frames are dropped silently.
  void receive(Uint8List b) {
    pb.ServerMsg m;
    try {
      m = pb.ServerMsg.fromBuffer(b);
    } catch (_) {
      return;
    }
    msgsIn++;
    bytesIn += b.length;
    switch (m.whichBody()) {
      case pb.ServerMsg_Body.welcome:
        final w = m.welcome;
        serverOffset = w.serverMs.toInt() - env.wall();
        serverProtocol = w.protocol;
        if (w.hasName()) {
          env.identity.setName(_name(w.name));
          _emit(CoopEvent.name);
        }
        final party = env.party?.call();
        _sentParty = party;
        _send(pb.ClientMsg(join: pb.Join(city: env.city, party: party)));
      case pb.ServerMsg_Body.room:
        final r = m.room;
        peers.clear();
        notes = null;
        raceOpen = null; // a race of this room comes again as RaceOpen
        traces = [];
        slot = r.slot;
        for (final p in r.peers) {
          _upsert(p);
        }
        state = CoopState.joined;
        _attempt = 0;
        _lastPose = double.negativeInfinity;
        _lastStatus = null;
        roomParty = Uint8List.fromList(r.party);
        if (r.party.isEmpty) partyWeek = null;
        _district = -1;
        _matchCheck = match != null ? _now + 2000 : -1;
        for (final id in env.blocked?.call() ?? const <Uint8List>[]) {
          _send(pb.ClientMsg(block: pb.Block(id: id, on: true)));
        }
        _emit(CoopEvent.peers);
        _emit(CoopEvent.room);
        if (_sentParty != null && _sentParty!.isNotEmpty && r.party.isEmpty) _emit(CoopEvent.partyBad);
      case pb.ServerMsg_Body.signal:
        if (!m.signal.hasSignal()) break;
        final sg = m.signal.signal;
        final th = sg.hasThing() && sg.thing.kind != pb.ThingKind.THING_NONE ? sg.thing : null;
        inbox.add(Incoming(m.signal.from, sg.kind, th, sg.to, _now, sg.mode));
        if (inbox.length > 16) inbox.removeAt(0);
        _emit(CoopEvent.signal);
      case pb.ServerMsg_Body.contactOffer:
        offers.add((from: m.contactOffer.from, id: Uint8List.fromList(m.contactOffer.id)));
        if (offers.length > 8) offers.removeAt(0);
        _emit(CoopEvent.offer);
      case pb.ServerMsg_Body.contacts:
        contacts = m.contacts.list;
        _emit(CoopEvent.contacts);
      case pb.ServerMsg_Body.partyCode:
        partyCode = Uint8List.fromList(m.partyCode.code);
        roomParty = Uint8List.fromList(m.partyCode.code);
        _emit(CoopEvent.partyCode);
      case pb.ServerMsg_Body.peerJoin:
        _upsert(m.peerJoin);
        _emit(CoopEvent.peers);
      case pb.ServerMsg_Body.peerLeave:
        if (peers.remove(m.peerLeave.slot) != null) _emit(CoopEvent.peers);
      case pb.ServerMsg_Body.poses:
        for (final pp in m.poses.poses) {
          final peer = peers[pp.slot];
          if (peer == null || !pp.hasPose()) continue;
          final p = pp.pose;
          peer.status = p.status;
          peer.minigame = p.minigame;
          if (p.flags & pb.PoseFlag.POSE_FLAG_HORN.value != 0) peer.hornAt = _now;
          peer.track.push(
            PoseIn(
              x: p.xDm / 10,
              y: p.yDm / 10,
              heading: headingRad(p.heading),
              speed: p.speedCms / 100,
              layer: p.layer,
              t: p.tMs,
            ),
            _now,
          );
        }
      case pb.ServerMsg_Body.dots:
        for (final d in m.dots.dots) {
          final peer = peers[d.slot];
          if (peer != null) peer.dot = (x: d.xDm / 10, y: d.yDm / 10, at: _now);
        }
      case pb.ServerMsg_Body.pong:
        serverOffset = m.pong.serverMs.toInt() - env.wall();
      case pb.ServerMsg_Body.nameSet:
        if (m.nameSet.hasName()) {
          env.identity.setName(_name(m.nameSet.name));
          _emit(CoopEvent.name);
        }
      case pb.ServerMsg_Body.refused:
        _refused(m.refused.reason);
      case pb.ServerMsg_Body.board:
        board = m.board;
        _emit(CoopEvent.board);
      case pb.ServerMsg_Body.notes:
        notes = m.notes.list;
        _emit(CoopEvent.notes);
      case pb.ServerMsg_Body.thanks:
        thanks.addAll(m.thanks.list);
        if (thanks.length > 32) thanks.removeRange(0, thanks.length - 32);
        _emit(CoopEvent.thanks);
      case pb.ServerMsg_Body.traces:
        traces = m.traces.list;
        _emit(CoopEvent.traces);
      case pb.ServerMsg_Body.match:
        match = m.match;
        _matchCheck = -1;
        _emit(CoopEvent.match);
      case pb.ServerMsg_Body.matchPeer:
        final mp = m.matchPeer;
        final cur = match;
        if (cur == null || cur.match != mp.match) break;
        if (mp.state == pb.PeerState.PEER_READY) cur.peerReady = true;
        matchPeers.add(mp);
        if (matchPeers.length > 16) matchPeers.removeAt(0);
        _emit(CoopEvent.matchPeer);
      case pb.ServerMsg_Body.matchGo:
        final cur = match;
        if (cur == null || cur.match != m.matchGo.match) break;
        cur.startMs = m.matchGo.startMs;
        _emit(CoopEvent.matchGo);
      case pb.ServerMsg_Body.moveIn:
        final mi = m.moveIn;
        if (match?.match != mi.match) break;
        moveIns.add((match: mi.match, ply: mi.ply, a: [...mi.a]));
        _emit(CoopEvent.moveIn);
      case pb.ServerMsg_Body.matchEnd:
        if (match?.match == m.matchEnd.match) match = null;
        matchEnds.add(m.matchEnd);
        _emit(CoopEvent.matchEnd);
      case pb.ServerMsg_Body.meetShotGo:
        final g = m.meetShotGo;
        meetShots.add((from: g.from, landmark: g.landmark, atMs: g.atMs.toInt()));
        if (meetShots.length > 4) meetShots.removeAt(0);
        _emit(CoopEvent.meetShot);
      case pb.ServerMsg_Body.partyWeek:
        final w = m.partyWeek;
        partyWeek = (week: w.week, dm: w.dm.toInt(), goalDm: w.goalDm.toInt());
        _emit(CoopEvent.partyWeek);
      case pb.ServerMsg_Body.raceOpen:
      case pb.ServerMsg_Body.raceRefuse:
      case pb.ServerMsg_Body.raceField:
      case pb.ServerMsg_Body.raceState:
      case pb.ServerMsg_Body.raceHit:
      case pb.ServerMsg_Body.raceEnd:
        if (m.whichBody() == pb.ServerMsg_Body.raceOpen) {
          raceOpen = m.raceOpen.phase == pb.RacePhase.RACE_NONE ? null : m.raceOpen;
        }
        raceIn.add(m);
        if (raceIn.length > 64) raceIn.removeAt(0);
        _emit(CoopEvent.race);
      // notSet and messages of newer protocols this client does not handle yet.
      default:
        break;
    }
  }

  void _refused(pb.RefuseReason r) {
    switch (r) {
      case pb.RefuseReason.REFUSE_UPDATE:
        stop();
        _emit(CoopEvent.update);
      case pb.RefuseReason.REFUSE_BAD_KEY:
        env.identity.fresh();
        _attempt = 0;
      case pb.RefuseReason.REFUSE_RENAME:
        _emit(CoopEvent.renameLimit);
      default:
        break; // FULL, RATE, BAD_HELLO: the server closes, onClose waits as for an outage
    }
  }

  void _upsert(pb.PeerJoin p) {
    final old = peers[p.slot];
    final look = p.hasLook() ? LookIdx(p.look.car, p.look.paint, p.look.wheels, p.look.decal) : const LookIdx(0, 0, 0, 0);
    final name = _name(p.hasName() ? p.name : null);
    if (old != null && hex(old.id) == hex(p.id)) {
      old.name = name;
      old.look = look;
      old.color = p.color;
      old.party = p.party;
      return;
    }
    peers[p.slot] = Peer(p.slot, Uint8List.fromList(p.id), name, look, p.color, p.party, PeerTrack(_interp));
  }

  // ---------- S2

  /// Sends a template signal (to = slot, 0 = everyone around); false when not joined or too soon.
  bool signal(pb.SignalKind kind, int to, pb.Thing? thing, [pb.MatchMode mode = pb.MatchMode.MATCH_VERSUS]) {
    if (state != CoopState.joined || _now - _lastSignal < env.tuning.signalMinMs) return false;
    _lastSignal = _now;
    _send(pb.ClientMsg(signal: pb.Signal(kind: kind, to: to, thing: thing, mode: mode)));
    return true;
  }

  /// ms until the next signal may go (0 = now).
  double get signalWaitMs => math.max(0, env.tuning.signalMinMs - (_now - _lastSignal));

  bool contact(List<int> id, bool on) => _joined(() => pb.ClientMsg(contact: pb.Contact(id: id, on: on)));
  bool contactsGet() => _joined(() => pb.ClientMsg(contactsGet: pb.ContactsGet()));
  bool partyNew() => _joined(() => pb.ClientMsg(partyNew: pb.PartyNew()));

  void partyLeave() {
    partyCode = null;
    partyWeek = null;
    roomParty = Uint8List(0);
    _sentParty = null;
    _joined(() => pb.ClientMsg(partyLeave: pb.PartyLeave()));
  }

  void block(List<int> id, bool on) => _joined(() => pb.ClientMsg(block: pb.Block(id: id, on: on)));

  /// The own district (index + 1, 0 = none); sent only when it changes.
  void where(int district) {
    if (state != CoopState.joined || district == _district) return;
    _district = district;
    _send(pb.ClientMsg(where: pb.Where(district: district)));
  }

  bool _joined(pb.ClientMsg Function() m) {
    if (state != CoopState.joined) return false;
    _send(m());
    return true;
  }

  // ---------- S3

  bool result(int spot, int stars, int score, int ms, int seed) => _joined(
    () => pb.ClientMsg(
      result: pb.Result(spot: spot, stars: stars, score: score, ms: math.max(1, ms), seed: seed & 0xFFFFFFFF),
    ),
  );
  bool boardGet() => _joined(() => pb.ClientMsg(boardGet: pb.BoardGet()));
  bool notePut(pb.NoteKind kind, pb.Thing? thing, double x, double y) => _joined(
    () => pb.ClientMsg(
      notePut: pb.NotePut(kind: kind, thing: thing, xDm: (x * 10).round(), yDm: (y * 10).round()),
    ),
  );
  bool notesGet() => _joined(() => pb.ClientMsg(notesGet: pb.NotesGet()));
  bool noteThank(int note) => _joined(() => pb.ClientMsg(noteThank: pb.NoteThank(note: note)));
  bool noteDel(int note) => _joined(() => pb.ClientMsg(noteDel: pb.NoteDel(note: note)));
  bool tracePart({required int gapDs, required int xDm, required int yDm, required int heading, required int layer, required List<int> d}) =>
      _joined(
        () => pb.ClientMsg(
          tracePart: pb.TracePart(gapDs: gapDs, xDm: xDm, yDm: yDm, heading: heading, layer: layer, d: d),
        ),
      );
  bool tracesGet() => _joined(() => pb.ClientMsg(tracesGet: pb.TracesGet()));
  bool traceClear() => _joined(() => pb.ClientMsg(traceClear: pb.TraceClear()));

  // ---------- S4

  bool matchNew(int to, pb.MatchMode mode, int spot, int level) =>
      _joined(() => pb.ClientMsg(matchNew: pb.MatchNew(to: to, mode: mode, spot: spot, level: level)));
  bool matchReady(int match, int fp) =>
      _joined(() => pb.ClientMsg(matchReady: pb.MatchReady(match: match, fp: fp & 0xFFFFFFFF)));
  bool matchProgress(int match, int step, int score) => _joined(
    () => pb.ClientMsg(matchProgress: pb.MatchProgress(match: match, step: math.max(0, step), score: score)),
  );
  bool matchDone(int match, {required int stars, required int score, required int ms, required bool aborted}) =>
      _joined(
        () => pb.ClientMsg(
          matchDone: pb.MatchDone(match: match, stars: stars, score: score, ms: math.max(0, ms), aborted: aborted),
        ),
      );
  void matchLeave(int m) {
    if (match?.match == m) match = null;
    _joined(() => pb.ClientMsg(matchLeave: pb.MatchLeave(match: m)));
  }

  bool move(int match, int ply, List<int> a, int fp, int next) => _joined(
    () => pb.ClientMsg(move: pb.Move(match: match, ply: ply, a: a, fp: fp & 0xFFFFFFFF, next: next)),
  );
  bool moveAck(int match, int ply, int fp, int next) =>
      _joined(() => pb.ClientMsg(moveAck: pb.MoveAck(match: match, ply: ply, fp: fp & 0xFFFFFFFF, next: next)));

  // ---------- S5

  bool meetShot(int landmark) => _joined(() => pb.ClientMsg(meetShot: pb.MeetShot(landmark: landmark)));

  // ---------- races (protocol 6, specs/coop.md v8 "Závody")

  /// True when races go through the server: joined and the server speaks protocol 6.
  bool get racesOn => state == CoopState.joined && serverProtocol >= 6 && env.tuning.protocol >= 6;

  /// Sends one race message (dropped when races are off).
  bool sendRace(pb.ClientMsg m) {
    if (!racesOn) return false;
    _send(m);
    return true;
  }

  /// Local ms of the last update (the clock of [PeerTrack.latestAt]).
  double get localMs => _now;

  /// Debug and tests: drops the socket as an outage would (reconnect follows).
  void dropForTest() {
    final ws = _ws;
    if (ws == null) return;
    _ws = null;
    try {
      ws.close();
    } catch (_) {}
    _lost();
  }

  Uint8List identityId() => (_me ?? env.identity.get()).id;
  Name get name => (_me ?? env.identity.get()).name;

  /// Server start ms of a match → local wall ms.
  int localWallOf(Int64 serverMs) => serverMs.toInt() - (serverOffset ?? 0);
}

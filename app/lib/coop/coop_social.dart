import 'dart:async';
import 'dart:math' as math;

import 'package:coop_core/coop_core.dart';
import 'package:feed_hub/feed_hub.dart' show NavTarget;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show HapticFeedback, SystemSound, SystemSoundType;
import 'package:game_loop/game_loop.dart' show EconomyAction, EconomyCoop, EconomyState, LoopOutcome;
import 'package:shared_gen/coop_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';

import '../loop/loop_controller.dart';
import '../phone/phone_controller.dart' show PhoneAppId;
import 'coop_controller.dart';
import 'coop_notify.dart';

/// A card over the game (invitation, contact offer, add after a game, S4/S5 notices).
class CoopCard {
  CoopCard({required this.title, this.text = '', required this.actions, this.kind = ''});
  final String title, text, kind;
  final List<({String label, bool primary, VoidCallback onTap})> actions;
}

/// v9 (M28-R5, specs/raceworld.md v3 "Pozvánka na závod"): the race module behind INVITE_RACE with a
/// track (THING_RACE). Without it, or while races do not go through the server, the wheel invites to
/// a landmark as before.
abstract interface class RaceInvite {
  /// Races go through the server (protocol 6): the invitation carries a track.
  bool on();

  /// The track to invite to: the room's open race, else the nearest start; null = none.
  int? pick();

  /// The track's name, or null when the city has no such track.
  String? name(int track);

  /// Sending: announce or join like the announce button; false = not sent (the reason was shown).
  bool send(int track);

  /// Invited and Jedu: join the room's open race on the track, else a quiet navigation to its start.
  bool go(int track);

  /// An invitation card to the track is up: the race offer of that race stays away (one card).
  void shown(int track);
}

/// The race module of this game (set by the game screen next to the races), or null.
RaceInvite? coopRaceInvite;

/// An accepted invitation (the inviter on ACCEPT, the invited on Jedu), S4 builds on it.
class Accepted {
  Accepted(this.peer, this.kind, this.thing, this.mode, {required this.inviter});
  final Peer peer;
  final pb.SignalKind kind;
  final ThingRef thing;
  final pb.MatchMode mode;
  final bool inviter;
}

/// Spolu S2 in client F (specs/coop.md v4 "Signály, parta a kontakty v klientovi"): horn and signal
/// wheel, bubbles and invitation cards, peer card (signal to one, mute, block, add to contacts),
/// crew with link and QR, the Contacts app, high five, convoy, the first game together, People
/// stamps, the feed card and the counts of Trips. Port of web/src/coop/socialUi.ts; the widgets
/// are in coop_social_ui.dart.
class CoopSocial extends CoopModule with ChangeNotifier {
  CoopSocial(this.coop, this.loop) {
    final city = coop.game.city;
    districtCentres = [for (final d in city.districts) ringCentre([for (final v in d.ring) v.toDouble()])];
    client.listeners.add(_event);
    // Spolu money caps of today live next to the identity (specs/economy.md v2).
    final b = loop.book;
    b.eco = EconomyState(
      cash: b.eco.cash,
      earned: b.eco.earned,
      paid: b.eco.paid,
      last: b.eco.last,
      coop: EconomyCoop.read(lists.readEco()),
      race: b.eco.race,
    );
    loop.outcome.addListener(_outcome);
    coop.horn = (now) => now < _hornUntil;
    coop.honking = (slot, now) {
      final p = client.peers[slot];
      return p != null && now - p.hornAt < 1500;
    };
    coop.bubble = (slot, now) {
      final b = _bubbles[slot];
      return b != null && b.until >= now ? b.text : null;
    };
  }

  final CoopController coop;
  final LoopController loop;
  late final List<Pt> districtCentres;
  CoopClient get client => coop.client!;
  DeviceLists get lists => coop.lists;
  TuningCoop get ct => coop.ct;
  String t(MessageKey k, [Map<String, Object> a = const {}]) => coop.t(k, a);
  double _now = 0;

  /// The open wheel: null closed, 0 = to everyone, a slot = to one person.
  final wheel = ValueNotifier<int?>(null);

  /// The open peer card (slot) or null.
  final peerSheet = ValueNotifier<int?>(null);

  /// The card shown now (one at a time).
  final card = ValueNotifier<CoopCard?>(null);
  Timer? _cardTimer;

  /// S3: more wheel groups to everyone (signs); S4: accepted invitations; S5: crew rows.
  final List<void Function()> onHonk = [];
  final List<void Function(Accepted a)> onAccept = [];

  pb.MatchMode inviteMode = pb.MatchMode.MATCH_VERSUS;
  final Set<String> _sentTo = {}, _gotFrom = {}, _played = {}, _offeredBy = {};
  ({ThingRef thing, double at, pb.SignalKind kind, pb.MatchMode mode})? _lastInvite;
  double _lastGameEnd = double.negativeInfinity;
  final Map<int, ({String text, double until})> _bubbles = {};
  final Map<int, double> _heard = {};
  double _hornUntil = double.negativeInfinity;
  double _whereS = 0;
  bool _viaLink = false;
  bool _contactsAsked = false;
  Set<String> _known = {};
  late final Encounters _enc = Encounters(coop.ct);
  final Map<String, Peer> _duoWith = {};

  // ---------- the game data an invitation points at (pack order = coop lists)
  ThingWorld world() {
    final city = coop.game.city, car = coop.game.drive.car;
    final d = city.districtAt(car.x, car.y);
    final own = d == null ? -1 : city.districts.indexWhere((x) => x.name == d);
    return ThingWorld(
      spots: [for (final s in city.spots.items) SpotPt(s.x / 10, s.y / 10, minigame: s.minigame, kind: s.kind)],
      landmarks: [for (final l in city.landmarks.items) Pt(l.x / 10, l.y / 10)],
      districts: districtCentres,
      meet: meetIndex?.call(),
      ownDistrict: own >= 0 ? own : null,
    );
  }

  /// S5: the landmark index of the meetup running or near, else null.
  int? Function()? meetIndex;

  bool validThing(ThingRef? th) {
    if (th == null) return false;
    final city = coop.game.city;
    return switch (th.kind) {
      pb.ThingKind.THING_SPOT => th.index < city.spots.items.length,
      pb.ThingKind.THING_LANDMARK => th.index < city.landmarks.items.length,
      pb.ThingKind.THING_DISTRICT => th.index < city.districts.length,
      pb.ThingKind.THING_RACE => coopRaceInvite?.name(th.index) != null,
      _ => false,
    };
  }

  String thingName(ThingRef th) {
    final city = coop.game.city;
    return switch (th.kind) {
      pb.ThingKind.THING_SPOT => th.index < city.spots.items.length ? city.spots.items[th.index].name : '',
      pb.ThingKind.THING_LANDMARK => th.index < city.landmarks.items.length ? city.landmarks.items[th.index].name : '',
      pb.ThingKind.THING_RACE => coopRaceInvite?.name(th.index) ?? '',
      _ => th.index < city.districts.length ? city.districts[th.index].name : '',
    };
  }

  String sigText(pb.SignalKind k, ThingRef? th) {
    final city = coop.game.city;
    final spot = th != null && th.kind == pb.ThingKind.THING_SPOT && th.index < city.spots.items.length
        ? city.spots.items[th.index]
        : null;
    if (th != null && th.kind == pb.ThingKind.THING_RACE) {
      return t(MessageKey.coopSigInviteRaceTrack, {'track': thingName(th)});
    }
    final place = th == null ? '…' : thingName(th);
    final mg = spot == null || spot.minigame.isEmpty ? null : messageKey('mg_${spot.minigame}');
    final game = mg == null ? '…' : t(mg);
    return t(signalKey(k), {'game': game, 'place': place, 'landmark': place, 'district': place});
  }

  MessageKey modeKey(pb.MatchMode m) => switch (m) {
    pb.MatchMode.MATCH_TEAM => MessageKey.values.firstWhere((k) => k.key == 'coopMode_team'),
    pb.MatchMode.MATCH_TABLE => MessageKey.values.firstWhere((k) => k.key == 'coopMode_table'),
    _ => MessageKey.values.firstWhere((k) => k.key == 'coopMode_versus'),
  };

  bool tableAt(ThingRef? th) {
    if (th == null || th.kind != pb.ThingKind.THING_SPOT) return false;
    final items = coop.game.city.spots.items;
    return th.index < items.length && ct.tableGames.contains(items[th.index].minigame);
  }

  // ---------- navigation to a thing or a point
  bool navPoint(String id, String name, double x, double y) {
    final hit = coop.game.city.graph.nearest(x, y, maxDist: coop.tuning.nav.searchM * 10, where: (e) => e.kept);
    if (hit == null) {
      coop.phone.showToast(MessageKey.noRoute);
      return false;
    }
    return coop.phone.navigateTo(
      NavTarget(id: id, name: name, edge: hit.edge.index, parkX: (hit.x * 10).round(), parkY: (hit.y * 10).round()),
      silent: true,
    );
  }

  bool goThing(ThingRef th) {
    final city = coop.game.city;
    switch (th.kind) {
      case pb.ThingKind.THING_RACE:
        return coopRaceInvite?.go(th.index) ?? false;
      case pb.ThingKind.THING_SPOT:
        if (th.index >= city.spots.items.length) return false;
        final s = city.spots.items[th.index];
        return s.minigame.isNotEmpty
            ? coop.phone.acceptSpot(s.id, coop.tuning.feed.difficultyBase)
            : coop.phone.navigate(s.id);
      case pb.ThingKind.THING_LANDMARK:
        if (th.index >= city.landmarks.items.length) return false;
        final l = city.landmarks.items[th.index];
        return navPoint('coop:lm:${l.id}', l.name, l.x / 10, l.y / 10);
      default:
        if (th.index >= districtCentres.length) return false;
        final c = districtCentres[th.index];
        return navPoint('coop:district:${th.index}', city.districts[th.index].name, c.x, c.y);
    }
  }

  bool goSpot(int index) => goThing(ThingRef(pb.ThingKind.THING_SPOT, index));
  bool goLandmark(int index) => goThing(ThingRef(pb.ThingKind.THING_LANDMARK, index));

  // ---------- who is around
  ({double x, double y})? peerPos(Peer p) => coop.where(p, _now);

  double peerDist(Peer p) {
    final q = peerPos(p), car = coop.game.drive.car;
    return q == null ? double.infinity : math.sqrt(math.pow(q.x - car.x, 2) + math.pow(q.y - car.y, 2));
  }

  List<Peer> visiblePeers() => [
    for (final p in client.peers.values)
      if (!lists.isBlocked(p.idHex)) p,
  ];

  // ---------- cards
  void showCard(CoopCard c, double seconds) {
    _cardTimer?.cancel();
    card.value = c;
    if (seconds > 0) {
      _cardTimer = Timer(Duration(milliseconds: (seconds * 1000).round()), () {
        if (identical(card.value, c)) card.value = null;
      });
    }
  }

  void closeCard(CoopCard c) {
    if (identical(card.value, c)) card.value = null;
  }

  // ---------- signals
  /// The thing of a wheel button (invitations), null = none in range.
  ThingRef? thingFor(pb.SignalKind k) {
    if (!isInvite(k)) return null;
    // v9: a track for INVITE_RACE when races go through the server
    final ri = coopRaceInvite;
    if (k == pb.SignalKind.SIGNAL_INVITE_RACE && ri != null && ri.on()) {
      final i = ri.pick();
      return i == null ? null : ThingRef(pb.ThingKind.THING_RACE, i);
    }
    final car = coop.game.drive.car;
    return pickThing(k, world(), car.x, car.y, ct.inviteRangeM);
  }

  void openWheel(int to) {
    if (inviteMode == pb.MatchMode.MATCH_TABLE && !tableAt(thingFor(pb.SignalKind.SIGNAL_INVITE_GAME))) {
      inviteMode = pb.MatchMode.MATCH_VERSUS;
    }
    peerSheet.value = null;
    wheel.value = to;
  }

  bool get afterGame => _now - _lastGameEnd < ct.afterGameS * 1000;

  void send(pb.SignalKind k, int to, ThingRef? th) {
    final around = visiblePeers().where((p) => peerDist(p) <= ct.aoiM).toList();
    if (to == 0 && around.isEmpty) {
      coop.showToast(t(MessageKey.coopWheelNobody));
      return;
    }
    final mode = k == pb.SignalKind.SIGNAL_INVITE_GAME && (inviteMode != pb.MatchMode.MATCH_TABLE || tableAt(th))
        ? inviteMode
        : pb.MatchMode.MATCH_VERSUS;
    final thing = th == null ? null : pb.Thing(kind: th.kind, index: th.index);
    if (client.state == CoopState.joined && client.signalWaitMs > 0) {
      coop.showToast(t(MessageKey.coopSignalWait));
      return;
    }
    // v9: a track invitation announces (or joins) the race first, like the announce button.
    if (th != null && th.kind == pb.ThingKind.THING_RACE && !(coopRaceInvite?.send(th.index) ?? false)) {
      wheel.value = null;
      return;
    }
    if (!client.signal(k, to, thing, mode)) {
      coop.showToast(t(client.state == CoopState.joined ? MessageKey.coopSignalWait : MessageKey.coopOffline));
      return;
    }
    final target = to != 0 ? client.peers[to] : null;
    for (final p in target != null ? [target] : around) {
      _sentTo.add(p.idHex);
    }
    if (isInvite(k) && th != null) _lastInvite = (thing: th, at: _now, kind: k, mode: mode);
    final text = sigText(k, th);
    coop.showToast(
      t(MessageKey.coopSignalSent, {
        'text': k == pb.SignalKind.SIGNAL_INVITE_GAME
            ? t(MessageKey.coopInviteMode, {'text': text, 'mode': t(modeKey(mode))})
            : text,
      }),
    );
    wheel.value = null;
  }

  void _showInvite(Peer p, pb.SignalKind kind, ThingRef th, String text0, pb.MatchMode mode) {
    final name = coop.nameOf(p.name);
    final text = kind == pb.SignalKind.SIGNAL_INVITE_GAME
        ? t(MessageKey.coopInviteMode, {'text': text0, 'mode': t(modeKey(mode))})
        : text0;
    late final CoopCard c;
    c = CoopCard(
      kind: 'invite',
      title: t(MessageKey.coopInviteFrom, {'name': name}),
      text: text,
      actions: [
        (
          label: t(MessageKey.coopGo),
          primary: true,
          onTap: () {
            client.signal(pb.SignalKind.SIGNAL_ACCEPT, p.slot, null);
            _played.add(p.idHex);
            goThing(th);
            for (final f in [...onAccept]) {
              f(Accepted(p, kind, th, mode, inviter: false));
            }
            closeCard(c);
          },
        ),
        (
          label: t(MessageKey.coopNotNow),
          primary: false,
          onTap: () {
            client.signal(pb.SignalKind.SIGNAL_DECLINE, p.slot, null);
            closeCard(c);
          },
        ),
      ],
    );
    showCard(c, ct.inviteShowS);
    unawaited(coopNotify(coop.store, background: coop.background, kind: 'invite', title: c.title, body: c.text));
  }

  void _onSignals() {
    final list = [...client.inbox];
    client.inbox.clear();
    for (final s in list) {
      final p = client.peers[s.from];
      if (p == null) continue;
      final key = p.idHex, name = coop.nameOf(p.name);
      if (lists.isMuted(key) || lists.isBlocked(key)) continue;
      _gotFrom.add(key);
      if (s.kind == pb.SignalKind.SIGNAL_ACCEPT) {
        _played.add(key);
        final li = _lastInvite;
        if (li != null && _now - li.at < ct.inviteShowS * 3000) {
          // A track invitation: the inviter is in the race already (no navigation).
          if (li.thing.kind != pb.ThingKind.THING_RACE) goThing(li.thing);
          coop.showToast(t(MessageKey.coopInviteGoing, {'name': name, 'place': thingName(li.thing)}));
          for (final f in [...onAccept]) {
            f(Accepted(p, li.kind, li.thing, li.mode, inviter: true));
          }
        } else {
          coop.showToast(t(MessageKey.coopSignalFrom, {'name': name, 'text': t(signalKey(pb.SignalKind.SIGNAL_ACCEPT))}));
        }
        continue;
      }
      if (s.kind == pb.SignalKind.SIGNAL_DECLINE) {
        coop.showToast(t(MessageKey.coopInviteDeclined, {'name': name}));
        continue;
      }
      final th0 = s.thing == null ? null : ThingRef(s.thing!.kind, s.thing!.index);
      final th = validThing(th0) ? th0 : null;
      final text = sigText(s.kind, th);
      if (isInvite(s.kind)) {
        if (th != null && th.kind == pb.ThingKind.THING_RACE) coopRaceInvite?.shown(th.index);
        if (th != null) _showInvite(p, s.kind, th, text, s.mode);
        continue;
      }
      _bubbles[s.from] = (text: text, until: _now + ct.signalShowS * 1000);
      if (!coop.tagRects.containsKey(s.from)) {
        coop.showToast(t(MessageKey.coopSignalFrom, {'name': name, 'text': text}));
      }
    }
  }

  // ---------- contacts
  bool isContact(String key) => client.contacts?.any((c) => !c.pending && hex(c.id) == key) ?? false;
  bool eligible(String key) =>
      (_gotFrom.contains(key) && _sentTo.contains(key)) || _played.contains(key) || _offeredBy.contains(key);
  void playedWith(String key) => _played.add(key);

  void _onContacts() {
    final mutual = {
      for (final c in client.contacts ?? const <pb.ContactInfo>[])
        if (!c.pending) hex(c.id),
    };
    for (final c in client.contacts ?? const <pb.ContactInfo>[]) {
      final k = hex(c.id);
      if (!c.pending && !_known.contains(k) && _contactsAsked) {
        coop.showToast(t(MessageKey.coopContactAdded, {'name': coop.nameOf(Name(c.name.adj, c.name.noun, c.name.num))}));
      }
    }
    _known = mutual;
    _contactsAsked = true;
    notifyListeners();
  }

  void addContact(Uint8List id, Name name) {
    coop.showToast(
      client.contact(id, true) ? t(MessageKey.coopContactAsked, {'name': coop.nameOf(name)}) : t(MessageKey.coopOffline),
    );
  }

  void _onOffers() {
    final list = [...client.offers];
    client.offers.clear();
    for (final o in list) {
      final p = client.peers[o.from];
      final key = hex(o.id);
      if (p == null || lists.isBlocked(key) || lists.isMuted(key)) continue;
      _offeredBy.add(key);
      late final CoopCard c;
      c = CoopCard(
        kind: 'offer',
        title: t(MessageKey.coopContactOffer, {'name': coop.nameOf(p.name)}),
        actions: [
          (
            label: t(MessageKey.coopContactAccept),
            primary: true,
            onTap: () {
              client.contact(o.id, true);
              closeCard(c);
            },
          ),
          (label: t(MessageKey.coopNotNow), primary: false, onTap: () => closeCard(c)),
        ],
      );
      showCard(c, ct.inviteShowS);
    }
  }

  // ---------- peer card actions
  void mute(Peer p) {
    final m = lists.isMuted(p.idHex);
    lists.setMuted(p.idHex, p.name, !m);
    if (!m) coop.showToast(t(MessageKey.coopMuted, {'name': coop.nameOf(p.name)}));
    peerSheet.value = null;
  }

  void block(Peer p) {
    lists.setBlocked(p.idHex, p.name, true);
    client.block(p.id, true);
    _bubbles.remove(p.slot);
    coop.showToast(t(MessageKey.coopBlocked, {'name': coop.nameOf(p.name)}));
    peerSheet.value = null;
    notifyListeners();
  }

  void unblock(PersonRef b) {
    lists.setBlocked(b.id, b.name, false);
    final id = unhex(b.id);
    if (id != null) client.block(id, false);
    notifyListeners();
  }

  // ---------- horn
  void honk() {
    _hornUntil = _now + ct.hornS * 1000;
    _sound();
    for (final f in [...onHonk]) {
      f();
    }
  }

  void _sound() {
    // No audio engine in client F yet: the system click and a haptic tap stand in for the honk.
    try {
      SystemSound.play(SystemSoundType.click);
      HapticFeedback.lightImpact();
    } catch (_) {}
  }

  // ---------- crew
  /// A crew code from an invitation link (?party= or /m/<code>, S6 deep links).
  bool joinParty(String code) {
    final b = partyBytes(code, ct.partyCodeBytes);
    if (b == null) return false;
    lists.setParty(b);
    _viaLink = true;
    // Rejoin the room with the code (a new connection sends it in Join).
    client.dropForTest();
    client.retryNow();
    notifyListeners();
    return true;
  }

  Uint8List? get crew => client.roomParty.isNotEmpty ? client.roomParty : lists.party();

  void partyNew() {
    if (!client.partyNew()) coop.showToast(t(MessageKey.coopOffline));
  }

  void partyLeave() {
    client.partyLeave();
    lists.setParty(null);
    notifyListeners();
  }

  void _event(CoopEvent e) {
    switch (e) {
      case CoopEvent.signal:
        _onSignals();
      case CoopEvent.offer:
        _onOffers();
      case CoopEvent.contacts:
        _onContacts();
      case CoopEvent.partyCode:
        lists.setParty(client.partyCode);
        notifyListeners();
      case CoopEvent.room:
        if (_viaLink && client.roomParty.isNotEmpty) coop.showToast(t(MessageKey.coopPartyJoined));
        _viaLink = false;
        client.contactsGet();
        notifyListeners();
      case CoopEvent.partyBad:
        lists.setParty(null);
        _viaLink = false;
        coop.showToast(t(MessageKey.coopPartyBad));
        notifyListeners();
      default:
        break;
    }
  }

  // ---------- rewards (economy.md v2–v5)
  int _day() => (client.nowS() / 86400).floor();

  int pay(String kind, String peer, {int? cars}) {
    final last = loop.book.pay(EconomyAction.coop(kind: kind, peer: peer, day: _day(), cars: cars));
    lists.writeEco(loop.book.eco.coop.toJson());
    unawaited(loop.save());
    return last.amount;
  }

  void _payToast(String kind, Peer p) {
    final amount = pay(kind, p.idHex);
    if (amount <= 0) return;
    final k = switch (kind) {
      'highfive' => MessageKey.coopHighFive,
      'convoy' => MessageKey.coopConvoy,
      _ => MessageKey.coopDuo,
    };
    coop.showToast(t(k, {'name': coop.nameOf(p.name), 'amount': amount}));
  }

  LoopOutcome? _lastOutcome;

  /// Hooks after a loop result (S4 match results).
  final List<void Function(LoopOutcome o)> onOutcome = [];

  void _outcome() {
    final o = loop.outcome.value;
    if (o == null || identical(o, _lastOutcome)) return;
    _lastOutcome = o;
    _lastGameEnd = _now;
    for (final f in [...onOutcome]) {
      f(o);
    }
    final first = _duoWith.values.firstOrNull;
    if (first != null && !o.aborted) {
      for (final p in _duoWith.values) {
        _played.add(p.idHex);
      }
      _payToast('duo', first);
      if (!isContact(first.idHex)) {
        late final CoopCard c;
        c = CoopCard(
          title: coop.nameOf(first.name),
          actions: [
            (
              label: t(MessageKey.coopAddContact),
              primary: true,
              onTap: () {
                addContact(first.id, first.name);
                closeCard(c);
              },
            ),
            (label: t(MessageKey.coopNotNow), primary: false, onTap: () => closeCard(c)),
          ],
        );
        showCard(c, ct.inviteShowS);
      }
    }
    _duoWith.clear();
  }

  @override
  void update(double nowMs, double dt) {
    _now = nowMs;
    _bubbles.removeWhere((_, b) => b.until < nowMs);
    if (client.state != CoopState.joined) return;
    final game = coop.game, car = game.drive.car, city = game.city;
    if ((_whereS -= dt) <= 0) {
      _whereS = 1;
      final d = city.districtAt(car.x, car.y);
      final i = d == null ? -1 : city.districts.indexWhere((x) => x.name == d);
      client.where(i + 1);
    }
    final day = _day();
    final peers = visiblePeers();
    for (final p in peers) {
      final d = peerDist(p);
      if (p.hornAt > (_heard[p.slot] ?? double.negativeInfinity)) {
        _heard[p.slot] = p.hornAt;
        if (d <= ct.hornHearM) _sound();
      }
      if (p.track.visible && d <= ct.meetM && lists.meet(p.idHex, p.name, day)) {
        coop.showToast(t(MessageKey.coopPeopleStamp, {'name': coop.nameOf(p.name)}));
      }
    }
    final playing = coop.playing();
    if (playing != null) {
      final idx = MinigameId.values.indexOf(playing);
      for (final p in peers) {
        if (p.status == pb.Status.STATUS_MINIGAME && p.minigame == idx && peerDist(p) <= ct.duoRangeM) {
          _duoWith[p.idHex] = p;
        }
      }
      return;
    }
    if (game.worldPaused) return;
    final own = Mover(car.x, car.y, math.cos(car.heading) * car.forwardSpeed, math.sin(car.heading) * car.forwardSpeed, car.layer);
    final movers = <Mover>[];
    final byKey = <String, Peer>{};
    for (final p in peers) {
      final tr = p.track;
      if (!tr.visible || p.status == pb.Status.STATUS_PHONE || p.status == pb.Status.STATUS_MINIGAME) continue;
      movers.add(Mover(tr.x, tr.y, math.cos(tr.heading) * tr.speed, math.sin(tr.heading) * tr.speed, tr.layer, p.idHex));
      byKey[p.idHex] = p;
    }
    for (final ev in _enc.update(nowMs / 1000, dt, own, movers)) {
      final p = byKey[ev.key];
      if (p != null) _payToast(ev.kind, p);
    }
  }

  /// The nearest visible peer for the feed card, or null.
  ({Peer p, double d})? nearest() {
    if (client.state != CoopState.joined) return null;
    Peer? best;
    var bd = ct.feedPeopleM;
    for (final p in visiblePeers()) {
      final d = peerDist(p);
      if (d <= bd) {
        bd = d;
        best = p;
      }
    }
    return best == null ? null : (p: best, d: bd);
  }

  void followPeer(Peer p) {
    final q = peerPos(p);
    if (q != null && navPoint('coop:peer', coop.nameOf(p.name), q.x, q.y)) coop.phone.close();
  }

  /// "Jedu za ním" from Contacts: same city = silent navigation; another = Trips.
  void followContact(pb.ContactInfo c) {
    final name = coop.nameOf(Name(c.name.adj, c.name.noun, c.name.num));
    final here = CityId.values.indexWhere((x) => x.id == coop.game.city.id);
    if (c.city == here) {
      if (navPoint('coop:peer', name, c.xDm / 10, c.yDm / 10)) coop.phone.close();
    } else {
      final cityName = c.city < CityId.values.length ? CityId.values[c.city].name : '';
      coop.showToast(t(MessageKey.coopFollowCity, {'city': cityName}));
      coop.phone.launch(PhoneAppId.travel);
    }
  }

  @override
  void dispose() {
    _cardTimer?.cancel();
    loop.outcome.removeListener(_outcome);
    wheel.dispose();
    peerSheet.dispose();
    card.dispose();
    super.dispose();
  }
}

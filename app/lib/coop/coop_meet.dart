import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:coop_core/coop_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_gen/shared_gen.dart';

import '../phone/phone_controller.dart' show PhoneAppId;
import '../phone/phone_sheet.dart' show phoneText;
import 'coop_controller.dart';
import 'coop_layer.dart';
import 'coop_paint.dart';
import 'coop_social.dart';

/// Spolu S5 in client F (specs/coop.md v7 "Srazy"): the meetup of every hour (notice card with Jedu,
/// HUD pill, edge arrow and map point, Trips line), the group photo for everyone at once (MeetShot →
/// MeetShotGo, the cars in view, a postcard in the Passport, economy v5), the crew week (PartyWeek,
/// Settings line, the week postcard). Port of web/src/coop/meetUi.ts and meet.ts.
class CoopMeet extends CoopModule with ChangeNotifier {
  CoopMeet(this.coop, this.social) {
    final items = coop.game.city.landmarks.items;
    for (var i = 0; i < items.length; i++) {
      if (items[i].hero) heroes.add(i);
    }
    _load();
    client.listeners.add(_event);
    social.meetIndex = () {
      final m = meet;
      return m != null && m.phase != 'off' ? m.index : null;
    };
    coop.phone.mapPoints.add(_mapPoints);
    coop.phone.mapLabels.add(_mapLabels);
  }

  final CoopController coop;
  final CoopSocial social;
  CoopClient get client => coop.client!;
  TuningCoop get ct => coop.ct;
  String t(MessageKey k, [Map<String, Object> a = const {}]) => coop.t(k, a);

  /// Landmark indices (landmarks.yaml order) of the hero landmarks: the meetup candidates.
  final List<int> heroes = [];

  /// The meetup now: phase, hour, landmark index (full list), start (unix s).
  ({String phase, int hour, int index, int startS})? meet;
  int _noticeHour = -1;
  final shotIn = ValueNotifier<({String name, double at})?>(null);
  final photoButton = ValueNotifier<bool>(false);
  final List<Map<String, Object?>> cards = [];
  List<int> _paid = [];
  List<String> _weeks = [];

  double _tick = 0;

  String _lmName(int i) {
    final l = coop.game.city.landmarks.items[i];
    final k = messageKey('lm_${l.id}_title');
    return k == null ? (l.name.isNotEmpty ? l.name : l.id.replaceAll('_', ' ')) : t(k);
  }

  ({double x, double y}) _lmPos(int i) {
    final l = coop.game.city.landmarks.items[i];
    return (x: l.x / 10, y: l.y / 10);
  }

  void _load() {
    final c = readJson(coop.store, cardsKey);
    if (c is List) {
      for (final x in c) {
        if (x is Map<String, Object?> && (x['kind'] == 'meet' || x['kind'] == 'week')) cards.add(x);
      }
    }
    final m = readJson(coop.store, 'metropole:coopMeet');
    if (m is Map) {
      _paid = [for (final x in (m['paid'] as List? ?? const [])) if (x is int) x];
      _weeks = [for (final x in (m['weeks'] as List? ?? const [])) if (x is String) x];
    }
  }

  void _saveMeet() => writeJson(coop.store, 'metropole:coopMeet', {'paid': _paid, 'weeks': _weeks});

  void _addCard(Map<String, Object?> c) {
    cards.insert(0, c);
    var photos = 0;
    cards.removeWhere((x) => x['kind'] == 'meet' && ++photos > ct.meetPhotosMax);
    writeJson(coop.store, cardsKey, cards);
    notifyListeners();
  }

  @override
  void update(double nowMs, double dt) {

    if ((_tick -= dt) > 0 && shotIn.value == null) return;
    _tick = 0.25;
    if (heroes.isEmpty) return;
    final s = client.nowS();
    final m = meetAt(coop.game.city.id, s, heroes.length, ct.meetMin, ct.meetNoticeMin);
    meet = (phase: m.phase, hour: m.hour, index: heroes[m.pick], startS: m.startS);
    // Notice once per meetup hour; it waits while a minigame or a match runs.
    if (m.phase != 'off' && m.hour != _noticeHour && coop.playing() == null && client.state == CoopState.joined) {
      _noticeHour = m.hour;
      _notice(m.phase, m.startS, s, heroes[m.pick]);
    }
    // The group photo button: the meetup on, slow near the landmark, a peer near too.
    final car = coop.game.drive.car;
    var show = false;
    if (m.phase == 'on' && coop.playing() == null) {
      final p = _lmPos(heroes[m.pick]);
      final near = math.sqrt(math.pow(car.x - p.x, 2) + math.pow(car.y - p.y, 2)) <= ct.meetPhotoM;
      final slow = car.speed.abs() < ct.meetPhotoSpeedMps;
      final peer = coop.shown.any(
        (q) => q.track.visible && math.sqrt(math.pow(q.track.x - p.x, 2) + math.pow(q.track.y - p.y, 2)) <= ct.meetPhotoM,
      );
      show = near && slow && peer;
    }
    if (photoButton.value != show) photoButton.value = show;
    final shot = shotIn.value;
    if (shot != null && nowMs >= shot.at) _take(shot.name);
  }

  void _notice(String phase, int startS, int nowS, int index) {
    final name = _lmName(index);
    final title = phase == 'soon'
        ? t(MessageKey.coopMeetSoon, {'minutes': math.max(1, ((startS - nowS) / 60).ceil()), 'landmark': name})
        : t(MessageKey.coopMeetNow, {'landmark': name});
    late final CoopCard c;
    c = CoopCard(
      kind: 'meet',
      title: title,
      actions: [
        (
          label: t(MessageKey.coopGo),
          primary: true,
          onTap: () {
            social.goLandmark(index);
            social.closeCard(c);
          },
        ),
        (label: t(MessageKey.coopNotNow), primary: false, onTap: () => social.closeCard(c)),
      ],
    );
    social.showCard(c, ct.inviteShowS * 2);
    // Another city with more people at its meetup: offer Trips.
    unawaited(
      coop.refreshCities(force: true).then((j) {
        final list = j?['cities'];
        if (list is! List || !identical(social.card.value, c)) return;
        final here = client.peers.length + 1;
        for (final x in list) {
          if (x is! Map || x['id'] == coop.game.city.id) continue;
          final n = x['online'] as int? ?? 0, ph = x['meetPhase'] as String? ?? 'off';
          if (n > here && (ph == 'soon' || ph == 'on')) {
            final id = CityId.values.where((cc) => cc.id == x['id']).firstOrNull;
            c.actions.add((
              label: t(MessageKey.coopMeetElsewhere, {'city': id?.name ?? '${x['id']}', 'count': n}),
              primary: false,
              onTap: () {
                social.closeCard(c);
                coop.phone.open(PhoneAppId.travel);
              },
            ));
            social.card.value = null;
            social.card.value = c;
            break;
          }
        }
      }),
    );
  }

  /// The pill text, or null outside the meetup time.
  String? pill() {
    final m = meet;
    if (m == null || m.phase == 'off') return null;
    final s = client.nowS();
    final when = m.phase == 'soon'
        ? t(MessageKey.coopMeetIn, {'minutes': math.max(1, ((m.startS - s) / 60).ceil())})
        : t(MessageKey.coopMeetLeft, {'minutes': math.max(1, ((m.startS + ct.meetMin * 60 - s) / 60).ceil())});
    final p = _lmPos(m.index), car = coop.game.drive.car;
    final d = math.sqrt(math.pow(p.x - car.x, 2) + math.pow(p.y - car.y, 2));
    return t(MessageKey.coopMeetPill, {'landmark': _lmName(m.index), 'when': when, 'meters': (d / 10).round() * 10});
  }

  void goMeet() {
    final m = meet;
    if (m != null) social.goLandmark(m.index);
  }

  /// "Skupinová fotka": asks the server to call everyone near for the shot.
  void pressPhoto() {
    final m = meet;
    if (m == null || !client.meetShot(m.index)) coop.showToast(t(MessageKey.coopOffline));
  }

  void _event(CoopEvent e) {
    if (e == CoopEvent.meetShot) {
      final l = [...client.meetShots];
      client.meetShots.clear();
      for (final g in l) {
        final m = meet;
        if (m == null || g.landmark != m.index || shotIn.value != null || coop.playing() != null) continue;
        final p = _lmPos(g.landmark), car = coop.game.drive.car;
        if (math.sqrt(math.pow(car.x - p.x, 2) + math.pow(car.y - p.y, 2)) > ct.meetPhotoM * 1.5) continue;
        final who = g.from == client.slot ? coop.nameOf(client.name) : coop.nameOf(client.peers[g.from]?.name ?? const Name(0, 0, 1));
        shotIn.value = (name: who, at: coop.nowMs + (g.atMs - client.serverNowMs()));
      }
    }
    if (e == CoopEvent.partyWeek) {
      final w = client.partyWeek;
      final crew = social.crew;
      if (w != null && crew != null && w.dm >= w.goalDm) {
        final k = '${hex(crew)}:${w.week}';
        if (!_weeks.contains(k)) {
          _weeks = [..._weeks.skip(math.max(0, _weeks.length - 51)), k];
          _saveMeet();
          final km = (w.dm / 1000).floor() / 10;
          _addCard({'kind': 'week', 't': client.nowS(), 'week': w.week, 'km': km});
          coop.showToast(t(MessageKey.coopPartyWeekDone, {'km': km.toStringAsFixed(1)}));
        }
      }
      social.notifyListeners();
    }
  }

  /// The shot: cars = own + peers drawn on screen; a postcard from 2 cars on (economy v5 once per hour).
  void _take(String name) {
    shotIn.value = null;
    final m = meet;
    if (m == null) return;
    final size = coop.game.viewSize;
    var cars = 1;
    for (final g in coop.ghosts) {
      if (!g.ring) continue;
      final q = coop.game.camera.toScreen(g.x, g.y, size, coop.tuning);
      if (q.dx >= 0 && q.dy >= 0 && q.dx <= size.width && q.dy <= size.height) cars++;
    }
    if (cars < 2) {
      coop.showToast(t(MessageKey.coopMeetPhotoAlone));
      return;
    }
    final l = coop.game.city.landmarks.items[m.index];
    // The image of the screen stays out in client F for now (the record keeps the date and cars).
    _addCard({'kind': 'meet', 't': client.nowS(), 'city': coop.game.city.id, 'landmark': l.id, 'cars': cars, 'img': null});
    var amount = 0;
    if (!_paid.contains(m.hour)) {
      _paid = [..._paid.skip(math.max(0, _paid.length - 23)), m.hour];
      _saveMeet();
      amount = social.pay('meet', 'meet:${m.hour}', cars: cars);
    }
    coop.showToast(
      amount > 0
          ? t(MessageKey.coopMeetPhotoSavedPaid, {'cars': cars, 'amount': amount})
          : t(MessageKey.coopMeetPhotoSaved, {'cars': cars}),
    );
  }

  /// Edge arrow to the meetup landmark (color.coop.meet) while it is off screen.
  @override
  void paintScreen(ui.Canvas c, ui.Size size) {
    final m = meet;
    if (m == null || m.phase == 'off') return;
    final p = _lmPos(m.index), cam = coop.game.camera, car = coop.game.drive.car;
    final q = cam.toScreen(p.x, p.y, size, coop.tuning);
    if (q.dx >= 0 && q.dy >= 0 && q.dx <= size.width && q.dy <= size.height) return;
    final a = cam.screenAngle(math.atan2(p.y - car.y, p.x - car.x));
    final e = edgePoint(
      size.width * coop.tuning.carAnchor.x,
      size.height * coop.tuning.carAnchor.y,
      a,
      size.width,
      size.height,
      ct.arrowMarginPx.toDouble(),
    );
    paintArrow(c, e.dx, e.dy, a, ct.arrowPx.toDouble(), Tokens.colorCoopMeet);
  }

  List<({double x, double y, int color})> _mapPoints() {
    final m = meet;
    if (m == null || m.phase == 'off') return const [];
    final p = _lmPos(m.index);
    return [(x: p.x, y: p.y, color: Tokens.colorCoopMeet)];
  }

  String _clock(int s) {
    final d = DateTime.fromMillisecondsSinceEpoch(s * 1000);
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  List<({double x, double y, String label})> _mapLabels() {
    final m = meet;
    if (m == null || m.phase == 'off') return const [];
    final p = _lmPos(m.index);
    return [(x: p.x, y: p.y, label: t(MessageKey.coopMeetMap, {'time': _clock(m.startS)}))];
  }

  /// Trips line: the meetup of another city from /v1/cities.
  String? travelLine(BuildContext context, CityId c) {
    final list = coop.cities?['cities'];
    if (list is! List) return null;
    for (final x in list) {
      if (x is Map && x['id'] == c.id && x['meet'] is String) {
        return phoneText(context, MessageKey.coopMeetIntro, {
          'time': _clock((x['meetStartS'] as int?) ?? 0),
          'landmark': (x['meet'] as String).replaceAll('_', ' '),
        });
      }
    }
    return null;
  }

  /// Settings → crew: the week of the crew.
  Widget? weekRow(BuildContext context) {
    final w = client.partyWeek;
    if (w == null) return null;
    final ws = weekOf(client.nowS());
    return coopNote(
      phoneText(context, MessageKey.coopPartyWeek, {
        'km': ((w.dm / 1000).floor() / 10).toStringAsFixed(1),
        'goal': (w.goalDm / 10000).toStringAsFixed(0),
        'days': math.max(1, ((ws.endS - client.nowS()) / 86400).ceil()),
      }),
    );
  }

  @override
  void dispose() {
    coop.phone.mapPoints.remove(_mapPoints);
    coop.phone.mapLabels.remove(_mapLabels);
    shotIn.dispose();
    photoButton.dispose();
    super.dispose();
  }
}

/// The Passport postcards of Spolu (meetups and crew weeks), newest on top.
Widget cardsSection(BuildContext context, CoopMeet m) {
  String date(int s) {
    final d = DateTime.fromMillisecondsSinceEpoch(s * 1000);
    return '${d.day}. ${d.month}. ${d.year}';
  }

  return Column(
    key: const ValueKey('coop_cards'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: Tokens.spaceLg),
      Text(
        phoneText(context, MessageKey.coopCardsTitle),
        style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: 16, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: Tokens.spaceSm),
      if (m.cards.isEmpty)
        coopNote(phoneText(context, MessageKey.coopCardsNone))
      else
        for (final c in m.cards)
          Container(
            margin: const EdgeInsets.only(bottom: Tokens.spaceSm),
            padding: const EdgeInsets.all(Tokens.spaceSm),
            decoration: BoxDecoration(
              color: const Color(Tokens.colorCoopNote),
              borderRadius: BorderRadius.circular(Tokens.radiusButton),
            ),
            child: Text(
              c['kind'] == 'meet'
                  ? phoneText(context, MessageKey.coopCardMeet, {
                      'landmark': '${c['landmark']}'.replaceAll('_', ' '),
                      'date': date((c['t'] as num).toInt()),
                      'cars': c['cars'] as int? ?? 0,
                    })
                  : () {
                      final w = weekOf((c['t'] as num).toInt());
                      return phoneText(context, MessageKey.coopCardWeek, {
                        'from': date(w.startS),
                        'to': date(w.endS - 1),
                        'km': '${c['km']}',
                      });
                    }(),
              style: const TextStyle(color: Color(Tokens.colorCoopNoteInk)),
            ),
          ),
    ],
  );
}

/// HUD of the meetup: the pill (tap = navigation), the photo button, the countdown of the shot.
class MeetHud extends StatelessWidget {
  const MeetHud({super.key, required this.m});
  final CoopMeet m;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      SafeArea(
        child: Align(
          alignment: const Alignment(0, -0.78),
          child: StreamBuilder<int>(
            stream: Stream.periodic(const Duration(seconds: 1), (i) => i),
            builder: (context, _) {
              final p = m.coop.on ? m.pill() : null;
              return p == null
                  ? const SizedBox.shrink()
                  : GestureDetector(
                      key: const ValueKey('coop_meet_pill'),
                      onTap: m.goMeet,
                      child: coopPill(p, bg: Tokens.colorCoopMeet, ink: Tokens.colorCoopMeetInk),
                    );
            },
          ),
        ),
      ),
      ValueListenableBuilder<bool>(
        valueListenable: m.photoButton,
        builder: (context, show, _) => !show
            ? const SizedBox.shrink()
            : SafeArea(
                child: Align(
                  alignment: const Alignment(0.95, 0.35),
                  child: FilledButton(
                    key: const ValueKey('coop_meet_photo'),
                    onPressed: m.pressPhoto,
                    child: Text(phoneText(context, MessageKey.coopMeetPhoto)),
                  ),
                ),
              ),
      ),
      ValueListenableBuilder(
        valueListenable: m.shotIn,
        builder: (context, s, _) => s == null
            ? const SizedBox.shrink()
            : SafeArea(
                child: Align(
                  alignment: const Alignment(0, -0.6),
                  child: StreamBuilder<int>(
                    stream: Stream.periodic(const Duration(milliseconds: 200), (i) => i),
                    builder: (context, _) => coopPill(
                      phoneText(context, MessageKey.coopMeetShotIn, {
                        'seconds': math.max(0, ((s.at - m.coop.nowMs) / 1000).ceil()),
                        'name': s.name,
                      }),
                    ),
                  ),
                ),
              ),
      ),
    ],
  );
}

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:coop_core/coop_core.dart';
import 'package:flutter/material.dart';
import 'package:game_loop/game_loop.dart' show LoopOutcome;
import 'package:shared_gen/coop_pb.dart' as pb;
import 'package:shared_gen/shared_gen.dart';

import '../loop/loop_controller.dart';
import '../phone/phone_sheet.dart' show phoneText;
import 'coop_controller.dart';
import 'coop_layer.dart';
import 'coop_paint.dart';
import 'coop_social.dart';
import 'coop_social_ui.dart';

/// Spolu S3 in client F (specs/coop.md v5 "Město žije i o samotě"): results and records, challenges
/// over the feed (the same task with the challenge seed), signs from the wheel with thanks by a
/// honk (economy v3), traces of other people's drives as translucent cars. Port of web/src/coop/cityUi.ts.
class CoopCity extends CoopModule with ChangeNotifier {
  CoopCity(this.coop, this.social, this.loop) {
    client.listeners.add(_event);
    social.onOutcome.add(_outcome);
    social.onHonk.add(_honk);
    tracesOn = readSwitch(coop.store, tracesOnKey);
    coop.challengeSeed = (spotId) {
      final c = _playing;
      if (c == null) return null;
      final items = coop.game.city.spots.items;
      return c.spot < items.length && items[c.spot].id == spotId ? c.seed : null;
    };
    coop.ghostSources.add(_traceGhosts);
    _recorder = TraceRecorder(ct);
  }

  final CoopController coop;
  final CoopSocial social;
  final LoopController loop;
  CoopClient get client => coop.client!;
  TuningCoop get ct => coop.ct;
  String t(MessageKey k, [Map<String, Object> a = const {}]) => coop.t(k, a);
  String _me() => hex(client.identityId());

  bool tracesOn = true;
  late final TraceRecorder _recorder;
  final Map<String, TracePlayer> _players = {};
  final Set<int> _thanked = {};
  double _now = 0;
  double _boardAt = double.negativeInfinity, _notesAt = double.negativeInfinity, _tracesAt = double.negativeInfinity;
  int? _resultSpot;
  ChallengeCard? _playing;

  String _ago(int s) {
    final a = ago(s);
    return t(messageKey(a.key)!, a.args);
  }

  // ---------- queries
  void _ask(double now) {
    if (client.state != CoopState.joined) return;
    if (now - _notesAt >= ct.notesRefreshS * 1000) {
      _notesAt = now;
      client.notesGet();
    }
    if (tracesOn && now - _tracesAt >= ct.tracesRefreshS * 1000) {
      _tracesAt = now;
      client.tracesGet();
    }
  }

  /// The feed opened (and after Room): Board at most once per board_refresh_s.
  void askBoard() {
    if (client.state != CoopState.joined || _now - _boardAt < ct.boardRefreshS * 1000) return;
    _boardAt = _now;
    client.boardGet();
  }

  void _event(CoopEvent e) {
    switch (e) {
      case CoopEvent.room:
        _boardAt = _notesAt = _tracesAt = double.negativeInfinity;
        askBoard();
        _ask(_now);
        if (!tracesOn) client.traceClear();
      case CoopEvent.board:
        _records();
        notifyListeners();
      case CoopEvent.notes:
        notifyListeners();
      case CoopEvent.traces:
        _players
          ..clear()
          ..addAll({for (final tr in client.traces) hex(tr.id): TracePlayer(tr, _now, ct.tracePauseS)});
      case CoopEvent.thanks:
        final l = [...client.thanks];
        client.thanks.clear();
        for (final th in l) {
          final name = coop.nameOf(Name(th.name.adj, th.name.noun, th.name.num));
          final amount = social.pay('thanks', hex(th.id));
          coop.showToast(
            th.given
                ? t(MessageKey.coopNoteThanked, {'name': name, 'amount': amount})
                : t(MessageKey.coopNoteThanksGot, {'name': name, 'text': t(noteKey(th.kind)), 'amount': amount}),
          );
        }
      default:
        break;
    }
  }

  // ---------- results, records, challenges
  void _outcome(LoopOutcome o) {
    final items = coop.game.city.spots.items;
    final idx = items.indexWhere((s) => s.id == o.spot);
    final c = _playing;
    if (c != null && c.spot == idx) {
      _playing = null;
      final mine = DuoScore(stars: o.stars, score: o.score, ms: loop.lastPlayedMs);
      final best = DuoScore(stars: c.best.stars, score: c.best.score, ms: c.best.ms);
      final name = coop.nameOf(Name(c.best.name.adj, c.best.name.noun, c.best.name.num));
      coop.showToast(
        !o.aborted && beats(mine, best)
            ? t(MessageKey.coopChallengeBeaten, {'name': name})
            : t(MessageKey.coopChallengeMissed, {'name': name}),
      );
    }
    if (o.aborted || idx < 0 || items[idx].minigame.isEmpty) return;
    if (client.result(idx, o.stars, o.score, loop.lastPlayedMs, loop.lastSeed)) _resultSpot = idx;
  }

  void _records() {
    final spot = _resultSpot;
    final b = client.board;
    if (spot == null || b == null) return;
    _resultSpot = null;
    final me = _me();
    final place = coop.game.city.spots.items[spot].name;
    for (final r in b.records) {
      if (r.spot != spot) continue;
      if (r.hasAll() && hex(r.all.id) == me) {
        coop.showToast(t(MessageKey.coopRecordAll, {'place': place}));
      } else if (r.hasDay() && hex(r.day.id) == me) {
        coop.showToast(t(MessageKey.coopRecordDay, {'place': place}));
      }
    }
  }

  List<ChallengeCard> challenges() {
    final car = coop.game.drive.car, items = coop.game.city.spots.items;
    return pickChallenges(
      client.board,
      _me(),
      coop.lists.isBlocked,
      social.isContact,
      (i) => i < items.length ? (x: items[i].x / 10, y: items[i].y / 10) : null,
      car.x,
      car.y,
      ct.challengeCards,
    );
  }

  void accept(ChallengeCard c) {
    _playing = c;
    social.goSpot(c.spot);
  }

  // ---------- signs
  void put(pb.NoteKind k) {
    final car = coop.game.drive.car;
    final th = noteThing(k, social.world(), car.x, car.y, ct.noteThingM);
    if (noteNeedsThing(k) && th == null) return;
    final thing = th == null ? null : pb.Thing(kind: th.kind, index: th.index);
    if (client.notePut(k, thing, car.x, car.y)) {
      coop.showToast(t(MessageKey.coopNotePlaced, {'text': noteText(k, th)}));
      _notesAt = double.negativeInfinity;
    } else {
      coop.showToast(t(MessageKey.coopOffline));
    }
    social.wheel.value = null;
  }

  String noteText(pb.NoteKind k, ThingRef? th) {
    final place = th == null ? '…' : social.thingName(th);
    var game = '…';
    if (th != null && th.kind == pb.ThingKind.THING_SPOT) {
      final items = coop.game.city.spots.items;
      if (th.index < items.length) {
        final mk = messageKey('mg_${items[th.index].minigame}');
        if (mk != null) game = t(mk);
      }
    }
    return t(noteKey(k), {'game': game, 'landmark': place, 'place': place});
  }

  void _honk() {
    final car = coop.game.drive.car;
    final n = thankTarget(client.notes, _me(), car.x, car.y, ct.noteThankM, _thanked);
    if (n != null && client.noteThank(n.note)) _thanked.add(n.note);
  }

  List<pb.Note> mine() => [
    for (final n in client.notes ?? const <pb.Note>[])
      if (hex(n.id) == _me()) n,
  ];

  void remove(pb.Note n) {
    if (client.noteDel(n.note)) {
      client.notes?.remove(n);
      notifyListeners();
    }
  }

  void setTraces(bool on) {
    tracesOn = on;
    writeSwitch(coop.store, tracesOnKey, on);
    if (!on) {
      client.traceClear();
      _players.clear();
      _recorder.end();
    } else {
      _tracesAt = double.negativeInfinity;
    }
    notifyListeners();
  }

  // ---------- traces
  List<Ghost> _traceGhosts() {
    if (!tracesOn || client.state != CoopState.joined) return const [];
    return [
      for (final p in _players.values)
        if (p.at(_now) case final q?)
          Ghost(
            q.x,
            q.y,
            q.heading,
            q.layer,
            ct.traceAlpha,
            p.trace.hasLook()
                ? LookIdx(p.trace.look.car, p.trace.look.paint, p.trace.look.wheels, p.trace.look.decal)
                : const LookIdx(0, 0, 0, 0),
            0,
            false,
            ring: false,
          ),
    ];
  }

  @override
  void update(double nowMs, double dt) {
    _now = nowMs;
    if (client.state != CoopState.joined) return;
    _ask(nowMs);
    if (tracesOn) {
      final car = coop.game.drive.car;
      final quiet = coop.game.worldPaused || coop.playing() != null;
      final part = _recorder.update(
        nowMs,
        quiet ? null : (x: car.x, y: car.y, heading: car.heading, layer: car.layer, speed: car.forwardSpeed),
      );
      if (part != null && part.d.isNotEmpty) {
        client.tracePart(
          gapDs: part.gapDs,
          xDm: part.xDm,
          yDm: part.yDm,
          heading: part.heading,
          layer: part.layer,
          d: part.d,
        );
      }
    }
  }

  /// Signs by the road and trace name tags.
  @override
  void paintScreen(ui.Canvas c, ui.Size size) {
    if (client.state != CoopState.joined) return;
    final cam = coop.game.camera, car = coop.game.drive.car, tun = coop.tuning;
    final notes = [
      for (final n in client.notes ?? const <pb.Note>[])
        (n: n, d: math.sqrt(math.pow(n.xDm / 10 - car.x, 2) + math.pow(n.yDm / 10 - car.y, 2))),
    ]..sort((a, b) => a.d.compareTo(b.d));
    final px = ct.notePx.toDouble();
    for (final e in notes.take(ct.notesShownMax)) {
      if (e.d > ct.noteShowM) break;
      final n = e.n;
      final q = cam.toScreen(n.xDm / 10, n.yDm / 10, size, tun);
      if (q.dx < 0 || q.dy < 0 || q.dx > size.width || q.dy > size.height) continue;
      final th = n.hasThing() ? ThingRef(n.thing.kind, n.thing.index) : null;
      final r = paintPill(c, q.dx, q.dy, noteText(n.kind, th), px, Tokens.colorCoopNote, Tokens.colorCoopNoteInk);
      final by = t(MessageKey.coopNoteBy, {
        'name': coop.nameOf(Name(n.name.adj, n.name.noun, n.name.num)),
        'ago': _ago(n.ageS),
      });
      final hint = hex(n.id) != _me() && !n.thanked && e.d <= ct.noteThankM ? '  ${t(MessageKey.coopNoteThankHint)}' : '';
      paintPill(c, q.dx, r.bottom + px * 0.9, '$by$hint', px * 0.8, Tokens.colorCoopTagBg, Tokens.colorCoopTagMuted);
    }
    if (!tracesOn) return;
    for (final p in _players.values) {
      final q = p.at(_now);
      if (q == null) continue;
      final s = cam.toScreen(q.x, q.y, size, tun);
      if (s.dx < 0 || s.dy < 0 || s.dx > size.width || s.dy > size.height) continue;
      final name = coop.nameOf(Name(p.trace.name.adj, p.trace.name.noun, p.trace.name.num));
      paintTag(
        c,
        s.dx,
        s.dy - ct.tagLiftPx,
        name,
        t(MessageKey.coopTraceTag, {'ago': _ago(p.trace.ageS)}),
        Tokens.colorCoopTrace,
        ct.traceAlpha,
        ct.tagPx.toDouble(),
      );
    }
  }

  @override
  void dispose() {
    coop.ghostSources.remove(_traceGhosts);
    coop.challengeSeed = null;
    super.dispose();
  }
}

/// The signs group of the wheel (to everyone).
Widget notesGroup(BuildContext context, CoopCity city) {
  final car = city.coop.game.drive.car;
  final w = city.social.world();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 2),
        child: Text(
          phoneText(context, MessageKey.coopWheelNotes),
          style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontFaint),
        ),
      ),
      Wrap(
        children: [
          for (final k in noteKinds)
            () {
              final th = noteThing(k, w, car.x, car.y, city.ct.noteThingM);
              final off = noteNeedsThing(k) && th == null;
              return Padding(
                padding: const EdgeInsets.all(3),
                child: OutlinedButton(
                  key: ValueKey('coop_note_${k.value}'),
                  onPressed: off ? null : () => city.put(k),
                  child: Text(city.noteText(k, th)),
                ),
              );
            }(),
        ],
      ),
    ],
  );
}

/// Challenge cards over the feed (specs/phone.md v7): hosted by a person (a coloured initial).
Widget? challengeCards(BuildContext context, CoopCity city) {
  city.askBoard();
  final items = city.coop.game.city.spots.items;
  final cards = <Widget>[];
  for (final c in city.challenges()) {
    final name = city.coop.nameOf(Name(c.best.name.adj, c.best.name.noun, c.best.name.num));
    final mg = c.spot < items.length ? messageKey('mg_${items[c.spot].minigame}') : null;
    final label = phoneText(context, MessageKey.coopChallengeLabel) +
        (c.contact ? ' · ${phoneText(context, MessageKey.coopChallengeContact)}' : '');
    cards.add(
      feedRow(
        label,
        phoneText(context, MessageKey.coopChallenge, {
          'name': name,
          'game': mg == null ? '' : phoneText(context, mg),
          'score': c.best.score,
        }),
        phoneText(context, MessageKey.coopGo),
        () => city.accept(c),
        key: ValueKey('coop_challenge_${c.spot}'),
        avatar: Color(Tokens.colorCoopRings[c.best.name.noun % Tokens.colorCoopRings.length]),
        initial: name.isEmpty ? '?' : name.characters.first,
      ),
    );
  }
  return cards.isEmpty ? null : Column(mainAxisSize: MainAxisSize.min, children: cards);
}

/// Settings → Spolu: the traces switch and the own signs.
class CitySettings extends StatelessWidget {
  const CitySettings({super.key, required this.city});
  final CoopCity city;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: city,
    builder: (context, _) {
      final mine = city.mine();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          coopRow(
            '${city.tracesOn ? '✓ ' : ''}${phoneText(context, MessageKey.coopSettingTraces)}',
            key: const ValueKey('coop_traces'),
            onTap: () => city.setTraces(!city.tracesOn),
            bold: city.tracesOn,
          ),
          coopNote(phoneText(context, MessageKey.coopTracesHint)),
          coopHeading(context, MessageKey.coopNotesMine),
          if (mine.isEmpty) coopNote(phoneText(context, MessageKey.coopNotesNone)),
          for (final n in mine)
            Row(
              children: [
                Expanded(child: coopNote(city.noteText(n.kind, n.hasThing() ? ThingRef(n.thing.kind, n.thing.index) : null))),
                TextButton(onPressed: () => city.remove(n), child: Text(phoneText(context, MessageKey.coopNoteRemove))),
              ],
            ),
          coopNote(phoneText(context, MessageKey.coopNotesHint, {'count': city.ct.notesMax})),
        ],
      );
    },
  );
}

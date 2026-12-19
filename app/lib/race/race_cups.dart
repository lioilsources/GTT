import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:game_loop/game_loop.dart';
import 'package:rules_core/rules_core.dart' show Prng;
import 'package:shared_gen/shared_gen.dart';

import 'race_controller.dart';

/// Race trophies in client F (specs/racecups.md v1, P2): cups drawn by code, the podium photo, the
/// Passport page "Závody" and the shelf section. Port of web/src/race/cups.ts; the data side
/// (summary, new trophies, cards) is in [RaceController].

MessageKey raceCupKey(int c) => switch (c) {
  1 => MessageKey.raceCupGold,
  2 => MessageKey.raceCupSilver,
  _ => MessageKey.raceCupBronze,
};

int? _cupColor(int c) => switch (c) {
  1 => Tokens.colorRaceGold,
  2 => Tokens.colorRaceSilver,
  3 => Tokens.colorRaceBronze,
  _ => null,
};

/// A cup silhouette (spec "Poháry kreslené kódem") in a 4 : 5 box; 0 = empty outline.
class RaceCupPainter extends CustomPainter {
  const RaceCupPainter(this.cup);
  final int cup;

  @override
  void paint(Canvas c, Size size) {
    // The W drawing is in a 44 × 54 box with a 2 px margin (viewBox −2 −2 44 54).
    final k = math.min(size.width / 44, size.height / 54);
    c
      ..save()
      ..translate((size.width - 44 * k) / 2 + 2 * k, (size.height - 54 * k) / 2 + 2 * k)
      ..scale(k);
    final fill = _cupColor(cup);
    final ink = Color(fill != null ? Tokens.colorRaceCupInk : Tokens.colorRaceCupEmpty);
    final handle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..color = fill != null ? Color(fill) : ink;
    c
      ..drawPath(Path()..moveTo(7, 10)..cubicTo(-1, 10, 0, 22, 10, 23), handle)
      ..drawPath(Path()..moveTo(33, 10)..cubicTo(41, 10, 40, 22, 30, 23), handle);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round
      ..color = ink;
    final shapes = [
      Path()..addRect(const Rect.fromLTWH(17.6, 27, 4.8, 17)),
      Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(8.8, 44, 22.4, 6), const Radius.circular(1))),
      Path()
        ..moveTo(6, 7.5)
        ..lineTo(34, 7.5)
        ..lineTo(28, 27.5)
        ..quadraticBezierTo(20, 31, 12, 27.5)
        ..close(),
    ];
    for (final p in shapes) {
      if (fill != null) c.drawPath(p, Paint()..color = Color(fill));
      c.drawPath(p, stroke);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(RaceCupPainter old) => old.cup != cup;
}

/// A cup widget (40 × 50 by default).
Widget raceCup(int cup, {double width = 40, String? label}) => Semantics(
  label: label,
  child: CustomPaint(size: Size(width, width * 1.25), painter: RaceCupPainter(cup)),
);

/// The podium photo (spec "Fotka z pódia"): steps 2-1-3, the cars, PRNG confetti, the player's arrow.
class PodiumPhotoPainter extends CustomPainter {
  const PodiumPhotoPainter(this.card, this.confetti);
  final PodiumCard card;
  final int confetti;

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, hh = size.height;
    c.drawRect(Offset.zero & size, Paint()..color = const Color(Tokens.colorRacePill));
    final rng = Prng(card.t);
    const conf = Tokens.colorRaceConfetti;
    final pieces = [
      for (var i = 0; i < confetti; i++) (x: rng.nextInt(1000), y: rng.nextInt(1000), a: rng.nextInt(180), c: conf[i % conf.length]),
    ];
    final base = hh * 0.92, stepW = w * 0.24;
    final steps = [
      (place: 2, x: w / 2 - stepW * 1.05, h: hh * 0.28, col: Tokens.colorRaceSilver),
      (place: 1, x: w / 2, h: hh * 0.4, col: Tokens.colorRaceGold),
      (place: 3, x: w / 2 + stepW * 1.05, h: hh * 0.2, col: Tokens.colorRaceBronze),
    ];
    for (final st in steps) {
      c.drawRect(Rect.fromLTWH(st.x - stepW / 2, base - st.h, stepW, st.h), Paint()..color = Color(st.col));
      final tp = TextPainter(
        text: TextSpan(
          text: '${st.place}',
          style: TextStyle(
            color: const Color(Tokens.colorRaceStartDark),
            fontSize: math.max(8, st.h * 0.45),
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(st.x - tp.width / 2, base - st.h / 2 - tp.height / 2));
      if (st.place - 1 >= card.cars.length) continue;
      final col = Paint()..color = Color(card.cars[st.place - 1]);
      final cw = stepW * 0.8, ch = cw * 0.26, cy = base - st.h - ch / 2 - 4;
      c
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(st.x - cw / 2, cy - ch / 2, cw, ch), Radius.circular(ch * 0.3)), col)
        ..drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(st.x - cw * 0.25, cy - ch * 1.05, cw * 0.48, ch * 0.7), Radius.circular(ch * 0.25)),
          col,
        );
      for (final k in const [-0.3, 0.3]) {
        c.drawCircle(Offset(st.x + k * cw, cy + ch / 2), ch * 0.32, Paint()..color = const Color(Tokens.colorRaceStartDark));
      }
      if (st.place == card.place) {
        final ay = cy - ch * 1.3;
        c.drawPath(
          Path()
            ..moveTo(st.x, ay)
            ..lineTo(st.x - ch * 0.45, ay - ch * 0.6)
            ..lineTo(st.x + ch * 0.45, ay - ch * 0.6)
            ..close(),
          Paint()..color = const Color(Tokens.colorRaceMe),
        );
      }
    }
    for (final p in pieces) {
      c
        ..save()
        ..translate(p.x / 1000 * w, p.y / 1000 * hh)
        ..rotate(p.a * math.pi / 180)
        ..drawRect(const Rect.fromLTWH(-3, -1.5, 6, 3), Paint()..color = Color(p.c))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(PodiumPhotoPainter old) => old.card != card;
}

const _text = TextStyle(color: Color(Tokens.colorUiText));
const _muted = TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: 13);

Widget _masterTag(String text) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
  decoration: BoxDecoration(color: const Color(Tokens.colorRaceGold), borderRadius: BorderRadius.circular(999)),
  child: Text(
    text,
    style: const TextStyle(color: Color(Tokens.colorRaceStartDark), fontSize: 12, fontWeight: FontWeight.w800),
  ),
);

/// The Passport page "Závody" (spec "Stránka Pasu Závody").
Widget racePassportSection(BuildContext context, RaceController race) {
  final t = race.t;
  final s = race.trophySummary();
  Widget badge(bool got, String name, String value, [String? hint]) => SizedBox(
    width: 96,
    child: Column(
      children: [
        raceCup(got ? 1 : 0, label: name),
        const SizedBox(height: Tokens.spaceXs),
        Text(name, textAlign: TextAlign.center, style: _text.copyWith(fontSize: 12, fontWeight: FontWeight.w700)),
        Text(value, style: _text.copyWith(fontWeight: FontWeight.w800)),
        if (hint != null) Text(hint, textAlign: TextAlign.center, style: _muted.copyWith(fontSize: 11)),
      ],
    ),
  );
  final children = <Widget>[
    const SizedBox(height: Tokens.spaceLg),
    Row(
      children: [
        Text(t(MessageKey.raceCupsTitle), style: _text.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
        const Spacer(),
        Text('${s.gold + s.silver + s.bronze}', style: _muted),
      ],
    ),
    const SizedBox(height: Tokens.spaceSm),
    Text(t(MessageKey.racePassportStats, {'starts': s.starts, 'wins': s.wins, 'podiums': s.podiums}), style: _text),
    Text(race.licenceLine(), style: _muted),
  ];
  if (s.starts == 0) {
    children.add(Padding(
      padding: const EdgeInsets.only(top: Tokens.spaceSm),
      child: Text(t(MessageKey.raceCupsNone), style: _muted),
    ));
  } else {
    children.addAll([
      const SizedBox(height: Tokens.spaceMd),
      Wrap(
        spacing: Tokens.spaceSm,
        runSpacing: Tokens.spaceMd,
        children: [
          badge(s.masters > 0, t(MessageKey.raceCupMaster), '${s.masters}'),
          badge(s.tourGot, t(MessageKey.raceCupGrandTour), t(MessageKey.raceTourProgress, {'done': s.tourDone, 'of': s.tourOf})),
          badge(s.fastest > 0, t(MessageKey.raceCupFastest), '${s.fastest}'),
          badge(s.held > 0, t(MessageKey.raceCupHolder), '${s.held}', t(MessageKey.raceCupHolderHint)),
          badge(s.takedowns > 0, t(MessageKey.raceCupDemolition), '${s.takedowns}'),
          badge(s.clean > 0, t(MessageKey.raceCupClean), '${s.clean}'),
        ],
      ),
      for (final c in s.cities)
        if (c.city == race.cityId || race.startsIn(c.city) > 0)
          Padding(
            key: ValueKey('race_city_${c.city}'),
            padding: const EdgeInsets.only(top: Tokens.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(CityId.byId(c.city)?.name ?? c.city, style: _text.copyWith(fontWeight: FontWeight.w800)),
                    if (c.master) ...[const SizedBox(width: Tokens.spaceSm), _masterTag(t(MessageKey.raceCupMaster))],
                  ],
                ),
                const SizedBox(height: Tokens.spaceXs),
                Row(
                  children: [
                    for (var i = 0; i < c.cups.length; i++)
                      Expanded(
                        child: Column(
                          children: [
                            raceCup(c.cups[i], label: c.cups[i] > 0 ? t(raceCupKey(c.cups[i])) : null),
                            Text(
                              race.trackTitle(raceTrackIds[c.city]![i]),
                              textAlign: TextAlign.center,
                              style: _muted.copyWith(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
      if (race.podiumCards.isNotEmpty) ...[
        const SizedBox(height: Tokens.spaceMd),
        Text(t(MessageKey.racePodiumPhotos), style: _text.copyWith(fontWeight: FontWeight.w700)),
        for (final c in race.podiumCards)
          Padding(
            key: const ValueKey('race_photo'),
            padding: const EdgeInsets.only(top: Tokens.spaceSm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: AspectRatio(
                    aspectRatio: 3 / 2,
                    child: CustomPaint(painter: PodiumPhotoPainter(c, race.rt.podiumConfetti)),
                  ),
                ),
                Text(
                  t(MessageKey.racePodiumCard, {'track': race.trackTitle(c.track), 'place': c.place, 'date': _date(c.t)}),
                  style: _muted,
                ),
              ],
            ),
          ),
      ],
    ]);
  }
  return Column(key: const ValueKey('race_pp'), crossAxisAlignment: CrossAxisAlignment.start, children: children);
}

String _date(int s) {
  final d = DateTime.fromMillisecondsSinceEpoch(s * 1000);
  return '${d.day}. ${d.month}. ${d.year}';
}

/// Cups of the current city on the shelf (spec "Polička"); null without cups.
Widget? raceShelfSection(BuildContext context, RaceController race) {
  final cups = (race.racePart['cups'] as Map?) ?? const {};
  final tracks = raceTrackIds[race.cityId] ?? const [];
  final got = [
    for (final id in tracks)
      if (cups[id] case final int c when c >= 1 && c <= 3) (id: id, cup: c),
  ];
  if (got.isEmpty) return null;
  final master = tracks.isNotEmpty && tracks.every((id) => cups[id] == 1);
  return Column(
    key: const ValueKey('race_shelf'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: Tokens.spaceMd),
      Text(race.t(MessageKey.raceShelfCups), style: _text.copyWith(fontWeight: FontWeight.w700)),
      if (master) Padding(padding: const EdgeInsets.only(top: Tokens.spaceXs), child: _masterTag(race.t(MessageKey.raceCupMaster))),
      const SizedBox(height: Tokens.spaceSm),
      Wrap(
        spacing: Tokens.spaceMd,
        runSpacing: Tokens.spaceMd,
        children: [
          for (final g in got)
            SizedBox(
              width: 72,
              child: Column(
                children: [
                  raceCup(g.cup, width: 52, label: race.t(raceCupKey(g.cup))),
                  Text(
                    race.trackTitle(g.id),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontFaint),
                  ),
                ],
              ),
            ),
        ],
      ),
    ],
  );
}

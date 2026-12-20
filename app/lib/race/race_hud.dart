import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:game_loop/game_loop.dart';
import 'package:shared_gen/shared_gen.dart';

import '../gamepad/pad_drive.dart' show CtxKind;
import '../gamepad/pad_overlay.dart';
import '../gamepad/pad_ui.dart' show PadCtxBadge;
import '../minigames/world_hud.dart' show worldLocale;
import 'race_controller.dart';
import 'race_turns.dart';
import 'race_paint.dart';

const _ink = TextStyle(
  color: Color(Tokens.colorRaceTowerInk),
  fontSize: Tokens.fontHudSmall,
  fontWeight: FontWeight.w700,
  fontFeatures: [FontFeature.tabularFigures()],
);

/// The race HUD of client F (specs/raceworld.md "Kreslení a HUD", P2): the race pill (position,
/// lap, time, finish window, damage), the order tower, the big lights, the flash and status lines,
/// the context buttons ("Vypsat závod" at a start, "Zpět na trať"), the staging card and the
/// results with the podium drawn by code. Port of web/src/race/hud.ts.
class RaceHud extends StatelessWidget {
  const RaceHud({super.key, required this.race});
  final RaceController race;

  @override
  Widget build(BuildContext context) {
    final loc = race.locale = worldLocale(context);
    String t(MessageKey k, [Map<String, Object> a = const {}]) => tr(loc, k, a);
    return ListenableBuilder(
      listenable: Listenable.merge([race, race.flash, race.cut, race.results, race.offer]),
      builder: (context, _) {
        final s = race.session;
        final offer = race.offer.value;
        final size = MediaQuery.sizeOf(context);
        final portrait = size.height >= size.width;
        final res = race.results.value;
        final flash = race.flash.value;
        return Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: Stack(
                children: [
                  if (s != null && res == null) ..._raceHud(context, s, t, portrait),
                  if (flash != null)
                    Align(
                      alignment: const Alignment(0, -0.35),
                      child: IgnorePointer(
                        child: _Pill(key: const Key('race-flash'), text: flash),
                      ),
                    ),
                  if (race.status case final st? when s != null)
                    Align(
                      alignment: const Alignment(0, 0.25),
                      child: IgnorePointer(
                        child: _Pill(key: const Key('race-status'), text: st, color: Tokens.colorRaceLightOn),
                      ),
                    ),
                  // Spolu (R4): the pill of the room's open race; a tap enters it.
                  if (race.pill case final p? when s == null && res == null)
                    Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 160),
                        child: GestureDetector(
                          key: const Key('race-room-pill'),
                          onTap: race.joinRoom,
                          child: _Pill(text: p),
                        ),
                      ),
                    ),
                  if (offer != null && s == null && res == null)
                    Align(
                      alignment: const Alignment(0, -0.45),
                      child: _OfferCard(
                        offer: offer,
                        go: t(MessageKey.raceGo),
                        notNow: t(MessageKey.raceNotNow),
                        onGo: race.offerGo,
                        onNotNow: race.offerNotNow,
                      ),
                    ),
                  if (race.markerTrack >= 0 && s == null && res == null)
                    _ctxButton(
                      kind: CtxKind.raceAnnounce,
                      key: const Key('race-announce'),
                      icon: Icons.sports_score,
                      label: '${t(MessageKey.raceAnnounce)} · ${race.title(race.tracks[race.markerTrack])}',
                      onPressed: () {
                        race.announce(race.markerTrack, race.lastCollisions);
                      },
                    ),
                  if (race.canToTrack)
                    _ctxButton(
                      kind: CtxKind.raceTrack,
                      key: const Key('race-track'),
                      icon: Icons.undo,
                      label: t(MessageKey.raceToTrack),
                      onPressed: race.toTrack,
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _ctxButton({
    required CtxKind kind,
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) => Positioned(
    left: 0,
    right: 0,
    bottom: 200,
    child: Center(
      child: PadCtxBadge(
        kind: kind,
        child: FilledButton.icon(
          key: key,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(Tokens.colorRacePill),
            foregroundColor: const Color(Tokens.colorRaceTowerInk),
          ),
          icon: Icon(icon, size: 18),
          onPressed: onPressed,
          label: Text(label, overflow: TextOverflow.ellipsis),
        ),
      ),
    ),
  );

  List<Widget> _raceHud(
    BuildContext context,
    RaceSession s,
    String Function(MessageKey, [Map<String, Object>]) t,
    bool portrait,
  ) {
    final st = s.race;
    final rt = race.rt;
    final out = <Widget>[];
    Widget? pill;
    String? sub;
    double? damage;
    if (st.phase == 'gather' || st.phase == 'open') {
      final left = st.t0 - rt.lightsS * 1000 - s.host.now();
      final time = raceTime(math.max(0, left)).replaceAll(RegExp(r'\.\d$'), '');
      pill = Text(
        (s.me?.grid ?? -1) >= 0 ? t(MessageKey.raceOnGrid) : t(MessageKey.raceToGrid, {'time': time}),
        style: _ink.copyWith(fontSize: Tokens.fontHud),
      );
    } else if (st.phase == 'lights') {
      pill = Text(t(MessageKey.raceOnGrid), style: _ink.copyWith(fontSize: Tokens.fontHud));
    } else if (s.rows.isNotEmpty) {
      final rows = s.rows;
      final mine = rows.where((r) => r.id == s.host.me).firstOrNull;
      final e = s.me;
      final win = s.windowLeft();
      if (win >= 0 && e != null && e.ms < 0) sub = t(MessageKey.raceFinishWindow, {'time': raceTime(win)});
      if (race.collisions) damage = (e?.hp ?? 0) / rt.derby.hp;
      pill = Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            t(MessageKey.racePos, {'pos': mine?.place ?? rows.length, 'total': rows.length}),
            style: _ink.copyWith(fontSize: 24, fontWeight: FontWeight.w900, color: const Color(Tokens.colorRaceMe)),
          ),
          const SizedBox(width: Tokens.spaceMd),
          Text(
            t(MessageKey.raceLap, {'lap': math.min((e?.lap ?? 0) + 1, st.laps), 'laps': st.laps}),
            style: _ink.copyWith(fontSize: Tokens.fontHud),
          ),
          const SizedBox(width: Tokens.spaceMd),
          Text(
            raceTime(math.max(0, e != null && e.ms >= 0 ? e.ms : s.ms)),
            style: _ink.copyWith(fontSize: Tokens.fontHud),
          ),
        ],
      );
      final leader = rows.first;
      final shown = raceTowerRows(rows, s.host.me, portrait, rt.towerRowsPortrait);
      out.add(
        Positioned(
          left: Tokens.spaceSm,
          top: portrait ? 150 : 96,
          child: IgnorePointer(
            child: _Tower(
              key: const Key('race-tower'),
              rows: shown,
              me: s.host.me,
              name: (r) => race.nameOf(r.id, r.ai),
              tag: t(MessageKey.raceAiTag),
              gap: (r) => raceGapToLeader(r, leader, s.ncp, s.cpTimes, (n) => t(MessageKey.raceGapLap, {'laps': n})),
              compact: !portrait,
            ),
          ),
        ),
      );
    }
    if (pill != null) {
      out.add(
        Positioned(
          top: portrait ? 96 : 52,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Column(
              key: const Key('race-pill'),
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(Tokens.colorRacePill),
                    borderRadius: BorderRadius.circular(Tokens.radiusPill),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: FittedBox(fit: BoxFit.scaleDown, child: pill),
                  ),
                ),
                if (sub != null) ...[const SizedBox(height: 4), _Pill(text: sub, color: Tokens.colorSprintBehind)],
                if (damage != null) ...[
                  const SizedBox(height: 4),
                  Container(
                    key: const Key('race-damage'),
                    width: 120,
                    height: 6,
                    decoration: BoxDecoration(
                      color: const Color(Tokens.colorRaceDamageBg),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: damage.clamp(0.0, 1.0),
                      child: Container(color: const Color(Tokens.colorRaceDamage)),
                    ),
                  ),
                ],
                if (!portrait && race.turn != null) ...[const SizedBox(height: 4), _TurnBox(turn: race.turn!)],
              ],
            ),
          ),
        ),
      );
    }
    // In portrait the order tower stands under the pill on the left: the arrow goes beside it.
    if (portrait && race.turn != null) {
      out.add(
        Positioned(
          right: Tokens.spaceSm,
          top: 150,
          child: IgnorePointer(child: _TurnBox(turn: race.turn!)),
        ),
      );
    }
    // The five lights big while they count down (and a moment after the start, all off).
    if (st.phase == 'lights' || (st.phase == 'run' && s.ms < 800)) {
      out.add(
        Align(
          alignment: const Alignment(0, -0.5),
          child: IgnorePointer(child: RaceLights(on: st.phase == 'lights' ? s.lightsOn : 0)),
        ),
      );
    }
    return out;
  }
}

/// The staging cut card and the results, above the other HUD layers of the game screen.
/// The offer card of another person's race (spec v2 "Cizí závod"): title, body, Jedu and Teď ne.
class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.go,
    required this.notNow,
    required this.onGo,
    required this.onNotNow,
  });
  final RaceOfferCard offer;
  final String go, notNow;
  final VoidCallback onGo, onNotNow;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('race-offer'),
    constraints: const BoxConstraints(maxWidth: 420),
    margin: const EdgeInsets.all(Tokens.spaceMd),
    padding: const EdgeInsets.all(Tokens.spaceSm),
    decoration: BoxDecoration(
      color: const Color(Tokens.colorCoopWheel),
      borderRadius: BorderRadius.circular(Tokens.radiusButton),
      border: Border.all(color: const Color(Tokens.colorRacePill)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          offer.title,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(Tokens.colorUiText), fontWeight: FontWeight.w700),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            offer.body,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Tokens.spaceSm,
          children: [
            PadCtxBadge(
              kind: CtxKind.raceAnnounce,
              child: FilledButton(
                key: const Key('race-go'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(Tokens.colorRacePill),
                  foregroundColor: const Color(Tokens.colorRaceTowerInk),
                ),
                onPressed: onGo,
                child: Text(go),
              ),
            ),
            TextButton(
              key: const Key('race-notnow'),
              onPressed: onNotNow,
              child: Text(notNow, style: const TextStyle(color: Color(Tokens.colorUiText))),
            ),
          ],
        ),
      ],
    ),
  );
}

class RaceOverlayLayer extends StatelessWidget {
  const RaceOverlayLayer({super.key, required this.race});
  final RaceController race;

  @override
  Widget build(BuildContext context) {
    final loc = worldLocale(context);
    String t(MessageKey k, [Map<String, Object> a = const {}]) => tr(loc, k, a);
    return ListenableBuilder(
      listenable: Listenable.merge([race.cut, race.results]),
      builder: (context, _) {
        final res = race.results.value;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (race.cut.value != null) _CutCard(text: t(MessageKey.raceStaging)),
            if (res != null) RaceResultsView(race: race, results: res, t: t),
          ],
        );
      },
    );
  }
}

/// The five start lights, [on] lit.
class RaceLights extends StatelessWidget {
  const RaceLights({super.key, required this.on});
  final int on;

  @override
  Widget build(BuildContext context) {
    final r = math.min(24.0, MediaQuery.sizeOf(context).width / 18);
    return Container(
      key: const Key('race-lights'),
      padding: EdgeInsets.all(r * 0.6),
      decoration: BoxDecoration(color: const Color(Tokens.colorRacePill), borderRadius: BorderRadius.circular(r)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 5; i++)
            Container(
              width: 2 * r,
              height: 2 * r,
              margin: EdgeInsets.only(left: i == 0 ? 0 : r * 0.6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(i < on ? Tokens.colorRaceLightOn : Tokens.colorRaceLightOff),
              ),
            ),
        ],
      ),
    );
  }
}

/// The next turn of the track (specs/raceworld.md v5): the arrow and the distance to it.
class _TurnBox extends StatelessWidget {
  const _TurnBox({required this.turn}) : super(key: const Key('race-turn'));
  final ({TurnDir dir, int? dist}) turn;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
    decoration: BoxDecoration(
      color: const Color(Tokens.colorRacePill),
      borderRadius: BorderRadius.circular(Tokens.radiusButton),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(size: const Size.square(52), painter: RaceTurnPainter(turn.dir)),
        if (turn.dist case final m?) ...[
          const SizedBox(width: 6),
          Text(
            tr(worldLocale(context), MessageKey.raceTurnDist, {'m': m}),
            style: _ink.copyWith(fontSize: 22, fontWeight: FontWeight.w900),
          ),
        ],
      ],
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.text, this.color = Tokens.colorRaceTowerInk});
  final String text;
  final int color;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: Tokens.spaceLg),
    padding: const EdgeInsets.symmetric(horizontal: Tokens.spaceMd, vertical: Tokens.spaceSm),
    decoration: BoxDecoration(
      color: const Color(Tokens.colorRacePill),
      borderRadius: BorderRadius.circular(Tokens.radiusPill),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: _ink.copyWith(color: Color(color), fontSize: Tokens.fontHud),
    ),
  );
}

/// The order tower: position, dot (player / computer), name, tag, gap; wrecked struck through.
class _Tower extends StatelessWidget {
  const _Tower({
    super.key,
    required this.rows,
    required this.me,
    required this.name,
    required this.tag,
    required this.gap,
    required this.compact,
  });
  final List<RaceRow> rows;
  final String me, tag;
  final String Function(RaceRow) name;
  final String Function(RaceRow) gap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final fs = compact ? Tokens.fontFaint : Tokens.fontHudSmall;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(Tokens.colorRaceTowerBg),
        borderRadius: BorderRadius.circular(Tokens.radiusButton),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 220),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final r in rows)
              Padding(
                padding: EdgeInsets.symmetric(vertical: compact ? 0 : 1),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 18,
                      child: Text('${r.place}', style: _ink.copyWith(fontSize: fs)),
                    ),
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(r.id == me ? Tokens.colorRaceMe : Tokens.colorRaceAi),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        r.ai >= 0 ? '${name(r)} · $tag' : name(r),
                        overflow: TextOverflow.ellipsis,
                        style: _ink.copyWith(
                          fontSize: fs,
                          color: Color(r.id == me ? Tokens.colorRaceMe : Tokens.colorRaceTowerInk),
                          decoration: r.out != '' && r.ms < 0 ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      gap(r),
                      style: _ink.copyWith(fontSize: fs, color: const Color(Tokens.colorRaceTowerMuted)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The staging cut card (as the travel cut, specs/travel.md "Přesun").
class _CutCard extends StatelessWidget {
  const _CutCard({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => ColoredBox(
    key: const Key('race-cut'),
    color: const Color(Tokens.colorUiBackground),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.sports_score, size: 48, color: Color(Tokens.colorRaceMe)),
          const SizedBox(height: Tokens.spaceMd),
          Text(
            text,
            style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontHud),
          ),
        ],
      ),
    ),
  );
}

/// The results screen: the podium scene for race.podium_s (a tap skips), then the table, the reward
/// lines and the buttons (focusable with the controller).
class RaceResultsView extends StatefulWidget {
  const RaceResultsView({super.key, required this.race, required this.results, required this.t});
  final RaceController race;
  final RaceResults results;
  final String Function(MessageKey, [Map<String, Object>]) t;

  @override
  State<RaceResultsView> createState() => _RaceResultsViewState();
}

class _RaceResultsViewState extends State<RaceResultsView> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (widget.race.rt.podiumS * 1000).round()),
  )..forward().whenComplete(_showTable);
  bool _table = false;

  void _showTable() {
    if (mounted && !_table) setState(() => _table = true);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  String _out(RaceRow r) {
    final t = widget.t;
    return switch (r.out) {
      'gaveup' => t(MessageKey.raceOutGaveUp),
      'away' => t(MessageKey.raceOutAway),
      'wrecked' => t(MessageKey.raceOutWrecked),
      _ => t(MessageKey.raceOutDnf),
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t, v = widget.results;
    const head = TextStyle(
      color: Color(Tokens.colorUiTextMuted),
      fontSize: Tokens.fontFaint,
      fontWeight: FontWeight.w700,
    );
    TextStyle cell(RaceRow r) => _ink.copyWith(
      fontSize: Tokens.fontHudSmall,
      color: Color(r.id == v.me ? Tokens.colorRaceMe : Tokens.colorUiText),
    );
    return PadOverlay(
      onClose: widget.race.closeResults,
      focusKey: _table,
      child: ColoredBox(
        key: const Key('race-results'),
        color: const Color(Tokens.colorUiBackground),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final podiumH = _table ? math.min(120.0, box.maxHeight * 0.22) : box.maxHeight * 0.55;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(Tokens.spaceMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t(MessageKey.raceResultsTitle),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(Tokens.colorUiText),
                        fontSize: Tokens.fontHud,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      v.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(Tokens.colorUiTextMuted)),
                    ),
                    GestureDetector(
                      onTap: _showTable,
                      child: SizedBox(
                        height: podiumH,
                        child: AnimatedBuilder(
                          animation: _anim,
                          builder: (context, _) => CustomPaint(
                            key: const Key('race-podium'),
                            painter: RacePodiumPainter(v.podium, _anim.value * widget.race.rt.podiumS),
                          ),
                        ),
                      ),
                    ),
                    if (_table) ...[
                      Table(
                        key: const Key('race-table'),
                        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                        columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
                        children: [
                          TableRow(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Text(t(MessageKey.raceColPlace), style: head),
                              ),
                              Text(t(MessageKey.raceColName), style: head),
                              Text(t(MessageKey.raceColTime), style: head),
                              Text(t(MessageKey.raceColBest), style: head),
                              if (v.collisions) Text(t(MessageKey.raceColTakedowns), style: head),
                            ],
                          ),
                          for (final r in v.rows)
                            TableRow(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Text('${r.place}', style: cell(r)),
                                ),
                                Text(
                                  r.ai >= 0
                                      ? '${v.names[r.id] ?? r.id} · ${t(MessageKey.raceAiTag)}'
                                      : v.names[r.id] ?? r.id,
                                  overflow: TextOverflow.ellipsis,
                                  style: cell(r),
                                ),
                                Text(r.ms >= 0 ? raceTime(r.ms) : _out(r), style: cell(r)),
                                Text(r.best >= 0 ? raceTime(r.best) : '–', style: cell(r)),
                                if (v.collisions) Text('${r.td}', style: cell(r)),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: Tokens.spaceMd),
                      for (final l in v.lines)
                        Text(
                          l.text,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(l.up ? Tokens.colorRaceGold : Tokens.colorUiText),
                            fontWeight: l.up ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                      const SizedBox(height: Tokens.spaceMd),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: Tokens.spaceMd,
                        children: [
                          FilledButton(
                            key: const Key('race-rematch'),
                            autofocus: true,
                            onPressed: widget.race.rematch,
                            child: Text(t(MessageKey.raceRematch)),
                          ),
                          OutlinedButton(
                            key: const Key('race-done'),
                            onPressed: widget.race.closeResults,
                            child: Text(t(MessageKey.raceDone)),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The podium: steps 2-1-3, a car on each (seen from the side), confetti; the view sways a little.
class RacePodiumPainter extends CustomPainter {
  RacePodiumPainter(this.colors, this.s);
  final List<int> colors;

  /// Seconds since the scene started.
  final double s;

  static final _confetti = [
    for (var i = 0; i < 70; i++)
      (
        x: (i * 0.6180339887) % 1,
        y: -((i * 0.3819660113) % 1),
        v: 0.15 + ((i * 0.7548776662) % 1) * 0.25,
        r: ((i * 0.5698402910) % 1) * 6,
        c: Tokens.colorRaceConfetti[i % Tokens.colorRaceConfetti.length],
      ),
  ];

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, hh = size.height;
    final sway = math.sin(s * 0.9) * w * 0.04;
    final base = hh * 0.92, stepW = math.min(w * 0.24, hh * 0.9);
    final steps = [
      (place: 2, x: w / 2 - stepW * 1.05, h: hh * 0.28, col: Tokens.colorRaceSilver),
      (place: 1, x: w / 2, h: hh * 0.4, col: Tokens.colorRaceGold),
      (place: 3, x: w / 2 + stepW * 1.05, h: hh * 0.2, col: Tokens.colorRaceBronze),
    ];
    for (final st in steps) {
      final x = st.x + sway;
      c.drawRect(Rect.fromLTWH(x - stepW / 2, base - st.h, stepW, st.h), Paint()..color = Color(st.col));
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
      tp.paint(c, Offset(x - tp.width / 2, base - st.h / 2 - tp.height / 2));
      if (st.place - 1 >= colors.length) continue;
      final col = Color(colors[st.place - 1]);
      // The car: body, cabin, two wheels; it drops in on arrival.
      final drop = math.max(0, 1 - s * 1.5) * hh * 0.3;
      final cw = stepW * 0.8, ch = cw * 0.26, cy = base - st.h - ch / 2 - 6 - drop;
      c
        ..drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x - cw / 2, cy - ch / 2, cw, ch), Radius.circular(ch * 0.3)),
          Paint()..color = col,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - cw * 0.25, cy - ch * 1.05, cw * 0.48, ch * 0.7),
            Radius.circular(ch * 0.25),
          ),
          Paint()..color = col,
        );
      for (final k in const [-0.3, 0.3]) {
        c.drawCircle(
          Offset(x + k * cw, cy + ch / 2),
          ch * 0.32,
          Paint()..color = const Color(Tokens.colorRaceStartDark),
        );
      }
    }
    for (final p in _confetti) {
      final y = ((p.y + s * p.v) % 1.1) * hh;
      final x = (p.x * w + math.sin(s * 2 + p.r) * 8 + sway) % w;
      c
        ..save()
        ..translate(x, y)
        ..rotate(s * 3 + p.r)
        ..drawRect(const Rect.fromLTWH(-3, -1.5, 6, 3), Paint()..color = Color(p.c))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(RacePodiumPainter old) => old.s != s || old.colors != colors;
}

/// The Races app (specs/raceworld.md "Aplikace Závody"): licence, the city's tracks with kind,
/// length, laps, personal record and cup, the collisions switch and "Vypsat závod"; during a race
/// its track and "Vzdát závod".
class RacesAppScreen extends StatelessWidget {
  const RacesAppScreen({super.key, required this.race});
  final RaceController race;

  @override
  Widget build(BuildContext context) {
    final loc = race.locale = worldLocale(context);
    String t(MessageKey k, [Map<String, Object> a = const {}]) => tr(loc, k, a);
    const muted = TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontHudSmall);
    const title = TextStyle(color: Color(Tokens.colorUiText), fontWeight: FontWeight.w700);
    Widget card(List<Widget> children, {Key? key}) => Container(
      key: key,
      margin: const EdgeInsets.only(bottom: Tokens.spaceSm),
      padding: const EdgeInsets.all(Tokens.spaceMd),
      decoration: BoxDecoration(
        color: const Color(Tokens.colorPhoneApp),
        borderRadius: BorderRadius.circular(Tokens.radiusButton),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
    return ListenableBuilder(
      listenable: race,
      builder: (context, _) {
        final lic = race.licence;
        final records = (race.racePart['records'] as Map?) ?? const {};
        final cups = (race.racePart['cups'] as Map?) ?? const {};
        final d = race.def;
        final room = race.active ? null : race.roomRace();
        final roomDef = room != null && room.track < race.tracks.length ? race.tracks[room.track] : null;
        return ListView(
          padding: const EdgeInsets.all(Tokens.spaceMd),
          children: [
            card([
              Text(
                t(MessageKey.raceLicense, {'tier': race.tierName(raceTier(race.rt.license, lic)), 'pts': lic}),
                style: title,
              ),
            ]),
            if (race.tracks.isEmpty) card([Text(t(MessageKey.raceNoTracks), style: muted)]),
            if (race.active && d != null)
              card([
                Text(t(MessageKey.raceLive, {'track': race.title(d)}), style: title),
                Text(t(MessageKey.raceBusy), style: muted),
                const SizedBox(height: Tokens.spaceSm),
                FilledButton(
                  key: const Key('race-giveup'),
                  onPressed: () {
                    race.phone.close();
                    race.giveUp();
                  },
                  child: Text(t(MessageKey.raceGiveUp)),
                ),
              ])
            else if (room != null)
              // One race per room: join the open one, or see it running (no announce).
              card(key: const Key('race-room'), [
                Text(
                  t(MessageKey.raceLive, {'track': roomDef != null ? race.title(roomDef) : '${room.track}'}),
                  style: title,
                ),
                if (room.phase == 'open') ...[
                  const SizedBox(height: Tokens.spaceSm),
                  FilledButton(
                    key: const Key('race-room-go'),
                    onPressed: () {
                      race.phone.close();
                      race.join(room);
                    },
                    child: Text(t(MessageKey.raceGo)),
                  ),
                ] else
                  Text(t(MessageKey.raceBusy), style: muted),
              ])
            else if (race.tracks.isNotEmpty) ...[
              card([
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile(
                    key: const Key('race-collisions'),
                    contentPadding: EdgeInsets.zero,
                    value: race.lastCollisions,
                    onChanged: race.setCollisions,
                    title: Text(t(MessageKey.raceCollisions), style: title),
                    subtitle: Text(t(MessageKey.raceCollisionsHint), style: muted),
                  ),
                ),
              ]),
              for (final tr0 in race.tracks)
                card(key: Key('race-track-${tr0.id}'), [
                  Row(
                    children: [
                      Expanded(child: Text(race.title(tr0), style: title)),
                      if (cups[tr0.id] case final int cup)
                        Icon(
                          Icons.emoji_events,
                          size: 18,
                          color: Color(switch (cup) {
                            1 => Tokens.colorRaceGold,
                            2 => Tokens.colorRaceSilver,
                            _ => Tokens.colorRaceBronze,
                          }),
                          semanticLabel: t(switch (cup) {
                            1 => MessageKey.raceCupGold,
                            2 => MessageKey.raceCupSilver,
                            _ => MessageKey.raceCupBronze,
                          }),
                        ),
                    ],
                  ),
                  Text(
                    '${race.kindName(tr0)} · ${t(MessageKey.raceTrackInfo, {'km': (tr0.lengthM / 1000).toStringAsFixed(1), 'laps': tr0.laps})}',
                    style: muted,
                  ),
                  if (records[tr0.id] case final Map rec)
                    Text(
                      t(MessageKey.raceBestLine, {
                        'time': raceTime(rec['ms'] as int),
                        'lap': raceTime(rec['lap'] as int),
                      }),
                      style: muted,
                    ),
                  if (race.trackRecord(tr0.index) case final line?) Text(line, style: muted),
                  const SizedBox(height: Tokens.spaceSm),
                  FilledButton(
                    key: Key('race-announce-${tr0.id}'),
                    onPressed: () => race.announce(tr0.index, race.lastCollisions),
                    child: Text(t(MessageKey.raceAnnounce)),
                  ),
                ]),
            ],
          ],
        );
      },
    );
  }
}

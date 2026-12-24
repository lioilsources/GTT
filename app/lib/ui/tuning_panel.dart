import 'package:drive_core/drive_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../diag/error_log.dart';
import '../diag/error_ui.dart';
import '../diag/perf_ui.dart';
import '../game/metropole_game.dart';
import '../game/pause.dart';
import '../gamepad/gamepad_service.dart';
import '../gamepad/pad_ui.dart';
import '../phone/phone_sheet.dart' show phoneText;
import '../l10n/app_localizations.dart';
import '../minigames/gallery.dart';
import '../dialogue/skits.dart';
import '../weather/weather_controller.dart';
import '../weather/weather_layer.dart';
import 'package:shared_gen/shared_gen.dart';

/// Live editor for tuning.yaml and the car parameters (M0 dogfooding).
/// Slider labels are the YAML keys on purpose: they are what gets pasted back into the repo.
void showTuningPanel(
  BuildContext context,
  MetropoleGame game, {
  required void Function(ControlSchemeId) onScheme,
  required Future<void> Function()? onBench,
  Future<void> Function()? onBenchRam,
  Future<void> Function()? onResetSave,
  void Function()? onDebugCash,
  WeatherController? weather,
  List<({String label, VoidCallback onTap})> extra = const [],
}) {
  // What held the pause before the panel itself (specs/diag.md "Ladicí panel").
  final pausedBy = [for (final o in game.pauseOverlays.open) o.name];
  // The debug panel pauses the game while open (specs/pause.md).
  game.pauseOverlays.hold(
    GameOverlay.tuning,
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(Tokens.colorUiSheet),
      barrierColor: Colors.transparent,
      builder: (_) => _TuningPanel(
        game: game,
        onScheme: onScheme,
        onBench: onBench,
        onBenchRam: onBenchRam,
        onResetSave: onResetSave,
        onDebugCash: onDebugCash,
        weather: weather,
        extra: extra,
        pausedBy: pausedBy,
      ),
    ),
  );
}

class _TuningPanel extends StatefulWidget {
  const _TuningPanel({
    required this.game,
    required this.onScheme,
    required this.onBench,
    this.onBenchRam,
    this.onResetSave,
    this.onDebugCash,
    this.weather,
    this.extra = const [],
    this.pausedBy = const [],
  });
  final MetropoleGame game;

  /// Overlays that held the pause when the panel opened (specs/diag.md).
  final List<String> pausedBy;
  final void Function(ControlSchemeId) onScheme;

  /// Null when the city has no `content/bench/<cityId>.json` (specs/cities.md): the button is disabled.
  final Future<void> Function()? onBench;

  /// The Tank scene of the benchmark (specs/bench.md v4); null like [onBench].
  final Future<void> Function()? onBenchRam;

  /// Debug "reset save" (specs/save.md).
  final Future<void> Function()? onResetSave;

  /// Debug "+10 000" cash, written back and saved (specs/testdrive.md "Ladicí hotovost").
  final void Function()? onDebugCash;

  /// Weather of the city (specs/weather.md "Ladění"): the button cycles the kinds (`set`).
  final WeatherController? weather;

  /// More debug buttons of modules (a race on its grid, specs/raceworld.md "Průběh"); each closes
  /// the panel first.
  final List<({String label, VoidCallback onTap})> extra;

  @override
  State<_TuningPanel> createState() => _TuningPanelState();
}

class _TuningPanelState extends State<_TuningPanel> {
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final g = widget.game;
    final t = g.tuning;
    final c = g.data.car;
    Widget slider(String key, double v, double min, double max, void Function(double) set, {int digits = 2}) {
      return Row(
        children: [
          SizedBox(
            width: 150,
            child: Text(
              key,
              style: const TextStyle(
                color: Color(Tokens.colorUiTextMuted),
                fontSize: Tokens.fontPanel,
                fontFamily: 'monospace',
              ),
            ),
          ),
          Expanded(
            child: Slider(
              value: v.clamp(min, max),
              min: min,
              max: max,
              onChanged: (x) => setState(() {
                set(x);
                t.changed();
              }),
            ),
          ),
          SizedBox(
            width: 56,
            child: Text(
              v.toStringAsFixed(digits),
              textAlign: TextAlign.right,
              style: const TextStyle(color: Color(Tokens.colorUiText), fontSize: Tokens.fontPanel),
            ),
          ),
        ],
      );
    }

    Widget header(String s) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Text(
        s,
        style: const TextStyle(color: Color(Tokens.colorUiText), fontWeight: FontWeight.w700),
      ),
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.92,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          header(l.controlScheme),
          SegmentedButton<ControlSchemeId>(
            segments: [
              ButtonSegment(
                value: ControlSchemeId.a,
                label: Text(l.schemeA, style: const TextStyle(fontSize: Tokens.fontFaint)),
              ),
              ButtonSegment(
                value: ControlSchemeId.b,
                label: Text(l.schemeB, style: const TextStyle(fontSize: Tokens.fontFaint)),
              ),
              ButtonSegment(
                value: ControlSchemeId.c,
                label: Text(l.schemeC, style: const TextStyle(fontSize: Tokens.fontFaint)),
              ),
            ],
            selected: {g.scheme.id},
            onSelectionChanged: (s) => setState(() => widget.onScheme(s.first)),
          ),
          // Controller (specs/gamepad.md "Ladění"): raw keys and state for the owner's report.
          header(phoneText(context, MessageKey.gamepadTitle)),
          PadDebugRow(pad: g.pad, service: gamepad),
          header(l.worldSection),
          slider('car_scale', t.carScale, 1, 4, (v) {
            t.carScale = v;
            g.drive.rescaleCar();
          }),
          slider('view_width_m.slow', t.viewWidthM.slow, 25, 150, (v) => t.viewWidthM.slow = v, digits: 0),
          slider('view_width_m.fast', t.viewWidthM.fast, 40, 250, (v) => t.viewWidthM.fast = v, digits: 0),
          slider('car_anchor.y', t.carAnchor.y, 0.4, 0.9, (v) => t.carAnchor.y = v),
          slider('extrusion.k', t.extrusion.k, 0, 0.02, (v) => t.extrusion.k = v, digits: 4),
          slider('extrusion.knee_m', t.extrusion.kneeM, 0, 200, (v) => t.extrusion.kneeM = v, digits: 0),
          slider('extrusion.exp', t.extrusion.exp, 0.3, 1, (v) => t.extrusion.exp = v),
          slider('extrusion.max_scale', t.extrusion.maxScale, 1, 4, (v) => t.extrusion.maxScale = v),
          // Surface textures (specs/style.md v3), off = the plain colours of v2; applies at once.
          SwitchListTile(
            key: const ValueKey('surfaceEnabled'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text(
              'surface.enabled',
              style: TextStyle(
                color: Color(Tokens.colorUiTextMuted),
                fontSize: Tokens.fontPanel,
                fontFamily: 'monospace',
              ),
            ),
            value: t.surface.enabled,
            onChanged: (v) => setState(() {
              t.surface.enabled = v;
              t.changed();
            }),
          ),
          slider('speed_mps.cruise', t.speedMps.cruise, 5, 60, (v) => t.speedMps.cruise = v, digits: 0),
          slider('speed_mps.top_default', t.speedMps.topDefault, 10, 80, (v) => t.speedMps.topDefault = v, digits: 0),
          header(l.carSection),
          slider('power', c.power, 2, 25, (v) => c.power = v, digits: 1),
          slider('brake', c.brake, 4, 40, (v) => c.brake = v, digits: 1),
          slider('grip_front', c.gripFront, 4, 60, (v) => c.gripFront = v, digits: 1),
          slider('grip_rear', c.gripRear, 4, 60, (v) => c.gripRear = v, digits: 1),
          slider('drift_bias', c.driftBias, 0.05, 1, (v) => c.driftBias = v),
          slider('steer_speed', c.steerSpeed, 1, 12, (v) => c.steerSpeed = v, digits: 1),
          slider('top_speed', c.topSpeed, 10, 90, (v) => c.topSpeed = v, digits: 0),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.copy, size: 16),
                label: Text(l.copyYaml),
                onPressed: () async {
                  // Only the values changed since loading, as `yaml.path: value` lines.
                  final base = g.data.tuningBaseline, carBase = g.data.carBaseline;
                  final changed = [
                    for (final e in t.flatten().entries)
                      if (base[e.key] != e.value) '${e.key}: ${e.value}',
                  ];
                  final carChanged = [
                    for (final e in c.toJson().entries)
                      if (carBase[e.key] != e.value) '${e.key}: ${e.value}',
                  ];
                  final text = [
                    '# content/tuning.yaml',
                    ...changed,
                    '# content/cars/${c.id}.json',
                    ...carChanged,
                  ].join('\n');
                  await Clipboard.setData(ClipboardData(text: text));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.copied)));
                  }
                },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.restart_alt, size: 16),
                label: Text(l.respawn),
                onPressed: g.respawn,
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.grid_view, size: 16),
                label: Text(l.gallery),
                onPressed: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  g.pauseOverlays.hold(
                    GameOverlay.gallery,
                    nav.push(
                      MaterialPageRoute<void>(
                        builder: (_) => GalleryScreen(tuning: g.tuning, cityId: g.city.id),
                      ),
                    ),
                  );
                },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.forum, size: 16),
                label: Text(l.npcSkits),
                onPressed: () {
                  final nav = Navigator.of(context);
                  final lang = Localizations.localeOf(context).languageCode;
                  nav.pop();
                  // NPC dialogue (the skit list and its dialogue routes) pauses the game.
                  g.pauseOverlays.hold(GameOverlay.dialogue, openSkits(nav, g.tuning, lang, city: g.city.id));
                },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.speed, size: 16),
                label: Text(l.benchStart),
                onPressed: switch (widget.onBench) {
                  final bench? => () {
                    Navigator.of(context).pop();
                    bench();
                  },
                  null => null,
                },
              ),
              // Label: the bench text plus the route id `ram` (an id, like the YAML keys here).
              OutlinedButton.icon(
                key: const ValueKey('benchRam'),
                icon: const Icon(Icons.car_crash, size: 16),
                label: Text('${l.benchStart} ram'),
                onPressed: switch (widget.onBenchRam) {
                  final bench? => () {
                    Navigator.of(context).pop();
                    bench();
                  },
                  null => null,
                },
              ),
              if (widget.weather?.kind.value case final kind?)
                OutlinedButton.icon(
                  key: const ValueKey('weatherCycle'),
                  icon: Icon(weatherIcon(kind, widget.weather!.climate), size: 16),
                  label: Text(weatherText(l, kind, widget.weather!.climate)),
                  onPressed: () => setState(() => widget.weather!.cycle()),
                ),
              if (widget.onResetSave case final reset?)
                OutlinedButton.icon(
                  icon: const Icon(Icons.delete_forever, size: 16),
                  label: Text(l.saveReset),
                  onPressed: () {
                    Navigator.of(context).pop();
                    reset();
                  },
                ),
              // Debug cash (specs/testdrive.md "Ladicí hotovost"), only in this debug panel.
              if (widget.onDebugCash case final grant?)
                OutlinedButton.icon(
                  key: const ValueKey('debugCash'),
                  icon: const Icon(Icons.payments, size: 16),
                  label: Text(l.debugCash(widget.game.tuning.economy.debugGrant)),
                  onPressed: () => setState(grant),
                ),
              for (final e in widget.extra)
                OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    e.onTap();
                  },
                  child: Text(e.label),
                ),
            ],
          ),
          // Picture quality (specs/quality.md "Ladicí panel"): Auto or a forced level for the run.
          header(l.qualityLevel),
          Wrap(
            spacing: 6,
            children: [
              for (final v in const <int?>[null, 2, 1, 0])
                ChoiceChip(
                  key: ValueKey('quality${v ?? 'Auto'}'),
                  label: Text(v == null ? '${l.qualityAuto} (Q${widget.game.quality.level})' : 'Q$v'),
                  selected: widget.game.quality.forced == v,
                  onSelected: (_) => setState(() => widget.game.quality.forced = v),
                ),
            ],
          ),
          // Frame breakdown and switches (specs/diag.md v2 "Rozpis snímku", "Přepínače výkonu").
          header(l.perfSection),
          PerfSection(game: widget.game),
          header(l.lastError),
          LastErrorSection(log: errorLog),
          if (widget.pausedBy.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l.pausedBy(widget.pausedBy.join(', ')),
                key: const ValueKey('pausedBy'),
                style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontPanel),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            l.aboutMaps,
            style: const TextStyle(color: Color(Tokens.colorUiTextFaint), fontSize: Tokens.fontFaint),
          ),
        ],
      ),
    );
  }
}

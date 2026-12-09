import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_gen/shared_gen.dart';

import '../game/metropole_game.dart';
import '../l10n/app_localizations.dart';
import '../radio/radio_audio.dart' show radioSynthLoad;
import 'frame_profile.dart';
import 'perf_switches.dart';

/// Short name of a frame part (specs/diag.md v2), for the overlay and the panel.
String perfPartName(AppLocalizations l, FrameSection s) => switch (s) {
  FrameSection.input => l.perfPartInput,
  FrameSection.box2d => l.perfPartBox2d,
  FrameSection.traffic => l.perfPartTraffic,
  FrameSection.trams => l.perfPartTrams,
  FrameSection.drive => l.perfPartDrive,
  FrameSection.police => l.perfPartPolice,
  FrameSection.hooks => l.perfPartHooks,
  FrameSection.coop => l.perfPartCoop,
  FrameSection.camera => l.perfPartCamera,
  FrameSection.stream => l.perfPartStream,
  FrameSection.peds => l.perfPartPeds,
  FrameSection.hud => l.perfPartHud,
  FrameSection.world2d => l.perfPartWorld2d,
  FrameSection.world3d => l.perfPartWorld3d,
  FrameSection.overlays => l.perfPartOverlays,
};

String perfSwitchName(AppLocalizations l, PerfSwitch s) => switch (s) {
  PerfSwitch.radio => l.perfOffRadio,
  PerfSwitch.coop => l.perfOffCoop,
  PerfSwitch.traffic => l.perfOffTraffic,
  PerfSwitch.peds => l.perfOffPeds,
  PerfSwitch.trams => l.perfOffTrams,
  PerfSwitch.trees => l.perfOffTrees,
  PerfSwitch.audio => l.perfOffAudio,
};

String _ms(double v) => v.toStringAsFixed(v < 10 ? 2 : 1);

/// The whole breakdown as text lines (the panel and its Copy button).
List<String> perfLines(AppLocalizations l, MetropoleGame g) {
  final p = g.profile;
  final d = g.drive;
  final load = radioSynthLoad;
  return [
    '${g.quality.label} · ${l.perfFrame(_ms(p.frameAvgMs), _ms(p.frameMaxMs))}',
    l.perfSteps(p.stepsAvg.toStringAsFixed(1), g.bodyCount, '${p.stepsMax}', '${p.substeps}'),
    l.perfUi(_ms(p.rasterAvgMs), _ms(p.rasterMaxMs), _ms(p.uiAvgMs), _ms(p.uiMaxMs)),
    if (load == null) l.perfRadioIdle else l.perfRadio((load * 100).round()),
    l.perfCounts(
      d.traffic?.cars.length ?? 0,
      g.streamer.loaded.length,
      g.fleet.parked.length,
      g.peds.peds.length,
      d.skids.length ~/ 4,
      d.flow.trail.length,
      d.trams?.items.length ?? 0,
    ),
    l.perfHead,
    for (final s in p.ranked()) '${perfPartName(l, s)}: ${_ms(p.avgMs[s.index])} / ${_ms(p.maxMs[s.index])}',
  ];
}

/// "Výkon" of the debug panel (specs/diag.md v2): the breakdown (a snapshot: the panel pauses the
/// game), Copy, and the switches.
class PerfSection extends StatefulWidget {
  const PerfSection({super.key, required this.game});

  final MetropoleGame game;

  @override
  State<PerfSection> createState() => _PerfSectionState();
}

class _PerfSectionState extends State<PerfSection> {
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lines = perfLines(l, widget.game);
    final sw = widget.game.perf;
    const mono = TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontFaint, fontFamily: 'monospace');
    return Column(
      key: const ValueKey('perfSection'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(lines.join('\n'), style: mono),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const ValueKey('perfCopy'),
          icon: const Icon(Icons.copy, size: 16),
          label: Text(l.perfCopy),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: lines.join('\n')));
            if (context.mounted) {
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(l.copied)));
            }
          },
        ),
        const SizedBox(height: 8),
        Text(l.perfSwitches, style: const TextStyle(color: Color(Tokens.colorUiTextMuted), fontSize: Tokens.fontPanel)),
        Wrap(
          spacing: 6,
          children: [
            for (final s in PerfSwitch.values)
              FilterChip(
                key: ValueKey('perf_${s.name}'),
                label: Text(perfSwitchName(l, s)),
                selected: sw.on(s),
                onSelected: sw.forced(s) ? null : (v) => setState(() => sw.set(s, v)),
              ),
          ],
        ),
      ],
    );
  }
}
